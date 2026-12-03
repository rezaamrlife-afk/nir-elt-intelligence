
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:url_launcher/url_launcher.dart';

import 'niron_journey_panel.dart';
import 'niron_localization.dart';

import '../../core/ext.dart';
import '../shell/shell_scaffold.dart';
import '../../services/niron_api_service.dart';
import '../../services/niron_local_store.dart';
import '../../services/niron_learning_engine.dart';

enum _NironTab { journey, core, vocabulary, dictionary, dictionaryPlus, learningLab, vocabularyDrills, grammarLab, contextPractice, vocabularyNetwork, adaptiveCoach, history, savedOutputs, dashboard, backup }

class NironScreen extends StatefulWidget {
  const NironScreen({super.key});

  @override
  State<NironScreen> createState() => _NironScreenState();
}

class _NironScreenState extends State<NironScreen> {
  final _api = NironApiService();
  final FlutterTts _tts = FlutterTts();
  final _localStore = NironLocalStore();
  final _topic = TextEditingController();
  final _vocabValue = TextEditingController();
  final _dictionaryWord = TextEditingController();
  final _practiceSentence = TextEditingController();
  final _grammarAnswer = TextEditingController();
  final _clozeAnswer = TextEditingController();
  final _dictionaryPlusSearch = TextEditingController();
  final _backupImport = TextEditingController();
  String _backupExport = '';
  String? _practiceFeedback;
  String? _contextAiFeedback;
  Map<String, dynamic>? _grammarExplanation;
  String? _coachAiAdvice;
  bool? _productionSelfRating;
  int _grammarIndex = 0;
  String _drillMode = 'mixed';
  Map<String, dynamic>? _drillCurrentQuestion;
  final List<String> _drillRecentIds = <String>[];
  int _drillQuestionIndex = 0;
  int _drillCorrect = 0;
  int _drillAnswered = 0;
  String? _drillSelectedId;
  bool? _drillWasCorrect;
  String _grammarLevel = 'All';
  bool _grammarHint = false;
  Map<String, dynamic>? _grammarResult;
  String _clozeMode = 'choose';
  String? _clozeItemId;
  String? _networkSelectedId;
  final _networkSearch = TextEditingController();
  bool? _clozeCorrect;
  String? _clozeGiven;

  _NironTab _tab = _NironTab.journey;
  String _cefr = 'B1';
  String _ielts = '6.5';
  String _coreType = 'vocabulary';
  String _sourceType = 'topic';
  String _vocabMode = 'passive';
  int _count = 5;
  bool _busy = false;
  bool _focusMode = false;
  String? _error;
  String? _successMessage;
  List<Map<String, dynamic>> _learningLabHistory = [];
  Map<String, dynamic>? _coreOutput;
  String _coreResultSection = 'diagnosis';
  List<Map<String, dynamic>> _words = [];
  int _wordIndex = 0;
  bool _revealed = true;
  final Set<String> _revealedReviewIds = <String>{};
  Map<String, dynamic>? _dictionaryEntry;
  List<String> _suggestions = [];

  static const _levels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];
  static const _bands = ['5', '5.5', '6', '6.5', '7', '7.5', '8', '8.5', '9'];
  static const List<Map<String, dynamic>> _grammarBank = [
    {'id':'p1','category':'Passive voice','level':'B1','source':'People speak English in more than 60 countries.','a':'English','b':'in more than 60 countries.','answers':['is spoken','is spoken by people'],'rule':'Present simple passive = am/is/are + past participle.','hint':'Use the present form of “be” + the past participle of speak.'},
    {'id':'p2','category':'Passive voice','level':'B2','source':'The council will announce the results tomorrow.','a':'The results','b':'by the council tomorrow.','answers':['will be announced'],'rule':'Future passive = will + be + past participle.','hint':'The event is in the future; include “will be”.'},
    {'id':'c1','category':'Conditionals','level':'B1','source':'Hurry up or you will miss the train.','a':'If you','b':'up, you will miss the train.','answers':["don't hurry",'do not hurry'],'rule':'First conditional: if + present simple, will + infinitive.','hint':'The condition means “if you do NOT …”.'},
    {'id':'c2','category':'Conditionals','level':'B2','source':"I didn't study, so I failed the exam.",'a':'If I','b':", I wouldn't have failed the exam.",'answers':['had studied'],'rule':'Third conditional: if + past perfect, would have + past participle.','hint':'This is an unreal past condition; use the past perfect.'},
    {'id':'r1','category':'Reported speech','level':'B1','source':'“I am tired,” she said.','a':'She said that she','b':'tired.','answers':['was'],'rule':'Backshift: after a past reporting verb, present forms usually move one step back.','hint':'Move “am” one step back in reported speech.'},
    {'id':'r2','category':'Reported speech','level':'B2','source':'“Don\'t touch the wires,” the electrician told us.','a':'The electrician told us','b':'the wires.','answers':['not to touch','to not touch'],'rule':'Reported commands: tell + object + (not) to-infinitive.','hint':'Use a negative to-infinitive after “told us”.'},
    {'id':'rc1','category':'Relative clauses','level':'B1','source':'The man is my uncle. He lives next door.','a':'The man','b':'next door is my uncle.','answers':['who lives','that lives'],'rule':'Use who/that + verb for a defining relative clause about a person.','hint':'Replace “He” with a relative pronoun for a person.'},
    {'id':'c3','category':'Conditionals','level':'C1','source':'If I had known about the delay, I would have left earlier.','a':'Had I','b':'about the delay, I would have left earlier.','answers':['known'],'rule':'Formal third conditional inversion: remove if and place had before the subject.','hint':'“Had I” is already supplied; add the past participle of know.'},
    {'id':'rc2','category':'Relative clauses','level':'B2','source':'The book was a bestseller. I borrowed it from you.','a':'The book','b':'from you was a bestseller.','answers':['i borrowed','that i borrowed','which i borrowed'],'rule':'In an object relative clause the relative pronoun may be omitted, but the object pronoun it must not be repeated.','hint':'Use “I borrowed” or “that I borrowed”; do not add “it”.'},
    {'id':'i1','category':'Inversion & emphasis','level':'C1','source':'I had never seen such a beautiful sunset.','a':'Never','b':'such a beautiful sunset.','answers':['had i seen'],'rule':'A negative adverbial at the beginning triggers subject–auxiliary inversion.','hint':'“Had” moves before the subject after “Never”.'},
    {'id':'i2','category':'Inversion & emphasis','level':'C1','source':'You must not open this door under any circumstances.','a':'Under no circumstances','b':'this door.','answers':['must you open','may you open','should you open'],'rule':'A negative adverbial at the beginning requires inversion of the modal and subject.','hint':'Move the modal before “you”.'},
    {'id':'n1','category':'Nominalisation','level':'C1','source':'The government decided to reduce taxes, which surprised many economists.','a':"The government's",'b':'surprised many economists.','answers':['decision to reduce taxes'],'rule':'Nominalisation turns a verb into a noun phrase: decided → decision.','hint':'Use the noun form of “decided”, followed by the infinitive.'},
    {'id':'n2','category':'Nominalisation','level':'C1','source':'Prices rose sharply, and consumers were worried.','a':'The sharp','b':'in prices worried consumers.','answers':['rise','increase'],'rule':'Replace the verb rose with a noun (rise/increase), modified by an adjective.','hint':'After “The sharp” you need a noun.'},
    {'id':'m1','category':'Modals & wishes','level':'B2','source':"I'm sorry I didn't call you.",'a':'I wish','b':'you.','answers':['i had called',"i'd called"],'rule':'Wishes about past regrets use wish + past perfect.','hint':'Use “had” + the past participle of “call”.'},
    {'id':'m2','category':'Modals & wishes','level':'B2','source':"I'm sure she forgot the meeting.",'a':'She','b':'the meeting.','answers':['must have forgotten'],'rule':'A deduction about the past uses must have + past participle.','hint':'Use “must have” and the past participle of forget.'},
    {'id':'a1','category':'Academic style','level':'C1','source':'People believe that the manuscript is over 500 years old.','a':'The manuscript','b':'over 500 years old.','answers':['is believed to be'],'rule':'Impersonal passive with reporting verbs: subject + is believed + to-infinitive.','hint':'Start with the passive reporting phrase “is believed…”.'},
    {'id':'a2','category':'Academic style','level':'C2','source':'The noise annoyed me most.','a':'What','b':'most was the noise.','answers':['annoyed me'],'rule':'A pseudo-cleft (What… was…) places emphasis on the information after was.','hint':'Complete the clause with the original past-tense verb and object.'},
  ];

  String? get _motherLanguage {
    final code = context.app.locale.languageCode;
    return code == 'fa' || code == 'tr' ? code : null;
  }

  @override
  void initState() {
    super.initState();
    _refreshLearningLabHistory();
  }

  Future<void> _refreshLearningLabHistory() async {
    final history = await _localStore.getHistory();
    if (!mounted) return;
    setState(() => _learningLabHistory = history);
  }

  @override
  void dispose() {
    _api.dispose();
    unawaited(_stopTts());
    _topic.dispose();
    _vocabValue.dispose();
    _dictionaryWord.dispose();
    _practiceSentence.dispose();
    _grammarAnswer.dispose();
    _clozeAnswer.dispose();
    _networkSearch.dispose();
    _dictionaryPlusSearch.dispose();
    _backupImport.dispose();
    super.dispose();
  }

  Future<void> _openFullNiron() async {
    final uri = Uri.parse('https://nir-elt-intelligence.vercel.app/niron/');
    var opened = false;
    // Keep the complete original NIRON workspace accessible from the app
    // while Native parity is being completed. Prefer an in-app browser surface.
    try {
      opened = await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
    } catch (_) {
      // Some platforms do not provide an in-app browser implementation.
    }
    if (!opened) {
      try {
        opened = await launchUrl(uri, mode: LaunchMode.platformDefault);
      } catch (_) {
        // Report through the existing fallback below.
      }
    }
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: NironText('Unable to open the full NIRON workspace.')),
      );
    }
  }

  Future<void> _stopTts() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }

  Future<void> _speakWord(String word) async {
    final value = word.trim();
    if (value.isEmpty) return;
    try {
      await _tts.stop();
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.45);
      await _tts.speak(value);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: NironText('Speech is not available on this device.')),
        );
      }
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _successMessage = null;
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
      setState(() { _coreOutput = output; _coreResultSection = 'diagnosis'; });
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
      title: 'NIR Intelligence · NIRON Workspace',
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: ListView(
            padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 12 : 20),
            children: [
              if (_focusMode) ...[
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: OutlinedButton.icon(
                    onPressed: () => setState(() => _focusMode = false),
                    icon: const Icon(Icons.close_fullscreen),
                    label: NironText('Exit Focus Mode · ' + _tab.name),
                  ),
                ),
                const SizedBox(height: 12),
              ] else ...[
                _header(context),
                const SizedBox(height: 10),
                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _openFullNiron,
                      icon: const Icon(Icons.open_in_new),
                      label: const NironText('Open full NIRON workspace'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => setState(() => _focusMode = true),
                      icon: const Icon(Icons.center_focus_strong),
                      label: const NironText('Focus Mode'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _tabs(context),
                const SizedBox(height: 18),
              ],
              if (_error != null) _errorCard(context),
              if (_successMessage != null) _successCard(context),
              if (_busy) const LinearProgressIndicator(),
              const SizedBox(height: 10),
              switch (_tab) {
                _NironTab.journey => NironJourneyPanel(
                    onOpenCore: () => setState(() => _tab = _NironTab.core),
                    onOpenVocabulary: () => setState(() => _tab = _NironTab.vocabulary),
                    onOpenGrammar: () => setState(() => _tab = _NironTab.grammarLab),
                    onOpenModule: (module) => setState(() {
                      _tab = _NironTab.values.firstWhere(
                        (tab) => tab.name == module,
                        orElse: () => _NironTab.journey,
                      );
                    }),
                  ),
                _NironTab.core => _corePanel(context),
                _NironTab.vocabulary => _vocabularyPanel(context),
                _NironTab.dictionary => _dictionaryPanel(context),
                _NironTab.dictionaryPlus => _dictionaryPlusPanel(context),
                _NironTab.learningLab => _learningLabPanel(context),
                _NironTab.vocabularyDrills => _vocabularyDrillsPanel(context),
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
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 380 ? 14 : 20),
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
                NironText('NIRON', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                SizedBox(height: 4),
                NironText('Grammar & Vocabulary Intelligence', style: TextStyle(fontSize: 13)),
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
      (_NironTab.vocabularyDrills, 'Adaptive Drills', Icons.quiz_outlined),
      (_NironTab.grammarLab, 'Grammar Lab', Icons.rule_outlined),
      (_NironTab.contextPractice, 'Context Practice', Icons.edit_note_outlined),
      (_NironTab.vocabularyNetwork, 'Word Network', Icons.hub_outlined),
      (_NironTab.adaptiveCoach, 'Adaptive Coach', Icons.auto_awesome_outlined),
      (_NironTab.history, 'History', Icons.history),
      (_NironTab.savedOutputs, 'Saved Outputs', Icons.bookmarks_outlined),
      (_NironTab.dashboard, 'Progress', Icons.insights_outlined),
      (_NironTab.backup, 'Backup', Icons.backup_outlined),
    ];
    void selectTab(_NironTab? value) {
      if (value == null) return;
      setState(() {
        _tab = value;
        _error = null;
        _successMessage = null;
      });
    }

    // On phones, expose every module in a single full-width selector instead
    // of requiring users to discover and horizontally swipe a long chip row.
    if (MediaQuery.sizeOf(context).width < 600) {
      return DropdownButtonFormField<_NironTab>(
        value: _tab,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: NironL10n.translate(context, 'NIRON module'),
          prefixIcon: Icon(Icons.grid_view_rounded),
          border: OutlineInputBorder(),
        ),
        selectedItemBuilder: (context) => [
          for (final item in tabs)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: NironText(item.$2, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
        ],
        items: [
          for (final item in tabs)
            DropdownMenuItem<_NironTab>(
              value: item.$1,
              child: Row(
                children: [
                  Icon(item.$3, size: 18),
                  const SizedBox(width: 10),
                  Expanded(child: NironText(item.$2, maxLines: 1, overflow: TextOverflow.ellipsis)),
                  if (item.$1 == _tab) const Icon(Icons.check_rounded, size: 18),
                ],
              ),
            ),
        ],
        onChanged: _busy ? null : selectTab,
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        children: [
          for (final item in tabs)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                selected: _tab == item.$1,
                avatar: Icon(item.$3, size: 17),
                label: NironText(item.$2),
                onSelected: (_) => selectTab(item.$1),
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
            const NironText('Learning settings', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              children: [
                SizedBox(
                  width: 150,
                  child: DropdownButtonFormField<String>(
                    value: _cefr,
                    decoration: InputDecoration(labelText: NironL10n.translate(context, 'CEFR level')),
                    items: _levels.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                    onChanged: _busy ? null : (v) => setState(() => _cefr = v ?? _cefr),
                  ),
                ),
                SizedBox(
                  width: 150,
                  child: DropdownButtonFormField<String>(
                    value: _ielts,
                    decoration: InputDecoration(labelText: NironL10n.translate(context, 'IELTS target')),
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
                const NironText('NIRON Core Intelligence', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                const SizedBox(height: 6),
                const NironText('Analyse grammar structures or vocabulary with CEFR and IELTS alignment.'),
                const SizedBox(height: 14),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'vocabulary', label: NironText('Vocabulary'), icon: Icon(Icons.menu_book_outlined)),
                    ButtonSegment(value: 'grammar', label: NironText('Grammar'), icon: Icon(Icons.rule_folder_outlined)),
                  ],
                  selected: {_coreType},
                  onSelectionChanged: _busy ? null : (v) => setState(() => _coreType = v.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _topic,
                  minLines: 1,
                  maxLines: 3,
                  decoration: InputDecoration(
                    labelText: NironL10n.translate(context, 'Word, phrase, or grammar structure'),
                    hintText: NironL10n.translate(context, 'e.g. present perfect / sustainable development'),
                    border: OutlineInputBorder(),
                  ),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _analyze(),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _busy ? null : _analyze,
                  icon: const Icon(Icons.auto_awesome),
                  label: const NironText('Analyse with NIRON'),
                ),
              ],
            ),
          ),
        ),
        if (_coreOutput != null) ...[
          const SizedBox(height: 16),
          _coreResultPanel(context),
          if (_coreType == 'grammar')
            OutlinedButton.icon(
              onPressed: () async {
                await _localStore.saveGrammarNote(title: _topic.text, analysis: _coreOutput!);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: NironText('Grammar analysis saved in NIR Intelligence.')),
                  );
                }
              },
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const NironText('Save to Grammar Lab'),
            ),
        ],
      ],
    );
  }

  Widget _coreResultPanel(BuildContext context) {
    const sections = [
      ('diagnosis', 'Diagnosis', Icons.psychology_outlined),
      ('analysis', 'Analysis', Icons.analytics_outlined),
      ('practice', 'Practice', Icons.edit_note_outlined),
      ('pathway', 'Pathway', Icons.route_outlined),
      ('definitions', 'Definitions', Icons.menu_book_outlined),
    ];
    final data = _coreOutput ?? <String, dynamic>{};
    final children = <Widget>[];
    switch (_coreResultSection) {
      case 'diagnosis':
        for (final key in ['diagnosis', 'analysis', 'core_content']) {
          final value = data[key];
          if (value is Map) children.add(_renderMap(context, Map<String, dynamic>.from(value), title: _pretty(key)));
        }
        break;
      case 'analysis':
        for (final key in ['ielts_application', 'error_intelligence']) {
          final value = data[key];
          if (value is Map) children.add(_renderMap(context, Map<String, dynamic>.from(value), title: _pretty(key)));
        }
        break;
      case 'practice':
      case 'pathway':
        final value = data[_coreResultSection];
        if (value is Map) children.add(_renderMap(context, Map<String, dynamic>.from(value), title: _pretty(_coreResultSection)));
        break;
      case 'definitions':
        final value = data['definitions'];
        if (value is List) {
          for (var index = 0; index < value.length; index++) {
            final entry = value[index];
            if (entry is Map) children.add(_renderMap(context, Map<String, dynamic>.from(entry), title: 'Definition ' + (index + 1).toString()));
          }
        }
        if (children.isEmpty) children.add(const Card(child: Padding(padding: EdgeInsets.all(14), child: NironText('No definitions were returned for this analysis.'))));
        break;
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const NironText('NIRON Intelligence Report', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
        for (final section in sections)
          Padding(padding: const EdgeInsetsDirectional.only(end: 8), child: ChoiceChip(
            avatar: Icon(section.$3, size: 17),
            label: NironText(section.$2),
            selected: _coreResultSection == section.$1,
            onSelected: (_) => setState(() => _coreResultSection = section.$1),
          )),
      ])),
      const SizedBox(height: 10),
      ...children,
    ]);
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
                const NironText('Vocabulary Hub', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                const SizedBox(height: 6),
                const NironText('Generate vocabulary from a word, phrase, or topic.'),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'word', label: NironText('Word')),
                    ButtonSegment(value: 'phrase', label: NironText('Phrase')),
                    ButtonSegment(value: 'topic', label: NironText('Topic')),
                  ],
                  selected: {_sourceType},
                  onSelectionChanged: _busy ? null : (v) => setState(() => _sourceType = v.first),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _vocabValue,
                  decoration: InputDecoration(
                    labelText: NironL10n.translate(context, 'Input'),
                    hintText: NironL10n.translate(context, 'e.g. research / climate change'),
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _generateVocabulary(),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const NironText('Words'),
                    for (final n in [3, 5, 7])
                      ChoiceChip(label: NironText('$n'), selected: _count == n, onSelected: _busy ? null : (_) => setState(() => _count = n)),
                    const SizedBox(width: 8),
                    DropdownButton<String>(
                      value: _vocabMode,
                      items: const [
                        DropdownMenuItem(value: 'passive', child: NironText('Passive')),
                        DropdownMenuItem(value: 'active', child: NironText('Active')),
                        DropdownMenuItem(value: 'ielts', child: NironText('IELTS')),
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
                  label: const NironText('Generate vocabulary'),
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
    final compactNavigation = MediaQuery.sizeOf(context).width < 380;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                NironText('Word ${_wordIndex + 1} of ${_words.length}', style: TextStyle(color: c.primary, fontWeight: FontWeight.w600)),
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
                child: NironText('Think of the meaning and an example. Reveal when ready.', textAlign: TextAlign.center),
              ),
            if (isActive && !_revealed)
              OutlinedButton(onPressed: () => setState(() => _revealed = true), child: const NironText('Reveal answer')),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                final savedWord = Map<String, dynamic>.from(word);
                final sourceSet = _vocabValue.text.trim();
                if (sourceSet.isNotEmpty) savedWord.putIfAbsent('set', () => sourceSet);
                await _localStore.addVocabulary(savedWord, cefr: _cefr);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: NironText('Saved to your NIR Intelligence Learning Lab.')),
                );
              },
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const NironText('Add to Learning Lab'),
            ),
            const SizedBox(height: 10),
            if (compactNavigation)
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: _wordIndex == 0 ? null : () => setState(() {
                      _wordIndex--;
                      _revealed = _vocabMode != 'active';
                    }),
                    icon: const Icon(Icons.chevron_left),
                    label: const NironText('Previous'),
                  ),
                  FilledButton.icon(
                    onPressed: _wordIndex >= _words.length - 1 ? null : () => setState(() {
                      _wordIndex++;
                      _revealed = _vocabMode != 'active';
                    }),
                    icon: const Icon(Icons.chevron_right),
                    label: const NironText('Next'),
                  ),
                ],
              )
            else
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _wordIndex == 0 ? null : () => setState(() {
                      _wordIndex--;
                      _revealed = _vocabMode != 'active';
                    }),
                    icon: const Icon(Icons.chevron_left),
                    label: const NironText('Previous'),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: _wordIndex >= _words.length - 1 ? null : () => setState(() {
                      _wordIndex++;
                      _revealed = _vocabMode != 'active';
                    }),
                    icon: const Icon(Icons.chevron_right),
                    label: const NironText('Next'),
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
                const NironText('Learner’s Dictionary', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17)),
                const SizedBox(height: 6),
                const NironText('Definitions, IPA, examples, patterns, collocations and learner notes.'),
                const SizedBox(height: 12),
                TextField(
                  controller: _dictionaryWord,
                  decoration: InputDecoration(
                    labelText: NironL10n.translate(context, 'English word or phrase'),
                    hintText: NironL10n.translate(context, 'e.g. sustainable'),
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _lookupDictionary(),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _busy ? null : () => _lookupDictionary(),
                  icon: const Icon(Icons.search),
                  label: const NironText('Look up'),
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
                  const NironText('Did you mean?', style: TextStyle(fontWeight: FontWeight.w700)),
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
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: OutlinedButton.icon(
              onPressed: () => _speakWord(_dictionaryEntry!['headword']?.toString() ?? _dictionaryWord.text),
              icon: const Icon(Icons.volume_up_outlined),
              label: const NironText('Pronounce word'),
            ),
          ),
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
        }).toList()
          ..sort((a, b) {
            final aDue = DateTime.tryParse((a['dueAt'] ?? '').toString()) ?? DateTime.fromMillisecondsSinceEpoch(0);
            final bDue = DateTime.tryParse((b['dueAt'] ?? '').toString()) ?? DateTime.fromMillisecondsSinceEpoch(0);
            return aDue.compareTo(bDue);
          });
        final mastered = items.where((item) => ((item['stage'] as num?)?.toInt() ?? 0) >= 4).length;
        final learning = items.where((item) {
          final stage = (item['stage'] as num?)?.toInt() ?? 0;
          return stage > 0 && stage < 4;
        }).length;
        final newWords = items.length - mastered - learning;
        final totalReviews = items.fold<int>(
          0,
          (total, item) => total + ((item['reviews'] as num?)?.toInt() ?? 0),
        );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const NironText('Learning Lab', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    const NironText('Your independent NIR Intelligence vocabulary memory and spaced-repetition workspace.'),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        Chip(label: NironText('Saved: ${items.length}')),
                        Chip(label: NironText('Due now: ${dueItems.length}')),
                        Chip(label: NironText('New: $newWords')),
                        Chip(label: NironText('Learning: $learning')),
                        Chip(label: NironText('Mastered: $mastered')),
                        Chip(label: NironText('Reviews: $totalReviews')),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const NironText('This Learning Lab stores data only in NIR Intelligence on this device. It does not read or modify original NIRON accounts, browser storage, or Supabase.',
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
                  child: NironText('Your Learning Lab is empty. Generate vocabulary in Vocabulary Hub and tap “Add to Learning Lab”.'),
                ),
              )
            else ...[
              NironText('Review queue · ${dueItems.length} due', style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              const NironText('Reviews are ordered by due time, with the oldest due item first. Choose Again, Hard, Good or Easy after revealing the answer.',
                style: TextStyle(fontSize: 12),
              ),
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
                            IconButton(
                              tooltip: NironL10n.translate(context, 'Pronounce word'),
                              onPressed: () => _speakWord(item['term']?.toString() ?? ''),
                              icon: const Icon(Icons.volume_up_outlined),
                            ),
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
                          const NironText('How well did you recall it?', style: TextStyle(fontWeight: FontWeight.w700)),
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
                                  child: NironText(grade.$2),
                                ),
                            ],
                          ),
                        ] else ...[
                          const SizedBox(height: 10),
                          FilledButton.tonal(
                            onPressed: () => setState(() => _revealedReviewIds.add(item['id'].toString())),
                            child: const NironText('Reveal meaning & example'),
                          ),
                        ],
                        OutlinedButton.icon(
                          onPressed: _busy ? null : () => _createVocabularyAiPractice(item),
                          icon: const Icon(Icons.auto_awesome),
                          label: const NironText('Create AI practice'),
                        ),
                        _learningLabPracticeResult(item),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: IconButton(
                            tooltip: NironL10n.translate(context, 'Remove from this Learning Lab'),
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
                const Card(child: Padding(padding: EdgeInsets.all(16), child: NironText('You are up to date. Come back when your next review is due.'))),
              const SizedBox(height: 8),
              const NironText('All saved vocabulary', style: TextStyle(fontWeight: FontWeight.w700)),
              for (final item in items.where((entry) => !dueItems.contains(entry)))
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(item['term']?.toString() ?? ''),
                          subtitle: Text(() {
                            final due = DateTime.tryParse((item['dueAt'] ?? '').toString())?.toLocal();
                            final dueLabel = due == null
                                ? 'Review due now'
                                : due.isAfter(now)
                                    ? 'Next review: ${due.toString().split('.').first}'
                                    : 'Review due now';
                            return 'Stage ${item['stage'] ?? 0} · Reviews ${item['reviews'] ?? 0} · $dueLabel';
                          }()),
                        ),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            OutlinedButton.icon(
                              onPressed: _busy ? null : () => _createVocabularyAiPractice(item),
                              icon: const Icon(Icons.auto_awesome),
                              label: const NironText('Create AI practice'),
                            ),
                            IconButton(
                              tooltip: NironL10n.translate(context, 'Remove'),
                              icon: const Icon(Icons.delete_outline),
                              onPressed: () async {
                                await _localStore.remove(item['id'].toString());
                                if (mounted) setState(() {});
                              },
                            ),
                          ],
                        ),
                        _learningLabPracticeResult(item),
                      ],
                    ),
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
              NironText('Dictionary+', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              SizedBox(height: 6),
              NironText('Your personal dictionary collection. Look up a word in Learner’s Dictionary, then save its entry and your own note here.'),
            ]),
          )),
          TextField(
            controller: _dictionaryPlusSearch,
            decoration: InputDecoration(prefixIcon: Icon(Icons.search), labelText: NironL10n.translate(context, 'Search saved words'), border: OutlineInputBorder()),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 10),
          if (_dictionaryEntry != null)
            Card(child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                NironText('Current lookup: ${_dictionaryEntry!['headword'] ?? _dictionaryWord.text}', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    await _localStore.saveDictionaryEntry(_dictionaryEntry!);
                    if (mounted) setState(() {});
                  },
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: const NironText('Save current dictionary entry'),
                ),
              ]),
            )),
          if (filtered.isEmpty)
            const Card(child: Padding(padding: EdgeInsets.all(16), child: NironText('No matching saved entries. Look up a word and save it from Learner’s Dictionary.'))),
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
                      decoration: InputDecoration(labelText: NironL10n.translate(context, 'My learner note'), border: OutlineInputBorder()),
                      onChanged: (note) async {
                        await _localStore.saveDictionaryEntry(
                          Map<String, dynamic>.from(item['entry'] as Map),
                          note: note,
                        );
                      },
                    ),
                    Align(alignment: AlignmentDirectional.centerEnd, child: IconButton(
                      tooltip: NironL10n.translate(context, 'Remove from Dictionary+'),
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
            const Expanded(child: NironText('Recent activity', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800))),
            TextButton(
              onPressed: items.isEmpty ? null : () async {
                await _localStore.clearHistory();
                if (mounted) setState(() {});
              },
              child: const NironText('Clear history'),
            ),
          ]),
          if (items.isEmpty)
            const Card(child: Padding(padding: EdgeInsets.all(16), child: NironText('Your NIR Intelligence activity will appear here.'))),
          for (final item in items)
            Card(child: ListTile(
              leading: const Icon(Icons.history),
              title: Text(item['title']?.toString() ?? ''),
              subtitle: NironText('${item['type'] ?? 'Activity'} · ${item['createdAt']?.toString().split('T').first ?? ''}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                final data = item['data'];
                if (data is Map) {
                  showDialog<void>(
                    context: context,
                    builder: (dialogContext) => AlertDialog(
                      title: Text(item['title']?.toString() ?? 'History item'),
                      content: SizedBox(
                        width: (MediaQuery.sizeOf(dialogContext).width - 64).clamp(0.0, 520.0),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(dialogContext).height * .65),
                          child: SingleChildScrollView(
                            child: _renderMap(context, Map<String, dynamic>.from(data), title: item['type']?.toString() ?? 'Saved result'),
                          ),
                        ),
                      ),
                      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const NironText('Close'))],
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
          const NironText('Saved Outputs', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          if (_coreOutput != null)
            OutlinedButton.icon(
              onPressed: () async {
                await _localStore.saveOutput(type: 'Core', title: _topic.text.trim(), data: _coreOutput!);
                if (mounted) setState(() {});
              },
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const NironText('Save current Core analysis'),
            ),
          if (_dictionaryEntry != null)
            OutlinedButton.icon(
              onPressed: () async {
                await _localStore.saveOutput(type: 'Dictionary', title: _dictionaryEntry!['headword']?.toString() ?? _dictionaryWord.text, data: _dictionaryEntry!);
                if (mounted) setState(() {});
              },
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const NironText('Save current dictionary entry'),
            ),
          if (items.isEmpty)
            const Card(child: Padding(padding: EdgeInsets.all(16), child: NironText('No saved outputs yet. Save a Core analysis or dictionary entry here.'))),
          for (final item in items)
            Card(child: ExpansionTile(
              title: Text(item['title']?.toString() ?? ''),
              subtitle: NironText('${item['type'] ?? ''} · ${item['createdAt']?.toString().split('T').first ?? ''}'),
              children: [
                if (item['data'] is Map)
                  Padding(padding: const EdgeInsets.all(12), child: _renderMap(context, Map<String, dynamic>.from(item['data'] as Map), title: 'Saved output')),
                Align(alignment: AlignmentDirectional.centerEnd, child: IconButton(
                  tooltip: NironL10n.translate(context, 'Remove saved output'),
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
        _localStore.getPracticeLog(),
        _localStore.getItems(),
      ]),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final vocab = snapshot.data![0] as Map<String, int>;
        final grammar = snapshot.data![1] as List;
        final history = snapshot.data![2] as List;
        final saved = snapshot.data![3] as List;
        final dictionary = snapshot.data![4] as List;
        final practice = (snapshot.data![5] as List).whereType<Map<String, dynamic>>().toList();
        final vocabularyItems = (snapshot.data![6] as List).whereType<Map<String, dynamic>>().toList();
        final correct = practice.where((entry) => entry['correct'] == true).length;
        final accuracy = practice.isEmpty ? null : (correct * 100 / practice.length).round();
        final now = DateTime.now();
        final lastSevenEntries = practice.where((entry) {
          final date = DateTime.tryParse((entry['createdAt'] ?? '').toString());
          return date != null && !date.isBefore(now.subtract(const Duration(days: 7)));
        }).toList();
        final lastSevenDays = lastSevenEntries.length;
        final lastSevenCorrect = lastSevenEntries.where((entry) => entry['correct'] == true).length;
        final lastSevenAccuracy = lastSevenEntries.isEmpty
            ? null
            : (lastSevenCorrect * 100 / lastSevenEntries.length).round();
        final activeDays = practice.map((entry) {
          final date = DateTime.tryParse((entry['createdAt'] ?? '').toString());
          return date == null ? null : DateTime(date.year, date.month, date.day);
        }).whereType<DateTime>().toSet();
        var streak = 0;
        var day = DateTime(now.year, now.month, now.day);
        if (!activeDays.contains(day)) day = day.subtract(const Duration(days: 1));
        while (activeDays.contains(day)) {
          streak++;
          day = day.subtract(const Duration(days: 1));
        }
        final byCategory = <String, List<Map<String, dynamic>>>{};
        for (final entry in practice) {
          final category = (entry['category'] ?? entry['kind'] ?? 'Other').toString();
          byCategory.putIfAbsent(category, () => []).add(entry);
        }
        final evidence = byCategory.entries.where((entry) => entry.value.length >= 2).map((entry) {
          final wins = entry.value.where((item) => item['correct'] == true).length;
          return (category: entry.key, attempts: entry.value.length, accuracy: wins / entry.value.length);
        }).toList()
          ..sort((a, b) => a.accuracy.compareTo(b.accuracy));
        Widget metric(String label, String value, IconData icon) => Card(
          child: Padding(padding: const EdgeInsets.all(14), child: Row(children: [
            Icon(icon), const SizedBox(width: 12),
            Expanded(child: NironText(label)),
            NironText(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          ])),
        );
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const NironText('Progress Dashboard', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          metric('Vocabulary saved', (vocab['total'] ?? 0).toString(), Icons.menu_book_outlined),
          metric('Reviews due', (vocab['due'] ?? 0).toString(), Icons.schedule),
          metric('Mastered vocabulary', (vocab['mastered'] ?? 0).toString(), Icons.verified_outlined),
          metric('Practice attempts', practice.length.toString(), Icons.fact_check_outlined),
          metric('Practice accuracy', accuracy == null ? 'Not enough data' : '$accuracy%', Icons.track_changes_outlined),
          metric('Practice sessions · last 7 days', lastSevenDays.toString(), Icons.calendar_today_outlined),
          metric('7-day accuracy', lastSevenAccuracy == null ? 'Not enough data' : '$lastSevenAccuracy%', Icons.insights_outlined),
          metric('Current activity streak', '$streak days', Icons.local_fire_department_outlined),
          metric('Grammar notes', grammar.length.toString(), Icons.rule_outlined),
          metric('Dictionary+ entries', dictionary.length.toString(), Icons.library_books_outlined),
          metric('Saved outputs', saved.length.toString(), Icons.bookmarks_outlined),
          metric('History records', history.length.toString(), Icons.history),
          const SizedBox(height: 12),
          const NironText('Mastery pathway', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Builder(builder: (context) {
            const stages = ['Recognition', 'Controlled', 'Semi-controlled', 'Free production', 'Consolidated'];
            final counts = List<int>.filled(5, 0);
            for (final item in vocabularyItems) {
              final stage = NironLearningEngine.vocabularyStage(item).clamp(0, 4).toInt();
              counts[stage]++;
            }
            return Card(child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (var i = 0; i < stages.length; i++) ...[
                  Row(children: [
                    Expanded(child: Text(stages[i])),
                    NironText('${counts[i]}'),
                  ]),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: vocabularyItems.isEmpty ? 0 : counts[i] / vocabularyItems.length,
                  ),
                  const SizedBox(height: 9),
                ],
              ]),
            ));
          }),
          const SizedBox(height: 8),
          const NironText('CEFR vocabulary progress', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Card(child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final level in ['A1', 'A2', 'B1', 'B2', 'C1', 'C2']) ...[
                Builder(builder: (context) {
                  final levelItems = vocabularyItems.where((item) => (item['cefr'] ?? '').toString().toUpperCase() == level).toList();
                  final mastery = levelItems.isEmpty ? 0 : (levelItems.map(NironLearningEngine.vocabularyMastery).reduce((a, b) => a + b) / levelItems.length).round();
                  return Row(children: [
                    SizedBox(width: 34, child: Text(level, style: const TextStyle(fontWeight: FontWeight.w800))),
                    Expanded(child: LinearProgressIndicator(value: mastery / 100)),
                    const SizedBox(width: 10),
                    SizedBox(width: 52, child: Text(levelItems.isEmpty ? '—' : '$mastery%', textAlign: TextAlign.end)),
                  ]);
                }),
                const SizedBox(height: 10),
              ],
              const NironText('These are saved-word mastery indicators based on recall, context and production records. They are not an official CEFR placement result.', style: TextStyle(fontSize: 12)),
            ]),
          )),
          const SizedBox(height: 8),
          const NironText('Activity · last 14 days', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Builder(builder: (context) {
            final today = DateTime(now.year, now.month, now.day);
            final counts = List<int>.generate(14, (index) {
              final date = today.subtract(Duration(days: 13 - index));
              return practice.where((entry) {
                final created = DateTime.tryParse((entry['createdAt'] ?? '').toString());
                return created != null && created.year == date.year && created.month == date.month && created.day == date.day;
              }).length;
            });
            final maxCount = counts.fold<int>(1, (a, b) => a > b ? a : b);
            return Card(child: Padding(
              padding: const EdgeInsets.all(14),
              child: SizedBox(
                height: 104,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final count in counts)
                      Expanded(child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Tooltip(
                          message: '$count practice records',
                          child: Container(
                            height: 12 + 76 * count / maxCount,
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.primary.withOpacity(count == 0 ? 0.18 : 0.8),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      )),
                  ],
                ),
              ),
            ));
          }),
          const SizedBox(height: 12),
          const NironText('Evidence-based learning diagnosis', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          if (practice.isEmpty)
            const Card(child: Padding(
              padding: EdgeInsets.all(14),
              child: NironText('No practice evidence yet. Complete Grammar Lab, Context Practice, or rate a sentence in Production to build your personal diagnosis.'),
            ))
          else
            Card(child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                NironText('${practice.length} recorded responses', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                const NironText('Accuracy combines scored grammar and cloze answers with your own production self-ratings. It is not an external proficiency estimate.'),
                const SizedBox(height: 10),
                for (final entry in byCategory.entries) ...[
                  Row(children: [
                    Expanded(child: Text(entry.key)),
                    NironText('${(entry.value.where((item) => item['correct'] == true).length * 100 / entry.value.length).round()}% · ${entry.value.where((item) => item['correct'] == true).length}/${entry.value.length}'),
                  ]),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: entry.value.where((item) => item['correct'] == true).length / entry.value.length,
                  ),
                  const SizedBox(height: 10),
                ],
                if (evidence.isNotEmpty)
                  NironText('Area needing attention: ${evidence.first.category} (${(evidence.first.accuracy * 100).round()}% across ${evidence.first.attempts} attempts).',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                if (evidence.isEmpty)
                  const NironText('Complete at least two responses in one category to identify a reliable area for attention.'),
              ]),
            )),
          const SizedBox(height: 8),
          const NironText('All figures are based only on NIR Intelligence data stored locally on this device. Original NIRON account data and cloud progress are not connected here.', style: TextStyle(fontSize: 12)),
        ]);
      },
    );
  }

  Widget _backupPanel(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Card(child: Padding(
        padding: EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          NironText('Backup & Recovery', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          SizedBox(height: 6),
          NironText('Export or restore only NIR Intelligence local data. This does not connect to, import from, or modify original NIRON.'),
        ]),
      )),
      FilledButton.icon(
        onPressed: () async {
          final data = await _localStore.exportBackup();
          if (mounted) setState(() => _backupExport = data);
        },
        icon: const Icon(Icons.download_outlined),
        label: const NironText('Generate backup JSON'),
      ),
      if (_backupExport.isNotEmpty) ...[
        const SizedBox(height: 8),
        const NironText('Copy this JSON and keep it somewhere safe:'),
        SelectableText(_backupExport, style: const TextStyle(fontSize: 11)),
      ],
      const SizedBox(height: 16),
      TextField(
        controller: _backupImport,
        minLines: 4,
        maxLines: 8,
        decoration: InputDecoration(
          labelText: NironL10n.translate(context, 'Paste a NIR Intelligence backup JSON'),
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
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: NironText('Restored $count new records. Existing local data was kept.')));
          } on FormatException catch (error) {
            setState(() => _error = error.message);
          } catch (_) {
            setState(() => _error = 'Backup could not be restored.');
          }
        },
        icon: const Icon(Icons.restore),
        label: const NironText('Restore backup'),
      ),
    ]);
  }

  String _normalisePractice(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r"[‘’]"), "'")
      .replaceAll(RegExp(r"[^a-z0-9' ]+"), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  Future<void> _explainGrammarWithAi(Map<String, dynamic> question) async {
    await _run(() async {
      final result = await _api.analyze(
        topic: '${question['category']}: ${question['rule']} Example: ${question['source']} Target: ${question['a']} ____ ${question['b']}. Accepted answer: ${(question['answers'] as List).join(' / ')}.',
        cefrLevel: _cefr,
        ieltsBand: _ielts,
        type: 'grammar',
        motherLanguage: _motherLanguage,
      );
      final output = Map<String, dynamic>.from(result['output'] as Map);
      await _localStore.addHistory(
        type: 'AI Grammar Explanation',
        title: question['category']?.toString() ?? 'Grammar',
        data: output,
      );
      if (mounted) setState(() => _grammarExplanation = output);
    });
  }

  Future<void> _reviewSentenceWithAi() async {
    final sentence = _practiceSentence.text.trim();
    if (sentence.isEmpty) return;
    if (sentence.length > 10000) {
      setState(() => _error = 'Please keep feedback text under 10,000 characters.');
      return;
    }
    await _run(() async {
      final vocabulary = await _localStore.getItems();
      final evidence = NironLearningEngine.contextFeedback(
        sentence: sentence,
        cefrLevel: _cefr,
        vocabulary: vocabulary,
      );
      final savedTerms = vocabulary
          .take(30)
          .map((item) => (item['term'] ?? '').toString().trim())
          .where((term) => term.isNotEmpty)
          .join(', ');
      String feedback;
      var method = 'local-pattern-analysis-fallback';
      try {
        final aiFeedback = await _api.chat(
          systemPrompt: 'You are NIRON Context Practice, an expert ELT writing and grammar tutor. Give accurate, actionable feedback for the learner CEFR target. Do not invent a CEFR or IELTS score, do not claim a formal assessment, and distinguish clear errors from optional style improvements. Keep the original meaning. Use English for the main feedback. If the mother language is fa or tr, add a short, accurate explanation in that language after the English feedback.',
          userPrompt: 'Learner CEFR target: $_cefr\nIELTS target: $_ielts (guidance only; do not score).\nMother language: ${_motherLanguage ?? 'none'}.\nSaved vocabulary: ${savedTerms.isEmpty ? 'none' : savedTerms}.\nLearner sentence: $sentence\nLocal pattern evidence (supporting evidence, not a score):\n$evidence\n\nReturn: 1) corrected version, 2) specific grammar/word-choice/punctuation feedback, 3) one stronger alternative if useful, 4) one short practice task. Do not overcorrect acceptable language.',
        );
        feedback = 'NIRON AI feedback\n$aiFeedback\n\nLocal learning evidence\n$evidence';
        method = 'niron-worker-ai-plus-local-evidence';
      } on NironApiException {
        feedback = 'NIRON AI feedback is temporarily unavailable. The local pattern review is shown below.\n\n$evidence';
      }
      await _localStore.addHistory(
        type: 'NIRON Context Feedback',
        title: sentence.length > 42 ? '${sentence.substring(0, 42)}…' : sentence,
        data: {'feedback': feedback, 'cefrTarget': _cefr, 'ieltsTarget': _ielts, 'original': sentence, 'method': method},
      );
      if (mounted) setState(() => _contextAiFeedback = feedback);
    });
  }

  Future<void> _generateAiCoachAdvice() async {
    await _run(() async {
      final vocabulary = await _localStore.getItems();
      final logs = await _localStore.getPracticeLog();
      final localPlan = NironLearningEngine.adaptiveCoachAdvice(
        vocabulary: vocabulary,
        practiceLog: logs,
        cefrTarget: _cefr,
        ieltsTarget: _ielts,
      );
      final now = DateTime.now();
      final dueWords = vocabulary.where((item) {
        final dueAt = DateTime.tryParse((item['dueAt'] ?? '').toString());
        return dueAt == null || !dueAt.isAfter(now);
      }).take(30).map((item) => (item['term'] ?? '').toString()).where((term) => term.isNotEmpty).join(', ');
      final evidenceRows = logs.take(40).map((item) {
        return '${item['kind'] ?? 'practice'} | ${item['category'] ?? 'General'} | correct: ${item['correct'] ?? 'not scored'}';
      }).join('\n');
      String advice;
      var method = 'local-learning-evidence-fallback';
      try {
        final aiAdvice = await _api.chat(
          systemPrompt: 'You are NIRON Adaptive Coach, an evidence-led ELT learning planner. Use only the supplied learner records; never invent progress, scores, weaknesses, or mastery. Do not treat self-ratings as objective scores. Prioritise overdue spaced-repetition vocabulary and demonstrated practice gaps. Do not claim an official CEFR or IELTS result. Write a practical, motivating 7-day plan with measurable daily actions. Main plan in English; if mother language is fa or tr, finish with a concise explanation in that language.',
          userPrompt: 'CEFR target: $_cefr\nIELTS target: $_ielts (target only, not a measured score).\nMother language: ${_motherLanguage ?? 'none'}.\nSaved vocabulary count: ${vocabulary.length}.\nDue vocabulary: ${dueWords.isEmpty ? 'none recorded' : dueWords}.\nRecent practice evidence (up to 40 records, newest first):\n${evidenceRows.isEmpty ? 'No scored practice records yet.' : evidenceRows}\n\nExisting deterministic NIRON recommendation: $localPlan\n\nCreate a personalised 7-day plan. Explicitly state when evidence is insufficient. Include vocabulary review, grammar/context production, short retrieval practice, and a weekly reflection. Do not change or claim to sync learner records.',
        );
        advice = '$aiAdvice\n\nLocal evidence summary\n$localPlan';
        method = 'niron-worker-ai-plus-local-learning-evidence';
      } on NironApiException {
        advice = 'NIRON AI Coach is temporarily unavailable. The local evidence-based plan is shown below.\n\n$localPlan';
      }
      await _localStore.addHistory(
        type: 'NIRON Adaptive Coach',
        title: 'Learning recommendation · ${DateTime.now().toIso8601String().split('T').first}',
        data: {'advice': advice, 'cefrTarget': _cefr, 'ieltsTarget': _ielts, 'method': method},
      );
      if (mounted) setState(() => _coachAiAdvice = advice);
    });
  }

  Widget _learningLabPracticeResult(Map<String, dynamic> item) {
    final term = (item['term'] ?? '').toString().trim();
    final itemId = item['id']?.toString();
    Map<String, dynamic>? saved;
    for (final entry in _learningLabHistory) {
      if (entry['type'] != 'NIRON Learning Lab AI Practice') continue;
      final data = entry['data'];
      if (data is! Map) continue;
      final record = Map<String, dynamic>.from(data);
      final savedId = record['vocabularyId']?.toString();
      final savedTerm = (record['word'] ?? entry['title'] ?? '').toString().trim();
      if ((itemId != null && savedId == itemId) ||
          (savedId == null && savedTerm.toLowerCase() == term.toLowerCase())) {
        saved = record;
        break;
      }
    }
    final practice = (saved?['practice'] ?? '').toString().trim();
    if (practice.isEmpty) return const SizedBox.shrink();

    final isAi = saved?['method'] == 'original-niron-api';
    final colors = Theme.of(context).colorScheme;
    return Card(
      color: isAi ? colors.surfaceContainerHighest : colors.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  isAi ? Icons.auto_awesome : Icons.info_outline,
                  color: isAi ? colors.primary : colors.onTertiaryContainer,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isAi ? 'AI-generated practice' : 'Local practice fallback',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SelectableText(practice, style: const TextStyle(height: 1.45)),
          ],
        ),
      ),
    );
  }

  Future<void> _createVocabularyAiPractice(Map<String, dynamic> item) async {
    final term = (item['term'] ?? '').toString().trim();
    if (term.isEmpty) return;
    await _run(() async {
      String result;
      var method = 'original-niron-api';
      String? fallbackReason;
      try {
        // Use the original NIRON Vercel API (/api/grok), just like Core and
        // Grammar explanations. Learning Lab must not depend on the separate
        // Worker-only /api/chat route or a second Groq credential.
        final response = await _api.analyze(
          topic: term,
          cefrLevel: (item['cefr'] ?? _cefr).toString(),
          ieltsBand: _ielts,
          type: 'vocabulary',
          motherLanguage: _motherLanguage,
        );
        if (response['output'] is! Map) {
          throw const NironApiException('NIRON returned an unexpected vocabulary analysis format.');
        }
        final output = Map<String, dynamic>.from(response['output'] as Map);
        final core = output['core_content'] is Map
            ? Map<String, dynamic>.from(output['core_content'] as Map)
            : <String, dynamic>{};
        final analysis = output['analysis'] is Map
            ? Map<String, dynamic>.from(output['analysis'] as Map)
            : <String, dynamic>{};
        final application = output['ielts_application'] is Map
            ? Map<String, dynamic>.from(output['ielts_application'] as Map)
            : <String, dynamic>{};
        final practice = output['practice'] is Map
            ? Map<String, dynamic>.from(output['practice'] as Map)
            : <String, dynamic>{};
        final collocations = (core['collocations'] as List? ?? [])
            .map((value) => value.toString())
            .where((value) => value.trim().isNotEmpty)
            .join(' · ');
        final controlled = (practice['controlled'] as List? ?? [])
            .map((value) => value.toString())
            .where((value) => value.trim().isNotEmpty)
            .take(2)
            .join('\n');
        result = [
          'Vocabulary micro-lesson · Original NIRON API',
          'Target word: $term',
          'CEFR target: ${item['cefr'] ?? _cefr}',
          if ((core['definition'] ?? '').toString().trim().isNotEmpty)
            'Meaning: ${core['definition']}',
          if ((core['translation'] ?? item['translation'] ?? '').toString().trim().isNotEmpty)
            'Translation: ${core['translation'] ?? item['translation']}',
          if (collocations.isNotEmpty) 'Collocations: $collocations',
          if ((analysis['difficulty_note'] ?? '').toString().trim().isNotEmpty)
            'Learning focus: ${analysis['difficulty_note']}',
          if ((application['writing_task2_example'] ?? '').toString().trim().isNotEmpty)
            'IELTS example: ${application['writing_task2_example']}',
          if (controlled.isNotEmpty) 'Retrieval practice:\n$controlled',
          'Your saved vocabulary and review data remain unchanged.',
        ].join('\n\n');
      } on NironApiException catch (error) {
        fallbackReason = error.message;
        final meaning = (item['meaning'] ?? '').toString().trim();
        final example = (item['example'] ?? '').toString().trim();
        final translation = (item['translation'] ?? '').toString().trim();
        result = [
          'Vocabulary micro-lesson · Local fallback',
          'Target word: $term',
          'CEFR target: ${item['cefr'] ?? _cefr}',
          if (meaning.isNotEmpty) 'Meaning: $meaning',
          if (translation.isNotEmpty) 'Translation: $translation',
          if (example.isNotEmpty) 'Example: $example',
          'Retrieval practice: Write one original sentence using "$term" accurately.',
          'Check your sentence: Does it express the intended meaning and use the word naturally?',
          'AI practice is temporarily unavailable. Your saved vocabulary and review data are unchanged.',
        ].join('\n\n');
        method = 'local-learning-lab-fallback';
      }
      await _localStore.addHistory(
        type: 'NIRON Learning Lab AI Practice',
        title: term,
        data: {
          'practice': result,
          'word': term,
          'vocabularyId': item['id']?.toString(),
          'cefrTarget': item['cefr'] ?? _cefr,
          'method': method,
        },
      );
      await _refreshLearningLabHistory();
      if (mounted) {
        setState(() {
          if (method == 'original-niron-api') {
            _successMessage = 'AI practice for "$term" was generated and saved. It is shown under this vocabulary item.';
            _error = null;
          } else {
            _successMessage = null;
            _error = 'NIRON AI is unavailable: ${fallbackReason ?? 'Unknown API error'}. A local practice activity was saved and is shown under this vocabulary item.';
          }
        });
      }
    });
  }

  Future<void> _nextGrammar() async {
    final logs = await _localStore.getPracticeLog(kind: 'grammar');
    final categories = _grammarBank.map((q) => q['category'] as String).toSet();
    final scores = <String, List<int>>{};
    for (final category in categories) {
      final rows = logs.where((e) => e['category'] == category).toList();
      scores[category] = [rows.where((e) => e['correct'] == true).length, rows.length];
    }
    final candidates = _grammarBank.where((q) =>
      _grammarLevel == 'All' || q['level'] == _grammarLevel ||
      (_grammarLevel == 'C1–C2' && (q['level'] == 'C1' || q['level'] == 'C2'))).toList();
    candidates.sort((x, y) {
      final sx = scores[x['category'] as String]!;
      final sy = scores[y['category'] as String]!;
      final ax = sx[1] == 0 ? -1.0 : sx[0] / sx[1];
      final ay = sy[1] == 0 ? -1.0 : sy[0] / sy[1];
      return ax.compareTo(ay);
    });
    final currentId = _grammarBank[_grammarIndex]['id'];
    final next = candidates.firstWhere((q) => q['id'] != currentId, orElse: () => candidates.first);
    if (!mounted) return;
    setState(() {
      _grammarIndex = _grammarBank.indexOf(next);
      _grammarAnswer.clear();
      _grammarHint = false;
      _grammarResult = null;
      _grammarExplanation = null;
    });
  }

  Future<void> _checkGrammar() async {
    final q = _grammarBank[_grammarIndex];
    final given = _normalisePractice(_grammarAnswer.text);
    if (given.isEmpty) return;
    final answers = (q['answers'] as List).cast<String>();
    var correct = answers.any((answer) => _normalisePractice(answer) == given);
    String? aiNote;
    var method = 'local-answer-key';
    if (!correct) {
      try {
        final verdict = await _api.chat(
          systemPrompt: 'You are a strict but fair English grammar answer evaluator for NIRON. Determine whether a learner answer is grammatically correct and semantically acceptable in the exact sentence context. Accept valid equivalent wording, contractions, and spelling variants where appropriate. Do not accept answers that change the intended meaning or structure. Reply in exactly two lines: VERDICT: ACCEPT or VERDICT: REJECT; FEEDBACK: a brief reason.',
          userPrompt: 'CEFR: ${q['level']}\nGrammar category: ${q['category']}\nRule: ${q['rule']}\nOriginal sentence: ${q['source']}\nCompletion frame: ${q['a']} ____ ${q['b']}\nAccepted reference answers: ${answers.join(' / ')}\nLearner answer: ${_grammarAnswer.text.trim()}\nEvaluate this answer only in this context.',
        );
        final verdictLine = verdict.split('\n').firstWhere(
          (line) => line.trim().toUpperCase().startsWith('VERDICT:'),
          orElse: () => '',
        ).toUpperCase();
        if (verdictLine.contains('ACCEPT') && !verdictLine.contains('REJECT')) {
          correct = true;
          method = 'niron-ai-equivalence-check';
        } else {
          method = 'local-answer-key-plus-ai-review';
        }
        aiNote = verdict;
      } on NironApiException {
        method = 'local-answer-key-fallback';
      }
    }
    await _localStore.recordPractice(kind: 'grammar', itemId: q['id'] as String,
      category: q['category'] as String, correct: correct, answer: _grammarAnswer.text.trim());
    if (!mounted) return;
    setState(() => _grammarResult = {'correct': correct, 'rule': q['rule'], 'aiNote': aiNote, 'method': method});
  }

  Widget _vocabularyDrillsPanel(BuildContext context) {
    return FutureBuilder<List<dynamic>>(
      future: Future.wait<dynamic>([
        _localStore.getItems(),
        _localStore.getPracticeLog(),
      ]),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final allItems = snapshot.data == null
            ? <Map<String, dynamic>>[]
            : List<Map<String, dynamic>>.from(snapshot.data![0] as List);
        final practiceLog = snapshot.data == null
            ? <Map<String, dynamic>>[]
            : List<Map<String, dynamic>>.from(snapshot.data![1] as List);
        final meaningItems = allItems.where((item) =>
          (item['term'] ?? '').toString().trim().isNotEmpty &&
          (item['meaning'] ?? '').toString().trim().isNotEmpty).toList();
        List<String> collocations(Map<String, dynamic> item) {
          final raw = item['collocations'];
          if (raw is List) {
            return raw.map((value) => value.toString().trim())
                .where((value) => value.isNotEmpty).toList();
          }
          if (raw is String) {
            return raw.split(RegExp(r'[,;|\n]'))
                .map((value) => value.trim())
                .where((value) => value.isNotEmpty).toList();
          }
          return [];
        }
        final collocationItems = meaningItems.where((item) =>
          collocations(item).isNotEmpty).toList();
        if (meaningItems.length < 4 ||
            (_drillMode == 'collocation' && collocationItems.isEmpty)) {
          return Card(child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const NironText('Adaptive Vocabulary Drills',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              const SizedBox(height: 8),
              Text(_drillMode == 'collocation'
                  ? 'Save at least one vocabulary item with collocations and four words with meanings to unlock collocation drills.'
                  : 'Save at least four vocabulary items with meanings to unlock adaptive multiple-choice drills.'),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => setState(() => _tab = _NironTab.vocabulary),
                icon: const Icon(Icons.menu_book_outlined),
                label: const NironText('Open Vocabulary Hub'),
              ),
            ]),
          ));
        }
        if (_drillAnswered >= 8) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Card(child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const NironText('Drill session complete',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                NironText('$_drillCorrect / 8 correct',
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                NironText('Accuracy: ${(_drillCorrect * 100 / 8).round()}%'),
                const SizedBox(height: 8),
                const NironText('Difficulty adapts independently for meaning and collocation practice: two consecutive correct answers raise the level; one incorrect answer lowers it. This is a practice indicator, not a CEFR or IELTS score.'),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () => setState(() {
                    _drillQuestionIndex = 0;
                    _drillCorrect = 0;
                    _drillAnswered = 0;
                    _drillSelectedId = null;
                    _drillWasCorrect = null;
                    _drillCurrentQuestion = null;
                    _drillRecentIds.clear();
                  }),
                  icon: const Icon(Icons.replay),
                  label: const NironText('Start another 8-question session'),
                ),
              ]),
            )),
          ]);
        }

        _drillCurrentQuestion ??= NironLearningEngine.nextAdaptiveQuestion(
          vocabulary: meaningItems,
          practiceLog: practiceLog,
          mode: _drillMode,
          recentItemIds: _drillRecentIds.toSet(),
          random: math.Random(7919 + _drillQuestionIndex * 31 + practiceLog.length),
        );
        final question = _drillCurrentQuestion;
        if (question == null) {
          return const Card(child: Padding(
            padding: EdgeInsets.all(18),
            child: NironText('There is not enough varied material for this drill yet. Add more words with distinct meanings and collocations.'),
          ));
        }
        final target = Map<String, dynamic>.from(question['target'] as Map);
        final targetId = question['targetId'].toString();
        final kind = question['kind'].toString();
        final isCollocation = kind == 'collocation-drill';
        final choices = (question['options'] as List)
            .map((value) => Map<String, dynamic>.from(value as Map)).toList();
        final selectedOption = choices.firstWhere(
          (choice) => choice['id'].toString() == _drillSelectedId,
          orElse: () => <String, dynamic>{'id': '', 'label': ''},
        );
        final selectedLabel = (selectedOption['label'] ?? '').toString();
        final correctLabel = (question['correctLabel'] ?? '').toString();
        final level = (question['level'] as num?)?.toInt() ?? 2;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const NironText('Adaptive Vocabulary Drills',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              const NironText('Question selection prioritises weaker, less-retrievable words, avoids recent repeats and adjusts difficulty from your own answers.'),
              const SizedBox(height: 12),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'mixed', label: NironText('Mixed')),
                  ButtonSegment(value: 'meaning', label: NironText('Meaning')),
                  ButtonSegment(value: 'collocation', label: NironText('Collocations')),
                ],
                selected: {_drillMode},
                onSelectionChanged: (value) => setState(() {
                  _drillMode = value.first;
                  _drillQuestionIndex = 0;
                  _drillCorrect = 0;
                  _drillAnswered = 0;
                  _drillSelectedId = null;
                  _drillWasCorrect = null;
                  _drillCurrentQuestion = null;
                  _drillRecentIds.clear();
                }),
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, runSpacing: 8, children: [
                Chip(label: NironText('Meaning Lv ${NironLearningEngine.adaptiveState(practiceLog, 'meaning-drill')['level']}')),
                Chip(label: NironText('Collocation Lv ${NironLearningEngine.adaptiveState(practiceLog, 'collocation-drill')['level']}')),
              ]),
              Row(children: [
                Expanded(child: NironText('Question ${_drillAnswered + 1} of 8')),
                NironText('Score $_drillCorrect'),
              ]),
              const SizedBox(height: 6),
              LinearProgressIndicator(value: _drillAnswered / 8),
            ]),
          )),
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(question['prompt'].toString(),
                  style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(target['term'].toString(),
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
              Wrap(spacing: 8, children: [
                if ((target['cefr'] ?? '').toString().isNotEmpty)
                  Chip(label: Text(target['cefr'].toString())),
                Chip(label: NironText('${isCollocation ? 'Collocation' : 'Meaning'} level $level')),
              ]),
              if ((question['hint'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 4),
                NironText('Hint: ${question['hint']}',
                    style: TextStyle(color: Theme.of(context).colorScheme.secondary)),
              ],
              const SizedBox(height: 8),
              for (final choice in choices)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: RadioListTile<String>(
                    value: choice['id'].toString(),
                    groupValue: _drillSelectedId,
                    onChanged: _drillWasCorrect == null
                        ? (value) => setState(() => _drillSelectedId = value)
                        : null,
                    title: Text(choice['label'].toString()),
                    dense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                ),
              if (_drillWasCorrect != null) ...[
                Text(
                  _drillWasCorrect!
                      ? 'Correct.'
                      : 'Not quite. Correct answer: $correctLabel',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: _drillWasCorrect!
                        ? Colors.green
                        : Theme.of(context).colorScheme.error,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              if (_drillWasCorrect == null)
                FilledButton(
                  onPressed: _drillSelectedId == null ? null : () async {
                    final correct = _drillSelectedId == targetId;
                    final nextState = NironLearningEngine.nextAdaptiveState(
                      practiceLog: practiceLog,
                      kind: kind,
                      correct: correct,
                    );
                    await _localStore.recordPractice(
                      kind: kind,
                      itemId: targetId,
                      category: isCollocation ? 'Collocation recall' : 'Meaning recall',
                      correct: correct,
                      answer: selectedLabel,
                      confusedWithId: correct ? null : _drillSelectedId,
                      adaptiveLevelAfter: nextState['level'],
                      adaptiveRunAfter: nextState['run'],
                    );
                    if (!mounted) return;
                    setState(() {
                      _drillWasCorrect = correct;
                      _drillAnswered++;
                      if (correct) _drillCorrect++;
                      if (!_drillRecentIds.contains(targetId)) {
                        _drillRecentIds.add(targetId);
                        if (_drillRecentIds.length > 3) _drillRecentIds.removeAt(0);
                      }
                    });
                  },
                  child: const NironText('Check answer'),
                )
              else
                FilledButton.icon(
                  onPressed: () => setState(() {
                    _drillQuestionIndex++;
                    _drillSelectedId = null;
                    _drillWasCorrect = null;
                    _drillCurrentQuestion = null;
                  }),
                  icon: const Icon(Icons.arrow_forward),
                  label: Text(_drillAnswered >= 8 ? 'View session result' : 'Next question'),
                ),
            ]),
          )),
        ]);
      },
    );
  }

  Widget _grammarLabPanel(BuildContext context) {
    final q = _grammarBank[_grammarIndex];
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _localStore.getGrammarNotes(),
      builder: (context, snapshot) {
        final notes = snapshot.data ?? [];
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Card(child: Padding(padding: EdgeInsets.all(16), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              NironText('Adaptive Grammar Practice', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              SizedBox(height: 6),
              NironText('Rewrite the sentence without changing its meaning. Practice covers key academic structures and prioritises categories with lower accuracy.'),
            ],
          ))),
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Wrap(spacing: 8, runSpacing: 8, children: [
                DropdownButton<String>(
                  value: _grammarLevel,
                  items: ['All', 'B1', 'B2', 'C1–C2'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
                  onChanged: (v) async { if (v == null) return; setState(() => _grammarLevel = v); await _nextGrammar(); },
                ),
                Chip(label: Text(q['category'] as String)),
                Chip(label: Text(q['level'] as String)),
              ]),
              const SizedBox(height: 8),
              Text(q['source'] as String, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 12),
              Text((q['a'] as String) + ' … ' + (q['b'] as String), style: const TextStyle(fontSize: 16)),
              if (_grammarResult == null) ...[
                TextField(controller: _grammarAnswer, decoration: InputDecoration(
                  labelText: NironL10n.translate(context, 'Complete the missing words'), border: OutlineInputBorder()),
                  onSubmitted: (_) => _checkGrammar()),
                const SizedBox(height: 10),
                Wrap(spacing: 8, children: [
                  FilledButton(onPressed: _busy ? null : _checkGrammar, child: const NironText('Check')),
                  OutlinedButton(onPressed: () => setState(() => _grammarHint = !_grammarHint), child: const NironText('Hint')),
                ]),
                if (_grammarHint) Padding(padding: const EdgeInsets.only(top: 10), child: Text(q['hint'] as String)),
              ] else ...[
                const SizedBox(height: 12),
                Text(_grammarResult!['correct'] == true ? 'Correct — well done.' : 'Not quite. Review the structure and revisit it later.',
                  style: TextStyle(fontWeight: FontWeight.w800, color: _grammarResult!['correct'] == true ? Colors.green : Theme.of(context).colorScheme.error)),
                if (_grammarResult!['correct'] != true) NironText('Accepted answer: ' + (q['answers'] as List).join(' / ')),
                Text(q['rule'] as String),
                if ((_grammarResult!['aiNote'] ?? '').toString().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_grammarResult!['aiNote'].toString()),
                  ),
                const SizedBox(height: 12),
                FilledButton.icon(onPressed: _nextGrammar, icon: const Icon(Icons.skip_next), label: const NironText('Next adaptive item')),
              ],
            ],
          ))),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _explainGrammarWithAi(q),
            icon: const Icon(Icons.translate_outlined),
            label: Text(_motherLanguage == 'fa' ? 'توضیح هوشمند گرامر به فارسی' :
              _motherLanguage == 'tr' ? 'Dilbilgisi açıklamasını Türkçe göster' : 'Explain this grammar with AI'),
          ),
          if (_grammarExplanation != null)
            _renderMap(context, _grammarExplanation!, title: 'AI Grammar Explanation'),
          const NironText('Saved grammar analyses', style: TextStyle(fontWeight: FontWeight.w800)),
          if (snapshot.connectionState == ConnectionState.waiting)
            const Center(child: CircularProgressIndicator())
          else if (notes.isEmpty)
            const Card(child: Padding(padding: EdgeInsets.all(16), child: NironText('No saved analyses yet. You can still practise above.')))
          else
            for (final note in notes)
              Card(child: ExpansionTile(
                title: Text(note['title']?.toString() ?? 'Grammar note'),
                subtitle: Text(note['createdAt']?.toString().split('T').first ?? ''),
                children: [
                  if (note['analysis'] is Map) Padding(
                    padding: const EdgeInsets.all(12),
                    child: _renderMap(context, Map<String, dynamic>.from(note['analysis'] as Map), title: 'Saved analysis')),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: IconButton(
                      tooltip: NironL10n.translate(context, 'Remove saved grammar note'),
                      onPressed: () async {
                        await _localStore.removeGrammarNote(note['id'].toString());
                        if (mounted) setState(() {});
                      },
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ),
                ],
              )),
        ]);
      },
    );
  }

  Widget _contextPracticePanel(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _localStore.getItems(),
      builder: (context, snapshot) {
        final items = snapshot.data ?? [];
        final usable = items.where((item) {
          final term = (item['term'] ?? '').toString().trim();
          final example = (item['example'] ?? '').toString();
          if (term.isEmpty || example.isEmpty) return false;
          return RegExp('\\b' + RegExp.escape(term) + '(?:s|es|ed|d|ing)?\\b', caseSensitive: false).hasMatch(example);
        }).toList();
        Map<String, dynamic>? selected;
        for (final item in usable) { if (item['id'].toString() == _clozeItemId) selected = item; }
        selected ??= usable.isNotEmpty ? usable.first : null;
        final chosenItem = selected ?? <String, dynamic>{};
        final term = chosenItem['term']?.toString() ?? '';
        final example = chosenItem['example']?.toString() ?? '';
        final match = term.isEmpty ? null : RegExp('\\b' + RegExp.escape(term) + '(?:s|es|ed|d|ing)?\\b', caseSensitive: false).firstMatch(example);
        final surface = match?.group(0) ?? term;
        final options = <String>{if (term.isNotEmpty) term, ...items.where((item) => item['id'] != chosenItem['id']).take(3).map((item) => item['term'].toString())}.toList();
        final masked = match == null ? example : example.substring(0, match.start) + '_____' + example.substring(match.end);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Card(child: Padding(padding: EdgeInsets.all(16), child: Column(
            crossAxisAlignment: CrossAxisAlignment.start, children: [
              NironText('Context Practice · Cloze', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              SizedBox(height: 6),
              NironText('Complete an example sentence using a word from your Learning Lab. Choose an answer or type the missing form.'),
            ],
          ))),
          if (usable.isEmpty)
            const Card(child: Padding(padding: EdgeInsets.all(16), child: NironText('Save vocabulary with example sentences containing the target word to unlock Cloze practice.')))
          else
            Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                DropdownButtonFormField<String>(
                  value: chosenItem['id'].toString(),
                  decoration: InputDecoration(labelText: NironL10n.translate(context, 'Vocabulary item')),
                  items: usable.map((item) => DropdownMenuItem(value: item['id'].toString(), child: Text(item['term'].toString()))).toList(),
                  onChanged: (id) => setState(() { _clozeItemId = id; _clozeAnswer.clear(); _clozeCorrect = null; _clozeGiven = null; }),
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  segments: const [ButtonSegment(value: 'choose', label: NironText('Choose')), ButtonSegment(value: 'type', label: NironText('Type'))],
                  selected: {_clozeMode},
                  onSelectionChanged: (value) => setState(() { _clozeMode = value.first; _clozeCorrect = null; _clozeGiven = null; _clozeAnswer.clear(); }),
                ),
                const SizedBox(height: 14),
                Text(_clozeCorrect == null ? masked : example, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                if (_clozeCorrect == null && _clozeMode == 'choose')
                  Wrap(spacing: 8, runSpacing: 8, children: options.map((option) => OutlinedButton(
                    onPressed: () => setState(() => _clozeGiven = option),
                    style: OutlinedButton.styleFrom(backgroundColor: _clozeGiven == option ? Theme.of(context).colorScheme.primaryContainer : null),
                    child: Text(option),
                  )).toList())
                else if (_clozeCorrect == null)
                  TextField(controller: _clozeAnswer, decoration: InputDecoration(labelText: NironL10n.translate(context, 'Missing word or form'), border: OutlineInputBorder()))
                else ...[
                  Text(_clozeCorrect! ? 'Correct.' : 'Not quite. Correct form: ' + surface,
                    style: TextStyle(fontWeight: FontWeight.w800, color: _clozeCorrect! ? Colors.green : Theme.of(context).colorScheme.error)),
                  Text(chosenItem['meaning']?.toString() ?? ''),
                  NironText('Example: ' + example),
                  if ((chosenItem['translation'] ?? '').toString().isNotEmpty) Text(chosenItem['translation'].toString()),
                ],
                const SizedBox(height: 12),
                if (_clozeCorrect == null)
                  FilledButton(onPressed: () async {
                    final given = _clozeMode == 'choose' ? (_clozeGiven ?? '') : _clozeAnswer.text.trim();
                    if (given.isEmpty) return;
                    final correct = _clozeMode == 'choose'
                        ? _normalisePractice(given) == _normalisePractice(term)
                        : _normalisePractice(given) == _normalisePractice(surface);
                    await _localStore.recordPractice(kind: 'cloze', itemId: chosenItem['id'].toString(),
                      category: chosenItem['cefr']?.toString() ?? 'Vocabulary', correct: correct, answer: given);
                    if (mounted) setState(() => _clozeCorrect = correct);
                  }, child: const NironText('Check answer'))
                else
                  FilledButton.icon(onPressed: () => setState(() {
                    _clozeItemId = null; _clozeAnswer.clear(); _clozeCorrect = null; _clozeGiven = null;
                  }), icon: const Icon(Icons.skip_next), label: const NironText('Next sentence')),
              ],
            ))),
          const SizedBox(height: 14),
          const NironText('Sentence production self-check', style: TextStyle(fontWeight: FontWeight.w800)),
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(controller: _practiceSentence, minLines: 3, maxLines: 7,
                decoration: InputDecoration(labelText: NironL10n.translate(context, 'Write a sentence or short paragraph'), border: OutlineInputBorder()),
                onChanged: (_) => setState(() { _practiceFeedback = null; _contextAiFeedback = null; _productionSelfRating = null; })),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _practiceSentence.text.trim().isEmpty ? null : () => setState(() {
                  final wordList = _practiceSentence.text.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
                  final punctuation = RegExp(r'[.!?]').hasMatch(_practiceSentence.text.trim());
                  final connector = RegExp(r'\b(because|although|however|therefore|while|whereas)\b', caseSensitive: false).hasMatch(_practiceSentence.text);
                  _practiceFeedback = 'Word count: ' + wordList.length.toString() + '. ' +
                    (punctuation ? 'Sentence punctuation detected. ' : 'Consider adding clear sentence punctuation. ') +
                    (connector ? 'A linking expression is used.' : 'Try adding a linking expression to show the relationship between ideas.');
                }),
                icon: const Icon(Icons.fact_check_outlined), label: const NironText('Check my practice')),
              if (_practiceFeedback != null) ...[
                const SizedBox(height: 12),
                Text(_practiceFeedback!),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: _busy ? null : _reviewSentenceWithAi,
                  icon: const Icon(Icons.auto_awesome),
                  label: const NironText('Get grammar & vocabulary feedback'),
                ),
                if (_contextAiFeedback != null) ...[
                  const SizedBox(height: 10),
                  Card(child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: SelectableText(_contextAiFeedback!),
                  )),
                ],
                const NironText('Self-assess your sentence', style: TextStyle(fontWeight: FontWeight.w700)),
                const NironText('This is a learner self-rating, not an AI grammar score.'),
                const SizedBox(height: 8),
                if (_productionSelfRating == null)
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    OutlinedButton.icon(
                      onPressed: () async {
                        await _localStore.recordPractice(
                          kind: 'production', itemId: 'free-production',
                          category: 'Sentence production', correct: true,
                          answer: _practiceSentence.text.trim(),
                        );
                        if (mounted) setState(() => _productionSelfRating = true);
                      },
                      icon: const Icon(Icons.thumb_up_outlined),
                      label: const NironText('Sounds natural'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await _localStore.recordPractice(
                          kind: 'production', itemId: 'free-production',
                          category: 'Sentence production', correct: false,
                          answer: _practiceSentence.text.trim(),
                        );
                        if (mounted) setState(() => _productionSelfRating = false);
                      },
                      icon: const Icon(Icons.edit_outlined),
                      label: const NironText('Needs more work'),
                    ),
                  ])
                else
                  Text(_productionSelfRating! ? 'Self-rating saved: sounds natural.' : 'Self-rating saved: needs more work.'),
              ],
            ],
          ))),
        ]);
      },
    );
  }

  Widget _vocabularyNetworkPanel(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _localStore.getItems(),
      builder: (context, snapshot) {
        final items = snapshot.data ?? [];
        final byId = <String, Map<String, dynamic>>{
          for (final item in items) item['id'].toString(): item,
        };
        final graphItems = items.take(36).toList();
        final sharedTerms = <String, Set<String>>{};
        final familyGroups = <String, Set<String>>{};
        final setGroups = <String, Set<String>>{};
        final setLabels = <String, String>{};
        const stopWords = {
          'about', 'after', 'also', 'been', 'being', 'from', 'have', 'into',
          'more', 'over', 'such', 'than', 'that', 'their', 'them', 'then',
          'there', 'these', 'they', 'this', 'through', 'with', 'would',
        };
        for (final item in graphItems) {
          final id = item['id'].toString();
          final raw = item['collocations'];
          final collocations = raw is List
              ? raw.map((value) => value.toString()).toList()
              : raw == null ? <String>[] : raw.toString().split(RegExp(r'[,;|]'));
          final seen = <String>{};
          for (final phrase in collocations) {
            for (final token in phrase.toLowerCase().replaceAll(RegExp(r'[^a-z ]'), ' ').split(RegExp(r'\s+'))) {
              final root = (item['term'] ?? '').toString().toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
              final rootPrefix = root.length >= 5 ? root.substring(0, 5) : root;
              if (token.length < 4 || stopWords.contains(token) ||
                  (rootPrefix.isNotEmpty && token.startsWith(rootPrefix)) || !seen.add(token)) continue;
              sharedTerms.putIfAbsent(token, () => <String>{}).add(id);
            }
          }
          final word = (item['term'] ?? '').toString().toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
          if (word.length >= 6) {
            familyGroups.putIfAbsent(word.substring(0, 6), () => <String>{}).add(id);
          }
          final setName = (item['set'] ?? item['setName'] ?? item['sourceSet'] ?? '').toString().trim();
          if (setName.isNotEmpty) {
            final setKey = setName.toLowerCase();
            setLabels.putIfAbsent(setKey, () => setName);
            setGroups.putIfAbsent(setKey, () => <String>{}).add(id);
          }
        }
        final activeHubs = sharedTerms.entries.where((entry) => entry.value.length >= 2).toList()
          ..sort((a, b) => b.value.length.compareTo(a.value.length));
        if (activeHubs.length > 12) activeHubs.removeRange(12, activeHubs.length);
        final activeFamilies = familyGroups.entries.where((entry) => entry.value.length >= 2).take(6).toList();
        final activeSets = setGroups.entries.where((entry) => entry.value.length >= 2).take(6).toList();
        final graphIds = graphItems.map((item) => item['id'].toString()).toSet();
        final graphEdges = <(String, String)>[];
        for (final group in [...activeHubs, ...activeFamilies, ...activeSets]) {
          final ids = group.value.where(graphIds.contains).toList();
          if (ids.length < 2) continue;
          for (var i = 1; i < ids.length; i++) {
            graphEdges.add((ids.first, ids[i]));
          }
        }
        Map<String, dynamic>? selectedItem;
        for (final item in items) {
          if (item['id'].toString() == _networkSelectedId) selectedItem = item;
        }
        final selectedId = selectedItem?['id']?.toString();
        final related = <String, String>{};
        void addRelated(String id, String reason) {
          if (id == selectedId) return;
          related[id] = related.containsKey(id) ? related[id]! + ' · ' + reason : reason;
        }
        if (selectedId != null) {
          for (final hub in activeHubs) {
            if (hub.value.contains(selectedId)) {
              for (final id in hub.value) addRelated(id, 'Shared collocation: ${hub.key}');
            }
          }
          for (final family in activeFamilies) {
            if (family.value.contains(selectedId)) {
              for (final id in family.value) addRelated(id, 'Word family');
            }
          }
          for (final set in activeSets) {
            if (set.value.contains(selectedId)) {
              for (final id in set.value) addRelated(id, 'Same set: ${setLabels[set.key] ?? set.key}');
            }
          }
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Card(child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              NironText('Intelligent Vocabulary Network', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              SizedBox(height: 6),
              NironText('Words connect through shared collocation terms and word-family patterns. Select a word to inspect its links.'),
            ]),
          )),
          if (snapshot.connectionState == ConnectionState.waiting)
            const Center(child: CircularProgressIndicator())
          else if (items.isEmpty)
            const Card(child: Padding(padding: EdgeInsets.all(16), child: NironText('Save vocabulary first to start building your personal word network.')))
          else ...[
            Card(child: Padding(
              padding: const EdgeInsets.all(14),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                Chip(label: NironText('${items.length} words')),
                Chip(label: NironText('${activeHubs.length} shared-term hubs')),
                Chip(label: NironText('${activeFamilies.length} word-family links')),
                Chip(label: NironText('${activeSets.length} same-set groups')),
              ]),
            )),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: _NironVocabularyGraph(
                  items: graphItems,
                  edges: graphEdges,
                  selectedId: _networkSelectedId,
                  onSelect: (id) => setState(() => _networkSelectedId = id),
                  colors: Theme.of(context).colorScheme,
                ),
              ),
            ),
            if (activeHubs.isNotEmpty)
              Card(child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const NironText('Shared collocation hubs', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final hub in activeHubs.take(24))
                      InputChip(
                        label: NironText('${hub.key} · ${hub.value.length}'),
                        onPressed: () => setState(() => _networkSelectedId = hub.value.first),
                      ),
                  ]),
                ]),
              )),
            if (activeSets.isNotEmpty)
              Card(child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const NironText('Vocabulary sets', style: TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final set in activeSets)
                      InputChip(
                        label: NironText('${setLabels[set.key] ?? set.key} · ${set.value.length}'),
                        onPressed: () => setState(() => _networkSelectedId = set.value.first),
                      ),
                  ]),
                ]),
              )),
            if (selectedItem != null)
              Card(child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text(selectedItem['term']?.toString() ?? '', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                    Text(selectedItem['cefr']?.toString() ?? ''),
                    IconButton(
                      tooltip: NironL10n.translate(context, 'Close selection'),
                      onPressed: () => setState(() => _networkSelectedId = null),
                      icon: const Icon(Icons.close),
                    ),
                  ]),
                  if ((selectedItem['meaning'] ?? '').toString().isNotEmpty) Text(selectedItem['meaning'].toString()),
                  const SizedBox(height: 10),
                  const NironText('Connected vocabulary', style: TextStyle(fontWeight: FontWeight.w700)),
                  if (related.isEmpty)
                    const NironText('No shared links yet. Save more words with related collocations or word-family forms.')
                  else
                    for (final entry in related.entries)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.hub_outlined),
                        title: Text(byId[entry.key]?['term']?.toString() ?? 'Vocabulary item'),
                        subtitle: Text(entry.value),
                        onTap: () => setState(() => _networkSelectedId = entry.key),
                      ),
                ]),
              )),
            const NironText('Your vocabulary nodes', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            TextField(
              controller: _networkSearch,
              decoration: InputDecoration(prefixIcon: Icon(Icons.search), labelText: NironL10n.translate(context, 'Filter vocabulary nodes'), border: OutlineInputBorder()),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            for (final item in items.where((entry) {
              final q = _networkSearch.text.trim().toLowerCase();
              return q.isEmpty || (entry['term'] ?? '').toString().toLowerCase().contains(q) || (entry['meaning'] ?? '').toString().toLowerCase().contains(q) || (entry['collocations'] ?? '').toString().toLowerCase().contains(q);
            }))
              Card(
                child: ListTile(
                  selected: item['id'].toString() == _networkSelectedId,
                  leading: CircleAvatar(child: Text(item['cefr']?.toString() ?? '·')),
                  title: Text(item['term']?.toString() ?? ''),
                  subtitle: Text((item['meaning'] ?? '').toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => setState(() => _networkSelectedId = item['id'].toString()),
                ),
              ),
          ],
        ]);
      },
    );
  }

  Widget _adaptiveCoachPanel(BuildContext context) {
    return FutureBuilder<List<dynamic>>(
      future: Future.wait<dynamic>([
        _localStore.getItems(),
        _localStore.getPracticeLog(),
      ]),
      builder: (context, snapshot) {
        final items = snapshot.data == null
            ? <Map<String, dynamic>>[]
            : List<Map<String, dynamic>>.from(snapshot.data![0] as List);
        final practiceLog = snapshot.data == null
            ? <Map<String, dynamic>>[]
            : List<Map<String, dynamic>>.from(snapshot.data![1] as List);
        final now = DateTime.now();
        final due = items.where((item) {
          final dueAt = DateTime.tryParse((item['dueAt'] ?? '').toString());
          return dueAt == null || !dueAt.isAfter(now);
        }).length;
        final total = items.length;
        final mastered = items.where((item) =>
          ((item['stage'] as num?)?.toInt() ?? 0) >= 4).length;
        final advice = total == 0
            ? 'Start by generating vocabulary and saving useful words to your Learning Lab.'
            : due > 0
                ? 'You have ' + due.toString() + ' words ready for review. Complete the highest-risk items before adding many new words.'
                : mastered < total
                    ? 'Your review queue is clear. Practise using saved words in Context Practice, then review them when due.'
                    : 'Excellent progress. Your saved vocabulary is largely mastered; keep using it in new contexts.';
        final forecast = NironLearningEngine.retentionForecast(items, at: now);
        final confusablePairs = NironLearningEngine.confusableWordPairs(
          vocabulary: items,
          practiceLog: practiceLog,
        );
        final weakPointTrends = NironLearningEngine.weakPointTrends(
          vocabulary: items,
          practiceLog: practiceLog,
          at: now,
        );
        final dueForecast = forecast.where((item) => item['due'] == true).length;
        final suggested = math.min(
          25,
          math.max(dueForecast, forecast.where((item) =>
            (item['retention'] as double) < 0.8).length),
        );
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Card(child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              NironText('Adaptive Coach', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              SizedBox(height: 6),
              NironText('An adaptive coach using your saved vocabulary, review schedule and scored practice evidence.'),
            ]),
          )),
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Wrap(spacing: 8, runSpacing: 8, children: [
                Chip(label: NironText('Saved ' + total.toString())),
                Chip(label: NironText('Due ' + due.toString())),
                Chip(label: NironText('Mastered ' + mastered.toString())),
              ]),
              const SizedBox(height: 12),
              const NironText('Your next step', style: TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(advice),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _busy ? null : _generateAiCoachAdvice,
                icon: const Icon(Icons.auto_awesome),
                label: const NironText('Generate evidence-based learning plan'),
              ),
              if (_coachAiAdvice != null) ...[
                const SizedBox(height: 10),
                Card(child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: SelectableText(_coachAiAdvice!),
                )),
              ],
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => setState(() => _tab = due > 0 || total > 0 ? _NironTab.learningLab : _NironTab.vocabulary),
                icon: const Icon(Icons.arrow_forward),
                label: Text(total == 0 ? 'Open Vocabulary Hub' : 'Open Learning Lab'),
              ),
            ]),
          )),
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const NironText('Retention forecast & review priority',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              const NironText('Estimated recall from time since review and the current interval. This is a model, not a test or official proficiency score.',
                style: TextStyle(fontSize: 12)),
              const SizedBox(height: 10),
              if (forecast.isEmpty)
                const NironText('No reviewed vocabulary yet. Complete a few spaced-repetition reviews to build your recall forecast.')
              else ...[
                Wrap(spacing: 8, runSpacing: 8, children: [
                  Chip(label: Text(dueForecast.toString() + ' due')),
                  Chip(label: NironText('Suggested session: ' + suggested.toString())),
                ]),
                const SizedBox(height: 8),
                for (final item in forecast.take(8)) ...[
                  Row(children: [
                    Expanded(child: Text(item['term'].toString(),
                      style: const TextStyle(fontWeight: FontWeight.w700))),
                    Text(((item['retention'] as double) * 100).round().toString() + '%'),
                  ]),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(value: item['retention'] as double),
                  const SizedBox(height: 3),
                  Text(item['reason'].toString(), style: const TextStyle(fontSize: 12)),
                  const SizedBox(height: 10),
                ],
              ],
            ]),
          )),
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const NironText('Weak-point trends',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              const NironText('Evidence-gated changes in accuracy, session performance, time-of-day patterns and vocabulary mastery.',
                style: TextStyle(fontSize: 12)),
              const SizedBox(height: 10),
              if (weakPointTrends.isEmpty)
                const NironText('No reliable trend detected yet. These insights appear only when the original NIRON evidence thresholds are met.')
              else
                for (final finding in weakPointTrends) ...[
                  Text(finding['title'].toString(),
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(finding['detail'].toString()),
                  if (finding['module'] != null)
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: () => setState(() {
                          _tab = _NironTab.values.firstWhere(
                            (tab) => tab.name == finding['module'],
                            orElse: () => _NironTab.adaptiveCoach,
                          );
                        }),
                        child: const NironText('Practise this area'),
                      ),
                    ),
                  const Divider(height: 16),
                ],
            ]),
          )),
          Card(child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const NironText('Confusable words',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              const NironText('Pairs are shown only after the same incorrect choice is recorded at least twice in Native vocabulary drills.',
                style: TextStyle(fontSize: 12)),
              const SizedBox(height: 10),
              if (confusablePairs.isEmpty)
                const NironText('No repeated confusion pairs detected yet. Keep completing meaning and collocation drills.')
              else
                for (final pair in confusablePairs) ...[
                  Text(pair['first'].toString() + '  ↔  ' + pair['second'].toString(),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                  const SizedBox(height: 4),
                  Text(pair['firstMeaning'].toString()),
                  Text(pair['secondMeaning'].toString()),
                  NironText('Mixed up ' + pair['count'].toString() + ' times',
                    style: TextStyle(color: Theme.of(context).colorScheme.secondary, fontSize: 12)),
                  const Divider(height: 18),
                ],
            ]),
          )),
        ]);
      },
    );
  }

  Widget _successCard(BuildContext context) => Card(
        color: Theme.of(context).colorScheme.tertiaryContainer,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.check_circle_outline, color: Theme.of(context).colorScheme.onTertiaryContainer),
              const SizedBox(width: 10),
              Expanded(child: Text(_successMessage!, style: TextStyle(color: Theme.of(context).colorScheme.onTertiaryContainer))),
              IconButton(onPressed: () => setState(() => _successMessage = null), icon: const Icon(Icons.close)),
            ],
          ),
        ),
      );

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
                  const NironText('•  '),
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

class _NironVocabularyGraph extends StatelessWidget {
  const _NironVocabularyGraph({
    required this.items,
    required this.edges,
    required this.selectedId,
    required this.onSelect,
    required this.colors,
  });

  final List<Map<String, dynamic>> items;
  final List<(String, String)> edges;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final ColorScheme colors;

  Offset _position(int index, int count, Size size) {
    if (count <= 1) return Offset(size.width / 2, size.height / 2);
    final angle = -math.pi / 2 + (2 * math.pi * index / count);
    final radius = math.min(size.width * 0.39, size.height * 0.36).toDouble();
    return Offset(size.width / 2 + math.cos(angle) * radius,
        size.height / 2 + math.sin(angle) * radius);
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(builder: (context, constraints) {
      final size = Size(constraints.maxWidth, 270);
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (details) {
          var nearest = -1;
          var distance = double.infinity;
          for (var i = 0; i < items.length; i++) {
            final d = (_position(i, items.length, size) - details.localPosition).distance;
            if (d < distance) {
              distance = d;
              nearest = i;
            }
          }
          if (nearest >= 0 && distance <= 34) {
            onSelect(items[nearest]['id'].toString());
          }
        },
        child: CustomPaint(
          size: size,
          painter: _NironVocabularyGraphPainter(
            items: items,
            edges: edges,
            selectedId: selectedId,
            colors: colors,
            positionFor: _position,
          ),
        ),
      );
    });
  }
}

class _NironVocabularyGraphPainter extends CustomPainter {
  const _NironVocabularyGraphPainter({
    required this.items,
    required this.edges,
    required this.selectedId,
    required this.colors,
    required this.positionFor,
  });

  final List<Map<String, dynamic>> items;
  final List<(String, String)> edges;
  final String? selectedId;
  final ColorScheme colors;
  final Offset Function(int, int, Size) positionFor;

  @override
  void paint(Canvas canvas, Size size) {
    final positions = <String, Offset>{
      for (var i = 0; i < items.length; i++)
        items[i]['id'].toString(): positionFor(i, items.length, size),
    };
    final linePaint = Paint()
      ..color = colors.outline.withOpacity(0.55)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    for (final edge in edges) {
      final from = positions[edge.$1];
      final to = positions[edge.$2];
      if (from != null && to != null) canvas.drawLine(from, to, linePaint);
    }

    for (final item in items) {
      final id = item['id'].toString();
      final center = positions[id]!;
      final selected = id == selectedId;
      final nodePaint = Paint()
        ..color = selected ? colors.primary : colors.primaryContainer
        ..style = PaintingStyle.fill;
      canvas.drawCircle(center, selected ? 23 : 19, nodePaint);
      canvas.drawCircle(
        center,
        selected ? 23 : 19,
        Paint()
          ..color = selected ? colors.primary : colors.outline
          ..strokeWidth = selected ? 2.5 : 1
          ..style = PaintingStyle.stroke,
      );
      final label = (item['term'] ?? '').toString();
      final shortLabel = label.length > 10 ? '${label.substring(0, 9)}…' : label;
      final text = TextPainter(
        text: TextSpan(
          text: shortLabel,
          style: TextStyle(
            color: selected ? colors.onPrimary : colors.onPrimaryContainer,
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: 62);
      text.paint(canvas, Offset(center.dx - text.width / 2, center.dy + 26));
    }
    final note = TextPainter(
      text: TextSpan(
        text: 'Tap a word node to inspect its connections',
        style: TextStyle(color: colors.onSurfaceVariant, fontSize: 10),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width - 16);
    note.paint(canvas, Offset((size.width - note.width) / 2, size.height - 14));
  }

  @override
  bool shouldRepaint(covariant _NironVocabularyGraphPainter oldDelegate) =>
      oldDelegate.items.length != items.length ||
      oldDelegate.edges.length != edges.length ||
      oldDelegate.selectedId != selectedId ||
      oldDelegate.colors != colors;
}
