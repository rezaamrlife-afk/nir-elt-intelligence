import 'package:flutter/material.dart';

import 'niron_journey_panel.dart';

import '../../core/ext.dart';
import '../shell/shell_scaffold.dart';
import '../../services/niron_api_service.dart';
import '../../services/niron_local_store.dart';

enum _NironTab { journey, core, vocabulary, dictionary, dictionaryPlus, learningLab, grammarLab, contextPractice, vocabularyNetwork, adaptiveCoach, history, savedOutputs, dashboard, backup }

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
  final _practiceSentence = TextEditingController();
  final _dictionaryPlusSearch = TextEditingController();
  final _backupImport = TextEditingController();
  String _backupExport = '';
  String? _practiceFeedback;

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
  final Set<String> _revealedReviewIds = <String>{};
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
    _practiceSentence.dispose();
    _dictionaryPlusSearch.dispose();
    _backupImport.dispose();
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
      final output = Map<String, dynamic>.from(result['output'] as Map);
      await _localStore.addHistory(type: 'Core ${_coreType}', title: _topic.text.trim(), data: output);
      if (!mounted) return;
      setState(() => _coreOutput = output);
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
      await _localStore.addHistory(
        type: 'Vocabulary',
        title: _vocabValue.text.trim(),
        data: {'words': result, 'cefr': _cefr, 'mode': _vocabMode},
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
      final entry = result['entry'] is Map ? Map<String, dynamic>.from(result['entry'] as Map) : null;
      await _localStore.addHistory(type: 'Dictionary', title: value, data: result);
      if (!mounted) return;
      setState(() {
        _suggestions = (result['suggestions'] as List? ?? []).map((e) => e.toString()).toList();
        _dictionaryEntry = entry;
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
                _NironTab.journey => NironJourneyPanel(
                    onOpenCore: () => setState(() => _tab = _NironTab.core),
                    onOpenVocabulary: () => setState(() => _tab = _NironTab.vocabulary),
                    onOpenGrammar: () => setState(() => _tab = _NironTab.grammarLab),
                  ),
                _NironTab.core => _corePanel(context),
                _NironTab.vocabulary => _vocabularyPanel(context),
                _NironTab.dictionary => _dictionaryPanel(context),
                _NironTab.dictionaryPlus => _dictionaryPlusPanel(context),
                _NironTab.learningLab => _learningLabPanel(context),
                _NironTab.grammarLab => _grammarLabPanel(context),
                _NironTab.contextPractice => _contextPracticePanel(context),
                _NironTab.vocabularyNetwork => _vocabularyNetworkPanel(context),
                _NironTab.adaptiveCoach => _adaptiveCoachPanel(context),
                _NironTab.history => _historyPanel(context),
                _NironTab.savedOutputs => _savedOutputsPanel(context),
                _NironTab.dashboard => _dashboardPanel(context),
                _NironTab.backup => _backupPanel(context),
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
      (_NironTab.journey, 'Journey', Icons.route_outlined),
      (_NironTab.core, 'Core', Icons.psychology_outlined),
      (_NironTab.vocabulary, 'Vocabulary', Icons.menu_book_outlined),
      (_NironTab.dictionary, 'Dictionary', Icons.import_contacts_outlined),
      (_NironTab.dictionaryPlus, 'Dictionary+', Icons.library_books_outlined),
      (_NironTab.learningLab, 'Learning Lab', Icons.science_outlined),
      (_NironTab.grammarLab, 'Grammar Lab', Icons.rule_outlined),
      (_NironTab.contextPractice, 'Context Practice', Icons.edit_note_outlined),
      (_NironTab.vocabularyNetwork, 'Word Network', Icons.hub_outlined),
      (_NironTab.adaptiveCoach, 'Adaptive Coach', Icons.auto_awesome_outlined),
      (_NironTab.history, 'History', Icons.history),
      (_NironTab.savedOutputs, 'Saved Outputs', Icons.bookmarks_outlined),
      (_NironTab.dashboard, 'Progress', Icons.insights_outlined),
      (_NironTab.backup, 'Backup', Icons.backup_outlined),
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
          if (_coreType == 'grammar')
            OutlinedButton.icon(
              onPressed: () async {
                await _localStore.saveGrammarNote(title: _topic.text, analysis: _coreOutput!);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Grammar analysis saved in NIR Intelligence.')),
                  );
                }
              },
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const Text('Save to Grammar Lab'),
            ),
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
                        if (_revealedReviewIds.contains(item['id'].toString())) ...[
                          if ((item['meaning'] ?? '').toString().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(item['meaning'].toString()),
                          ],
                          if ((item['example'] ?? '').toString().isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(item['example'].toString(), style: const TextStyle(fontStyle: FontStyle.italic)),
                          ],
                          const SizedBox(height: 10),
                          const Text('How well did you recall it?', style: TextStyle(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final grade in [
                                (0, 'Again'),
                                (1, 'Hard'),
                                (2, 'Good'),
                                (3, 'Easy'),
                              ])
                                OutlinedButton(
                                  onPressed: () async {
                                    await _localStore.reviewWithGrade(item['id'].toString(), grade: grade.$1);
                                    if (!mounted) return;
                                    setState(() => _revealedReviewIds.remove(item['id'].toString()));
                                  },
                                  child: Text(grade.$2),
                                ),
                            ],
                          ),
                        ] else ...[
                          const SizedBox(height: 10),
                          FilledButton.tonal(
                            onPressed: () => setState(() => _revealedReviewIds.add(item['id'].toString())),
                            child: const Text('Reveal meaning & example'),
                          ),
                        ],
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: IconButton(
                            tooltip: 'Remove from this Learning Lab',
                            onPressed: () async {
                              await _localStore.remove(item['id'].toString());
                              if (mounted) setState(() => _revealedReviewIds.remove(item['id'].toString()));
                            },
                            icon: const Icon(Icons.delete_outline),
                          ),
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

  Widget _dictionaryPlusPanel(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _localStore.getDictionaryEntries(),
      builder: (context, snapshot) {
        final entries = snapshot.data ?? [];
        final query = _dictionaryPlusSearch.text.trim().toLowerCase();
        final filtered = entries.where((item) {
          final word = (item['headword'] ?? '').toString().toLowerCase();
          final note = (item['note'] ?? '').toString().toLowerCase();
          return query.isEmpty || word.contains(query) || note.contains(query);
        }).toList();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Card(child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Dictionary+', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              SizedBox(height: 6),
              Text('Your personal dictionary collection. Look up a word in Learner’s Dictionary, then save its entry and your own note here.'),
            ]),
          )),
          TextField(
            controller: _dictionaryPlusSearch,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), labelText: 'Search saved words', border: OutlineInputBorder()),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          if (_dictionaryEntry != null)
            Card(child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Current lookup: ${_dictionaryEntry!['headword'] ?? _dictionaryWord.text}', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    await _localStore.saveDictionaryEntry(_dictionaryEntry!);
                    if (mounted) setState(() {});
                  },
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: const Text('Save current dictionary entry'),
                ),
              ]),
            )),
          if (filtered.isEmpty)
            const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No matching saved entries. Look up a word and save it from Learner’s Dictionary.'))),
          for (final item in filtered)
            Card(child: ExpansionTile(
              title: Text(item['headword']?.toString() ?? ''),
              subtitle: Text(item['savedAt']?.toString().split('T').first ?? ''),
              children: [
                Padding(padding: const EdgeInsets.all(14), child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (item['entry'] is Map)
                      _renderMap(context, Map<String, dynamic>.from(item['entry'] as Map), title: 'Entry'),
                    TextFormField(
                      initialValue: item['note']?.toString() ?? '',
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(labelText: 'My learner note', border: OutlineInputBorder()),
                      onFieldSubmitted: (note) async {
                        await _localStore.saveDictionaryEntry(
                          Map<String, dynamic>.from(item['entry'] as Map),
                          note: note,
                        );
                        if (mounted) setState(() {});
                      },
                    ),
                    Align(alignment: AlignmentDirectional.centerEnd, child: IconButton(
                      tooltip: 'Remove from Dictionary+',
                      onPressed: () async {
                        await _localStore.removeDictionaryEntry(item['id'].toString());
                        if (mounted) setState(() {});
                      },
                      icon: const Icon(Icons.delete_outline),
                    )),
                  ],
                )),
              ],
            )),
        ]);
      },
    );
  }

  Widget _historyPanel(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _localStore.getHistory(),
      builder: (context, snapshot) {
        final items = snapshot.data ?? [];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            const Expanded(child: Text('Recent activity', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
            TextButton(
              onPressed: items.isEmpty ? null : () async {
                await _localStore.clearHistory();
                if (mounted) setState(() {});
              },
              child: const Text('Clear history'),
            ),
          ]),
          if (items.isEmpty)
            const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Your NIR Intelligence activity will appear here.'))),
          for (final item in items)
            Card(child: ListTile(
              leading: const Icon(Icons.history),
              title: Text(item['title']?.toString() ?? ''),
              subtitle: Text('${item['type'] ?? 'Activity'} · ${item['createdAt']?.toString().split('T').first ?? ''}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                final data = item['data'];
                if (data is Map) {
                  showDialog<void>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: Text(item['title']?.toString() ?? 'History item'),
                      content: SizedBox(width: 520, child: SingleChildScrollView(
                        child: _renderMap(context, Map<String, dynamic>.from(data), title: item['type']?.toString() ?? 'Saved result'),
                      )),
                      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close'))],
                    ),
                  );
                }
              },
            )),
        ]);
      },
    );
  }

  Widget _savedOutputsPanel(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _localStore.getSavedOutputs(),
      builder: (context, snapshot) {
        final items = snapshot.data ?? [];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Saved Outputs', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (_coreOutput != null)
            OutlinedButton.icon(
              onPressed: () async {
                await _localStore.saveOutput(type: 'Core', title: _topic.text.trim(), data: _coreOutput!);
                if (mounted) setState(() {});
              },
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const Text('Save current Core analysis'),
            ),
          if (_dictionaryEntry != null)
            OutlinedButton.icon(
              onPressed: () async {
                await _localStore.saveOutput(type: 'Dictionary', title: _dictionaryEntry!['headword']?.toString() ?? _dictionaryWord.text, data: _dictionaryEntry!);
                if (mounted) setState(() {});
              },
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const Text('Save current dictionary entry'),
            ),
          if (items.isEmpty)
            const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('No saved outputs yet. Save a Core analysis or dictionary entry here.'))),
          for (final item in items)
            Card(child: ExpansionTile(
              title: Text(item['title']?.toString() ?? ''),
              subtitle: Text('${item['type'] ?? ''} · ${item['createdAt']?.toString().split('T').first ?? ''}'),
              children: [
                if (item['data'] is Map)
                  Padding(padding: const EdgeInsets.all(12), child: _renderMap(context, Map<String, dynamic>.from(item['data'] as Map), title: 'Saved output')),
                Align(alignment: AlignmentDirectional.centerEnd, child: IconButton(
                  tooltip: 'Remove saved output',
                  onPressed: () async {
                    await _localStore.removeSavedOutput(item['id'].toString());
                    if (mounted) setState(() {});
                  },
                  icon: const Icon(Icons.delete_outline),
                )),
              ],
            )),
        ]);
      },
    );
  }

  Widget _dashboardPanel(BuildContext context) {
    return FutureBuilder<List<dynamic>>(
      future: Future.wait([
        _localStore.getSummary(),
        _localStore.getGrammarNotes(),
        _localStore.getHistory(),
        _localStore.getSavedOutputs(),
        _localStore.getDictionaryEntries(),
      ]),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final vocab = snapshot.data![0] as Map<String, int>;
        final grammar = snapshot.data![1] as List;
        final history = snapshot.data![2] as List;
        final saved = snapshot.data![3] as List;
        final dictionary = snapshot.data![4] as List;
        Widget metric(String label, int value, IconData icon) => Card(
          child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
            Icon(icon), const SizedBox(width: 12),
            Expanded(child: Text(label)),
            Text('$value', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          ])),
        );
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Progress Dashboard', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          metric('Vocabulary saved', vocab['total'] ?? 0, Icons.menu_book_outlined),
          metric('Reviews due', vocab['due'] ?? 0, Icons.schedule),
          metric('Mastered vocabulary', vocab['mastered'] ?? 0, Icons.verified_outlined),
          metric('Grammar notes', grammar.length, Icons.rule_outlined),
          metric('Dictionary+ entries', dictionary.length, Icons.library_books_outlined),
          metric('Saved outputs', saved.length, Icons.bookmarks_outlined),
          metric('History records', history.length, Icons.history),
          const SizedBox(height: 8),
          const Text('Counts are based only on data stored locally by NIR Intelligence on this device.', style: TextStyle(fontSize: 12)),
        ]);
      },
    );
  }

  Widget _backupPanel(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Card(child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Backup & Recovery', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          SizedBox(height: 6),
          Text('Export or restore only NIR Intelligence local data. This does not connect to, import from, or modify original NIRON.'),
        ]),
      )),
      FilledButton.icon(
        onPressed: () async {
          final data = await _localStore.exportBackup();
          if (mounted) setState(() => _backupExport = data);
        },
        icon: const Icon(Icons.download_outlined),
        label: const Text('Generate backup JSON'),
      ),
      if (_backupExport.isNotEmpty) ...[
        const SizedBox(height: 8),
        const Text('Copy this JSON and keep it somewhere safe:'),
        SelectableText(_backupExport, style: const TextStyle(fontSize: 11)),
      ],
      const SizedBox(height: 16),
      TextField(
        controller: _backupImport,
        minLines: 4,
        maxLines: 8,
        decoration: const InputDecoration(
          labelText: 'Paste a NIR Intelligence backup JSON',
          border: OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () async {
          try {
            final count = await _localStore.importBackup(_backupImport.text);
            if (!mounted) return;
            setState(() {});
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Restored $count new records. Existing local data was kept.')));
          } on FormatException catch (error) {
            setState(() => _error = error.message);
          } catch (_) {
            setState(() => _error = 'Backup could not be restored.');
          }
        },
        icon: const Icon(Icons.restore),
        label: const Text('Restore backup'),
      ),
    ]);
  }

  Widget _grammarLabPanel(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _localStore.getGrammarNotes(),
      builder: (context, snapshot) {
        final notes = snapshot.data ?? [];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Grammar Lab', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                  SizedBox(height: 6),
                  Text('Build your personal grammar reference from NIRON Core analyses.'),
                  SizedBox(height: 6),
                  Text('Choose Grammar in Core, analyse a structure, then save the result here.', style: TextStyle(fontSize: 12)),
                ]),
              ),
            ),
            if (snapshot.connectionState == ConnectionState.waiting)
              const Center(child: CircularProgressIndicator())
            else if (notes.isEmpty)
              const Card(child: Padding(padding: EdgeInsets.all(18), child: Text('No saved grammar analyses yet.'))),
            for (final note in notes)
              Card(
                child: ExpansionTile(
                  title: Text(note['title']?.toString() ?? 'Grammar note', style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(note['createdAt']?.toString().split('T').first ?? ''),
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        if (note['analysis'] is Map)
                          _renderMap(context, Map<String, dynamic>.from(note['analysis'] as Map), title: 'Saved analysis'),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: IconButton(
                            tooltip: 'Remove saved grammar note',
                            onPressed: () async {
                              await _localStore.removeGrammarNote(note['id'].toString());
                              if (mounted) setState(() {});
                            },
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ),
                      ]),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _contextPracticePanel(BuildContext context) {
    final words = _practiceSentence.text.trim().isEmpty
        ? <String>[]
        : _practiceSentence.text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Card(child: Padding(
          padding: EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Context Practice', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            SizedBox(height: 6),
            Text('Practise using vocabulary in meaningful sentences. This self-check runs locally and does not send your writing to an API.'),
          ]),
        )),
        Card(child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(
              controller: _practiceSentence,
              minLines: 3,
              maxLines: 7,
              decoration: const InputDecoration(
                labelText: 'Write a sentence or short paragraph',
                hintText: 'Use one or more words from your Learning Lab…',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _practiceFeedback = null),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: words.isEmpty ? null : () => setState(() {
                final hasPunctuation = RegExp(r'[.!?]').hasMatch(_practiceSentence.text.trim());
                final hasConnector = RegExp(r'\b(because|although|however|therefore|while|whereas)\b', caseSensitive: false).hasMatch(_practiceSentence.text);
                _practiceFeedback = 'Word count: ${words.length}. '
                    '${hasPunctuation ? 'Sentence punctuation detected.' : 'Consider adding clear sentence punctuation.'} '
                    '${hasConnector ? 'A linking expression is used.' : 'Try adding a linking expression to show the relationship between ideas.'}';
              }),
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('Check my practice'),
            ),
            if (_practiceFeedback != null) ...[
              const SizedBox(height: 12),
              Text(_practiceFeedback!, style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ]),
        )),
      ],
    );
  }

  Widget _vocabularyNetworkPanel(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _localStore.getItems(),
      builder: (context, snapshot) {
        final items = snapshot.data ?? [];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Card(child: Padding(
              padding: EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Vocabulary Network', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                SizedBox(height: 6),
                Text('Explore your saved words and their recorded collocations. Connections are built only from your NIR Intelligence Learning Lab data.'),
              ]),
            )),
            if (items.isEmpty)
              const Card(child: Padding(padding: EdgeInsets.all(16), child: Text('Save vocabulary first to start building your personal word network.'))),
            for (final item in items)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(item['term']?.toString() ?? '', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
                      Text(item['cefr']?.toString() ?? ''),
                    ]),
                    if ((item['meaning'] ?? '').toString().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(item['meaning'].toString()),
                    ],
                    if ((item['collocations'] ?? '').toString().trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      const Text('Connections', style: TextStyle(fontWeight: FontWeight.w700)),
                      Text(item['collocations'].toString()),
                    ],
                  ]),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _adaptiveCoachPanel(BuildContext context) {
    return FutureBuilder<Map<String, int>>(
      future: _localStore.getSummary(),
      builder: (context, snapshot) {
        final summary = snapshot.data ?? {'total': 0, 'due': 0, 'mastered': 0};
        final total = summary['total'] ?? 0;
        final due = summary['due'] ?? 0;
        final mastered = summary['mastered'] ?? 0;
        final advice = total == 0
            ? 'Start by generating vocabulary and saving useful words to your Learning Lab.'
            : due > 0
                ? 'You have $due words ready for review. Complete the due queue before adding many new words.'
                : mastered < total
                    ? 'Your review queue is clear. Practise using saved words in Context Practice, then review them when due.'
                    : 'Excellent progress. Your saved vocabulary is largely mastered; keep using it in new contexts.';
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Card(child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Adaptive Coach', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              SizedBox(height: 6),
              Text('A lightweight coach that adapts its next-step recommendation to your local review progress.'),
            ]),
          )),
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, runSpacing: 8, children: [
                Chip(label: Text('Saved $total')),
                Chip(label: Text('Due $due')),
                Chip(label: Text('Mastered $mastered')),
              ]),
              const SizedBox(height: 12),
              const Text('Your next step', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(advice),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => setState(() => _tab = due > 0 || total > 0 ? _NironTab.learningLab : _NironTab.vocabulary),
                icon: const Icon(Icons.arrow_forward),
                label: Text(total == 0 ? 'Open Vocabulary Hub' : 'Open Learning Lab'),
              ),
            ]),
          )),
        ]);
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
