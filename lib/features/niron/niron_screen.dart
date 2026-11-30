import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/ext.dart';
import '../shell/shell_scaffold.dart';
import '../../services/niron_api_service.dart';
import '../../services/niron_local_store.dart';

enum _NironTab { core, vocabulary, dictionary, learningLab }

class NironScreen extends StatefulWidget {
  const NironScreen({super.key});

  @override
  State<NironScreen> createState() => _NironScreenState();
}

class _NironScreenState extends State<NironScreen> {
  final _api = NironApiService();
  final _localStore = NironLocalStore();
  final _topic = TextEditingController();
  final _vocabValue = TextEditingController();
  final _dictionaryWord = TextEditingController();

  _NironTab _tab = _NironTab.core;
  String _cefr = 'B1';
  String _ielts = '6.5';
  String _coreType = 'vocabulary';
  String _sourceType = 'topic';
  String _vocabMode = 'passive';
  int _count = 5;
  bool _busy = false;
  String? _error;
  Map<String, dynamic>? _coreOutput;
  List<Map<String, dynamic>> _words = [];
  int _wordIndex = 0;
  bool _revealed = true;
  Map<String, dynamic>? _dictionaryEntry;
  List<String> _suggestions = [];

  static const _levels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];
  static const _bands = ['5', '5.5', '6', '6.5', '7', '7.5', '8', '8.5', '9'];

  String? get _motherLanguage {
    final code = context.app.locale.languageCode;
    return code == 'fa' || code == 'tr' ? code : null;
  }

  @override
  void dispose() {
    _api.dispose();
    _topic.dispose();
    _vocabValue.dispose();
    _dictionaryWord.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on NironApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Something went wrong. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _analyze() async {
    if (_topic.text.trim().isEmpty) {
      setState(() => _error = 'Enter a word, phrase, or grammar structure first.');
      return;
    }
    await _run(() async {
      final result = await _api.analyze(
        topic: _topic.text,
        cefrLevel: _cefr,
        ieltsBand: _ielts,
        type: _coreType,
        motherLanguage: _motherLanguage,
      );
      if (!mounted) return;
      setState(() => _coreOutput = Map<String, dynamic>.from(result['output'] as Map));
    });
  }

  Future<void> _generateVocabulary() async {
    if (_vocabValue.text.trim().isEmpty) {
      setState(() => _error = 'Enter a word, phrase, or topic first.');
      return;
    }
    await _run(() async {
      final result = await _api.generateVocabulary(
        sourceType: _sourceType,
        value: _vocabValue.text,
        cefrLevel: _cefr,
        count: _count,
        ieltsTarget: _ielts,
        motherLanguage: _motherLanguage,
      );
      if (!mounted) return;
      setState(() {
        _words = result;
        _wordIndex = 0;
        _revealed = _vocabMode != 'active';
      });
    });
  }

  Future<void> _lookupDictionary({String? word, bool validated = false}) async {
    final value = (word ?? _dictionaryWord.text).trim();
    if (value.isEmpty) {
      setState(() => _error = 'Enter an English word or phrase.');
      return;
    }
    if (word != null) _dictionaryWord.text = word;
    await _run(() async {
      final result = await _api.dictionary(
        word: value,
        cefrLevel: _cefr,
        motherLanguage: _motherLanguage,
        validated: validated,
      );
      if (!mounted) return;
      setState(() {
        _suggestions = (result['suggestions'] as List? ?? []).map((e) => e.toString()).toList();
        _dictionaryEntry = result['entry'] is Map
            ? Map<String, dynamic>.from(result['entry'] as Map)
            : null;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: 'NIRON · Grammar & Vocabulary',
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _header(context),
              const SizedBox(height: 18),
              _tabs(context),
              const SizedBox(height: 18),
              if (_error != null) _errorCard(context),
              if (_busy) const LinearProgressIndicator(),
              const SizedBox(height: 10),
              switch (_tab) {
                _NironTab.core => _corePanel(context),
                _NironTab.vocabulary => _vocabularyPanel(context),
                _NironTab.dictionary => _dictionaryPanel(context),
                _NironTab.learningLab => _learningLabPanel(context),
              },
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          colors: [c.primary.withOpacity(.16), c.secondary.withOpacity(.08)],
        ),
        border: Border.all(color: c.primary.withOpacity(.18)),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: c.primary.withOpacity(.14), borderRadius: BorderRadius.circular(14)),
            child: Icon(Icons.spellcheck_rounded, color: c.primary, size: 28),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('NIRON', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                SizedBox(height: 4),
                Text('Grammar & Vocabulary Intelligence', style: TextStyle(fontSize: 13)),
              ],
            ),
          ),
          const Icon(Icons.auto_awesome, size: 22),
        ],
      ),
    );
  }

  Widget _tabs(BuildContext context) {
    final tabs = [
      (_NironTab.core, 'Core', Icons.psychology_outlined),
      (_NironTab.vocabulary, 'Vocabulary', Icons.menu_book_outlined),
      (_NironTab.dictionary, 'Dictionary', Icons.import_contacts_outlined),
      (_NironTab.learningLab, 'Learning Lab', Icons.science_outlined),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final item in tabs)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                selected: _tab == item.$1,
                avatar: Icon(item.$3, size: 17),
                label: Text(item.$2),
                onSelected: (_) => setState(() {
                  _tab = item.$1;
                  _error = null;
                }),
              ),
            ),
        ],
      ),
    );
  }

  Widget _settingsCard(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Learning settings', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: 150,
                  child: DropdownButtonFormField<String>(
                    value: _cefr,
                    decoration: const InputDecoration(labelText: 'CEFR level'),
                    items: _levels.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                    onChanged: _busy ? null : (v) => setState(() => _cefr = v ?? _cefr),
                  ),
                ),
                SizedBox(
                  width: 150,
                  child: DropdownButtonFormField<String>(
                    value: _ielts,
                    decoration: const InputDecoration(labelText: 'IELTS target'),
                    items: _bands.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                    onChanged: _busy ? null : (v) => setState(() => _ielts = v ?? _ielts),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _corePanel(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _settingsCard(context),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('NIRON Core Intelligence', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                const SizedBox(height: 6),
                const Text('Analyse grammar structures or vocabulary with CEFR and IELTS alignment.'),
                const SizedBox(height: 14),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'vocabulary', label: Text('Vocabulary'), icon: Icon(Icons.menu_book_outlined)),
                    ButtonSegment(value: 'grammar', label: Text('Grammar'), icon: Icon(Icons.rule_folder_outlined)),
                  ],
                  selected: {_coreType},
                  onSelectionChanged: _busy ? null : (v) => setState(() => _coreType = v.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _topic,
                  minLines: 1,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Word, phrase, or grammar structure',
                    hintText: 'e.g. present perfect / sustainable development',
                    border: OutlineInputBorder(),
                  ),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _analyze(),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _busy ? null : _analyze,
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Analyse with NIRON'),
                ),
              ],
            ),
          ),
        ),
        if (_coreOutput != null) ...[
          const SizedBox(height: 16),
          _renderMap(context, _coreOutput!, title: 'NIRON analysis'),
        ],
      ],
    );
  }

  Widget _vocabularyPanel(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _settingsCard(context),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Vocabulary Hub', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                const SizedBox(height: 6),
                const Text('Generate vocabulary from a word, phrase, or topic.'),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'word', label: Text('Word')),
                    ButtonSegment(value: 'phrase', label: Text('Phrase')),
                    ButtonSegment(value: 'topic', label: Text('Topic')),
                  ],
                  selected: {_sourceType},
                  onSelectionChanged: _busy ? null : (v) => setState(() => _sourceType = v.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _vocabValue,
                  decoration: const InputDecoration(
                    labelText: 'Input',
                    hintText: 'e.g. research / climate change',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _generateVocabulary(),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('Words'),
                    for (final n in [3, 5, 7])
                      ChoiceChip(label: Text('$n'), selected: _count == n, onSelected: _busy ? null : (_) => setState(() => _count = n)),
                    const SizedBox(width: 8),
                    DropdownButton<String>(
                      value: _vocabMode,
                      items: const [
                        DropdownMenuItem(value: 'passive', child: Text('Passive')),
                        DropdownMenuItem(value: 'active', child: Text('Active')),
                        DropdownMenuItem(value: 'ielts', child: Text('IELTS')),
                      ],
                      onChanged: _busy ? null : (v) => setState(() {
                        _vocabMode = v ?? 'passive';
                        _revealed = _vocabMode != 'active';
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _busy ? null : _generateVocabulary,
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Generate vocabulary'),
                ),
              ],
            ),
          ),
        ),
        if (_words.isNotEmpty) ...[
          const SizedBox(height: 16),
          _vocabularyCard(context, _words[_wordIndex]),
        ],
      ],
    );
  }

  Widget _vocabularyCard(BuildContext context, Map<String, dynamic> word) {
    final c = Theme.of(context).colorScheme;
    final isActive = _vocabMode == 'active';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text('Word ${_wordIndex + 1} of ${_words.length}', style: TextStyle(color: c.primary, fontWeight: FontWeight.w600)),
                const Spacer(),
                Text(word['cefr']?.toString() ?? _cefr, style: const TextStyle(fontWeight: FontWeight.w700)),
              ],
            ),
            const SizedBox(height: 14),
            Text(word['word']?.toString() ?? '', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            Text(word['pos']?.toString() ?? '', style: TextStyle(color: c.secondary)),
            const Divider(height: 24),
            if (!isActive || _revealed) ...[
              _labelValue('Meaning', word['meaning']),
              _labelValue('Example', word['example']),
              _labelValue('Collocations', word['collocations']),
              _labelValue('Register', word['register']),
              _labelValue('IELTS relevance', word['ielts_relevance']),
              if (word['translation'] != null) _labelValue('Translation', word['translation']),
            ] else
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 18),
                child: Text('Think of the meaning and an example. Reveal when ready.', textAlign: TextAlign.center),
              ),
            if (isActive && !_revealed)
              OutlinedButton(onPressed: () => setState(() => _revealed = true), child: const Text('Reveal answer')),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                await _localStore.addVocabulary(word, cefr: _cefr);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Saved to your NIR Intelligence Learning Lab.')),
                );
              },
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const Text('Add to Learning Lab'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _wordIndex == 0 ? null : () => setState(() {
                    _wordIndex--;
                    _revealed = _vocabMode != 'active';
                  }),
                  icon: const Icon(Icons.chevron_left),
                  label: const Text('Previous'),
                ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: _wordIndex >= _words.length - 1 ? null : () => setState(() {
                    _wordIndex++;
                    _revealed = _vocabMode != 'active';
                  }),
                  icon: const Icon(Icons.chevron_right),
                  label: const Text('Next'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _dictionaryPanel(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _settingsCard(context),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Learner’s Dictionary', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                const SizedBox(height: 6),
                const Text('Definitions, IPA, examples, patterns, collocations and learner notes.'),
                const SizedBox(height: 12),
                TextField(
                  controller: _dictionaryWord,
                  decoration: const InputDecoration(
                    labelText: 'English word or phrase',
                    hintText: 'e.g. sustainable',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _lookupDictionary(),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _busy ? null : () => _lookupDictionary(),
                  icon: const Icon(Icons.search),
                  label: const Text('Look up'),
                ),
              ],
            ),
          ),
        ),
        if (_suggestions.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Did you mean?', style: TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: _suggestions.map((word) => ActionChip(
                      label: Text(word),
                      onPressed: _busy ? null : () => _lookupDictionary(word: word, validated: true),
                    )).toList(),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (_dictionaryEntry != null) ...[
          const SizedBox(height: 12),
          _renderMap(context, _dictionaryEntry!, title: _dictionaryEntry!['headword']?.toString() ?? 'Dictionary entry'),
        ],
      ],
    );
  }

  Widget _learningLabPanel(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _localStore.getItems(),
      builder: (context, snapshot) {
        final items = snapshot.data ?? [];
        final now = DateTime.now();
        final dueItems = items.where((item) {
          final due = DateTime.tryParse((item['dueAt'] ?? '').toString());
          return due == null || !due.isAfter(now);
        }).toList();
        final mastered = items.where((item) => ((item['stage'] as num?)?.toInt() ?? 0) >= 4).length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Learning Lab', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    const Text('Your independent NIR Intelligence vocabulary memory and spaced-repetition workspace.'),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        Chip(label: Text('Saved: ${items.length}')),
                        Chip(label: Text('Due now: ${dueItems.length}')),
                        Chip(label: Text('Mastered: $mastered')),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'This Learning Lab stores data only in NIR Intelligence on this device. It does not read or modify original NIRON accounts, browser storage, or Supabase.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            if (snapshot.connectionState == ConnectionState.waiting)
              const Center(child: CircularProgressIndicator())
            else if (items.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: Text('Your Learning Lab is empty. Generate vocabulary in Vocabulary Hub and tap “Add to Learning Lab”.'),
                ),
              )
            else ...[
              Text('Review queue · ${dueItems.length} due', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              for (final item in dueItems)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(child: Text(item['term']?.toString() ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                            Text(item['cefr']?.toString() ?? 'B1'),
                          ],
                        ),
                        if ((item['meaning'] ?? '').toString().isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(item['meaning'].toString()),
                        ],
                        if ((item['example'] ?? '').toString().isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(item['example'].toString(), style: const TextStyle(fontStyle: FontStyle.italic)),
                        ],
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          children: [
                            OutlinedButton(
                              onPressed: () async {
                                await _localStore.review(item['id'].toString(), knewAnswer: false);
                                if (mounted) setState(() {});
                              },
                              child: const Text('Again'),
                            ),
                            FilledButton(
                              onPressed: () async {
                                await _localStore.review(item['id'].toString(), knewAnswer: true);
                                if (mounted) setState(() {});
                              },
                              child: const Text('I knew it'),
                            ),
                            IconButton(
                              tooltip: 'Remove from this Learning Lab',
                              onPressed: () async {
                                await _localStore.remove(item['id'].toString());
                                if (mounted) setState(() {});
                              },
                              icon: const Icon(Icons.delete_outline),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              if (dueItems.isEmpty)
                const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('You are up to date. Come back when your next review is due.'))),
              const SizedBox(height: 8),
              const Text('All saved vocabulary', style: TextStyle(fontWeight: FontWeight.w700)),
              for (final item in items.where((entry) => !dueItems.contains(entry)))
                ListTile(
                  title: Text(item['term']?.toString() ?? ''),
                  subtitle: Text('Stage ${item['stage'] ?? 0} · Reviews ${item['reviews'] ?? 0}'),
                  trailing: IconButton(
                    tooltip: 'Remove',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () async {
                      await _localStore.remove(item['id'].toString());
                      if (mounted) setState(() {});
                    },
                  ),
                ),
            ],
          ],
        );
      },
    );
  }

  Widget _errorCard(BuildContext context) => Card(
        color: Theme.of(context).colorScheme.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.error_outline, color: Theme.of(context).colorScheme.onErrorContainer),
              const SizedBox(width: 10),
              Expanded(child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.onErrorContainer))),
              IconButton(onPressed: () => setState(() => _error = null), icon: const Icon(Icons.close)),
            ],
          ),
        ),
      );

  Widget _renderMap(BuildContext context, Map<String, dynamic> data, {required String title}) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            for (final entry in data.entries)
              if (entry.value != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _renderValue(context, _pretty(entry.key), entry.value),
                ),
          ],
        ),
      ),
    );
  }

  Widget _renderValue(BuildContext context, String label, dynamic value) {
    if (value is Map) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(.6)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            for (final e in value.entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _renderValue(context, _pretty(e.key.toString()), e.value),
              ),
          ],
        ),
      );
    }
    if (value is List) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          for (final item in value)
            Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('•  '),
                  Expanded(child: item is Map
                      ? _renderValue(context, '', item)
                      : SelectableText(item.toString())),
                ],
              ),
            ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label.isNotEmpty) Text(label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.secondary, fontWeight: FontWeight.w700)),
        const SizedBox(height: 3),
        SelectableText(value.toString(), style: const TextStyle(height: 1.4)),
      ],
    );
  }

  Widget _labelValue(String label, dynamic value) {
    if (value == null || (value is String && value.trim().isEmpty)) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          const SizedBox(height: 3),
          Text(value is List ? value.join(' · ') : value.toString(), style: const TextStyle(height: 1.4)),
        ],
      ),
    );
  }

  String _pretty(String value) => value
      .replaceAll('_', ' ')
      .split(' ')
      .map((word) => word.isEmpty ? word : '${word[0].toUpperCase()}${word.substring(1)}')
      .join(' ');
}
