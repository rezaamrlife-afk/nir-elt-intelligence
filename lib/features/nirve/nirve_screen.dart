import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pdf/pdf.dart' show PdfPageFormat;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../shell/shell_scaffold.dart';
import 'nirve_service.dart';
import 'nirve_progress.dart';

class NirveScreen extends StatefulWidget {
  const NirveScreen({super.key});
  @override
  State<NirveScreen> createState() => _NirveScreenState();
}

class _NirveScreenState extends State<NirveScreen> {
  static const _draftKey = 'nirve_native_draft_v1';
  static const _modes = <_Mode>[
    _Mode('ielts_t2','IELTS Task 2',250,'band',['TR','CC','LR','GA'],'Discuss both views and give your own opinion.'),
    _Mode('ielts_t1','IELTS Academic Task 1',150,'band',['TA','CC','LR','GA'],'Summarise the main features and make relevant comparisons.'),
    _Mode('ielts_gt1','IELTS General Task 1',150,'band',['TR','CC','LR','GA'],'Write a letter addressing all three bullet points.'),
    _Mode('toefl','TOEFL Independent',300,'toefl',['Task Response','Language Use','Development'],'State your position with specific reasons and examples.'),
    _Mode('toefl_integrated','TOEFL Integrated',150,'toefl',['Content & Accuracy','Organization','Language Use'],'Summarise the lecture and explain how it challenges the reading.'),
    _Mode('toefl_discussion','TOEFL Academic Discussion',100,'toefl',['Contribution','Language Use','Development'],'Contribute a clear opinion and engage with classmates.'),
    _Mode('cambridge','Cambridge C1/C2',220,'cambridge',['Content','Communicative Achievement','Organisation','Language'],'Write in the required genre using appropriate register.'),
    _Mode('academic','Academic Essay',500,'academic',['Argument','Structure','Evidence','Register'],'Develop an academic argument with evidence and a clear conclusion.'),
    _Mode('research','Research Abstract',150,'academic',['Clarity','Structure','Conciseness','Register'],'Write an abstract: background, objective, method, results and conclusion.'),
    _Mode('lit_review','Literature Review',500,'academic',['Synthesis','Critical Evaluation','Structure','Academic Register'],'Synthesize and critically compare research, identifying a gap.'),
    _Mode('research_proposal','Research Proposal',400,'academic',['Problem & Gap','Research Questions','Methodology','Feasibility & Structure'],'Present a research problem, questions, method and contribution.'),
    _Mode('sop','Statement of Purpose',500,'academic',['Motivation','Fit & Evidence','Structure','Voice'],'Explain your motivation, evidence, programme fit and future goals.'),
    _Mode('report','Report',300,'academic',['Clarity','Organisation','Evidence','Tone'],'Write a report with findings, analysis and recommendations.'),
    _Mode('article','Article',300,'academic',['Engagement','Structure','Clarity','Voice'],'Write an engaging article for an educated audience.'),
    _Mode('business','Business Writing',200,'academic',['Clarity','Tone & Professionalism','Structure','Persuasion'],'Communicate the key message clearly and professionally.'),
    _Mode('email_letter','Email & Letter',120,'academic',['Purpose','Tone & Register','Structure','Language'],'Write a clear message in the appropriate register.'),
    _Mode('summary','Summary & Paraphrasing',60,'academic',['Accuracy','Concision','Paraphrase Quality','Cohesion'],'Summarise the source accurately without adding opinions.'),
    _Mode('free','Free Writing',0,'cognitive',[],'Write freely on any topic.')
  ];
  final _editor = TextEditingController();
  final _task = TextEditingController();
  _Mode _mode = _modes.first;
  NirveAnalysis? _result;
  Map<String,dynamic>? _evolution, _proofread;
  List<Map<String,dynamic>> _exercises = [];
  final List<Map<String,dynamic>> _answers = [];
  int _exerciseIndex = 0;
  final _answer = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();
  bool _speechReady = false, _isDictating = false, _isReading = false;
  String _speechLocale = 'en-US';
  String _dictationBase = '', _lastCommittedSpeech = '', _voiceMessage = '';
  double _editorFontSize = 15;
  bool _hasPreviousReport = false;
  List<String> _previousWeaknesses = [];
  List<Map<String, dynamic>> _weaknessHistory = [];
  bool _busy = false, _authBusy = false, _followBusy = false;
  Timer? _examTicker;
  Duration _examRemaining = const Duration(minutes: 40);
  bool _examTimerRunning = false;
  String? _error;
  int _tab = 0;
  final Set<String> _compareIds = <String>{};
  String? _analyzedEssay, _analyzedModeLabel, _analyzedTask;
  int? _analyzedWordCount;
  NirveService get _api => NirveService.instance;
  int get _words => _editor.text.trim().isEmpty ? 0 : _editor.text.trim().split(RegExp(r'\s+')).length;

  @override
  void initState() { super.initState(); _restore(); _editor.addListener(_onEdit); unawaited(_initializeVoiceTools()); }
  Future<void> _restore() async {
    try { await _api.restore(); } catch (_) {}
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    _editor.text = p.getString(_draftKey) ?? '';
    setState(() {});
  }
  Future<void> _initializeVoiceTools() async {
    try {
      _speechReady = await _speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          setState(() {
            _isDictating = status == 'listening';
            if (!_isDictating && _voiceMessage.startsWith('Listening')) {
              _voiceMessage = 'Dictation paused. Tap Dictate to continue.';
            }
          });
        },
        onError: (_) {
          if (mounted) setState(() {
            _isDictating = false;
            _voiceMessage = 'Speech recognition stopped. Check microphone permission and try again.';
          });
        },
      );
    } catch (_) {
      _speechReady = false;
    }
    // Text-to-speech failure must not disable microphone dictation.
    try {
      await _tts.awaitSpeakCompletion(true);
      await _tts.setLanguage(_speechLocale);
      await _tts.setSpeechRate(0.48);
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _toggleDictation() async {
    if (_isDictating || _speech.isListening) {
      await _speech.stop();
      return;
    }
    if (!_speechReady) {
      await _initializeVoiceTools();
      if (!_speechReady) {
        if (mounted) setState(() => _voiceMessage = 'Dictation is not supported or microphone access is unavailable on this device/browser.');
        return;
      }
    }
    try { await _tts.stop(); } catch (_) {}
    _dictationBase = _editor.text.trimRight();
    _lastCommittedSpeech = '';
    try {
      await _speech.listen(
        onResult: (result) {
          final recognised = result.recognizedWords.trim();
          if (result.finalResult && recognised.isNotEmpty) {
            final delta = recognised.startsWith(_lastCommittedSpeech)
                ? recognised.substring(_lastCommittedSpeech.length).trim()
                : recognised;
            if (delta.isNotEmpty) {
              final combined = _dictationBase.isEmpty ? delta : '$_dictationBase $delta';
              _editor.value = TextEditingValue(
                text: combined,
                selection: TextSelection.collapsed(offset: combined.length),
              );
              _dictationBase = combined;
            }
            _lastCommittedSpeech = recognised;
            if (mounted) setState(() => _voiceMessage = 'Dictation added to your draft.');
          } else if (recognised.isNotEmpty && mounted) {
            setState(() => _voiceMessage = 'Listening: $recognised');
          }
        },
        listenOptions: stt.SpeechListenOptions(
          localeId: _speechLocale,
          listenFor: const Duration(minutes: 1),
          pauseFor: const Duration(seconds: 5),
          listenMode: stt.ListenMode.dictation,
          partialResults: true,
          autoPunctuation: true,
        ),
      );
      if (mounted) setState(() {
        _isDictating = _speech.isListening;
        _voiceMessage = _isDictating ? 'Listening…' : 'Microphone is ready.';
      });
    } catch (_) {
      if (mounted) setState(() {
        _isDictating = false;
        _voiceMessage = 'Unable to start dictation. Check microphone permission.';
      });
    }
  }

  List<String> _speechChunks(String text) {
    final chunks = <String>[];
    var current = '';
    for (final sentence in text.split(RegExp(r'(?<=[.!?])\s+'))) {
      var part = sentence.trim();
      while (part.length > 200) {
        final cut = part.lastIndexOf(' ', 200);
        final splitAt = cut > 0 ? cut : 200;
        final head = part.substring(0, splitAt).trim();
        if (head.isNotEmpty) chunks.add(head);
        part = part.substring(splitAt).trim();
      }
      if (part.isEmpty) continue;
      if (current.isNotEmpty && current.length + part.length + 1 > 200) {
        chunks.add(current);
        current = part;
      } else {
        current = current.isEmpty ? part : '$current $part';
      }
    }
    if (current.isNotEmpty) chunks.add(current);
    return chunks;
  }

  Future<void> _readAloud() async {
    final text = _editor.text.trim();
    if (text.isEmpty) {
      if (mounted) setState(() => _voiceMessage = 'Write something first.');
      return;
    }
    try { await _speech.stop(); } catch (_) {}
    try { await _tts.stop(); } catch (_) {}
    if (mounted) setState(() { _isDictating = false; _isReading = true; _voiceMessage = 'Reading your writing…'; });
    try {
      await _tts.setLanguage(_speechLocale);
      await _tts.setSpeechRate(0.48);
      for (final chunk in _speechChunks(text)) {
        if (!mounted) break;
        await _tts.speak(chunk);
      }
    } catch (_) {
      if (mounted) setState(() => _voiceMessage = 'Read aloud is not supported by this device/browser.');
    } finally {
      if (mounted) setState(() { _isReading = false; if (_voiceMessage == 'Reading your writing…') _voiceMessage = 'Reading complete.'; });
    }
  }

  Future<void> _stopVoiceTools() async {
    try { await _speech.stop(); } catch (_) {}
    try { await _tts.stop(); } catch (_) {}
    if (mounted) setState(() { _isDictating = false; _isReading = false; });
  }

  Widget _writingStat(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(value, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
      Text(label, style: Theme.of(context).textTheme.labelSmall),
    ],
  );

  Widget _voiceToolsPanel() {
    final text = _editor.text.trim();
    final sentences = text.isEmpty ? 0 : text.split(RegExp(r'[.!?]+')).where((s) => s.trim().isNotEmpty).length;
    final paragraphs = text.isEmpty ? 0 : text.split(RegExp(r'\n\s*\n')).where((s) => s.trim().isNotEmpty).length;
    final average = sentences == 0 ? 0 : (_words / sentences).round();
    final readingMinutes = _words == 0 ? 0 : (_words / 200).ceil();
    return _panel(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Smart Writing Tools', style: TextStyle(fontWeight: FontWeight.w800)),
        const SizedBox(height: 12),
        Wrap(spacing: 18, runSpacing: 12, children: [
          _writingStat('WORDS', '$_words'),
          _writingStat('SENTENCES', '$sentences'),
          _writingStat('PARAGRAPHS', '$paragraphs'),
          _writingStat('WORDS / SENTENCE', '$average'),
          _writingStat('READING TIME', '$readingMinutes min'),
        ]),
        const Divider(height: 24),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(
            onPressed: _busy || _isReading ? null : _toggleDictation,
            icon: Icon(_isDictating ? Icons.mic_off_rounded : Icons.mic_rounded),
            label: Text(_isDictating ? 'Stop Dictation' : 'Dictate'),
          ),
          OutlinedButton.icon(
            onPressed: _busy || _isDictating || _isReading ? null : _readAloud,
            icon: const Icon(Icons.volume_up_rounded),
            label: const Text('Read aloud'),
          ),
          OutlinedButton.icon(
            onPressed: _isDictating || _isReading ? _stopVoiceTools : null,
            icon: const Icon(Icons.stop_rounded),
            label: const Text('Stop'),
          ),
          PopupMenuButton<String>(
            onSelected: (value) async {
              setState(() => _speechLocale = value);
              try { await _tts.setLanguage(value); } catch (_) {}
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'en-US', child: Text('English (US)')),
              PopupMenuItem(value: 'en-GB', child: Text('English (UK)')),
            ],
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.language_rounded, size: 18),
                const SizedBox(width: 6),
                Text(_speechLocale == 'en-GB' ? 'English (UK)' : 'English (US)'),
                const Icon(Icons.arrow_drop_down),
              ]),
            ),
          ),
          IconButton(
            tooltip: 'Decrease editor font size',
            onPressed: _editorFontSize <= 12 ? null : () => setState(() => _editorFontSize -= 1),
            icon: const Icon(Icons.text_decrease_rounded),
          ),
          IconButton(
            tooltip: 'Increase editor font size',
            onPressed: _editorFontSize >= 22 ? null : () => setState(() => _editorFontSize += 1),
            icon: const Icon(Icons.text_increase_rounded),
          ),
        ]),
        if (_voiceMessage.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(_voiceMessage, style: Theme.of(context).textTheme.bodySmall),
        ],
        const SizedBox(height: 4),
        Text('Voice input uses your device/browser speech recognition. Browser support and microphone permissions may vary.',
          style: Theme.of(context).textTheme.labelSmall),
      ],
    ));
  }

  void _onEdit() {
    if (mounted) setState(() {});
    SharedPreferences.getInstance().then((p) => p.setString(_draftKey, _editor.text));
  }
  @override
  void dispose() { _examTicker?.cancel(); unawaited(_speech.stop().catchError((_) {})); unawaited(_tts.stop().catchError((_) {})); _editor.removeListener(_onEdit); _editor.dispose(); _task.dispose(); _answer.dispose(); super.dispose(); }

  Duration _examDurationForMode(_Mode mode) => switch (mode.id) {
    'ielts_t2' => const Duration(minutes: 40),
    'ielts_t1' || 'ielts_gt1' => const Duration(minutes: 20),
    'toefl' => const Duration(minutes: 30),
    'toefl_integrated' || 'toefl_discussion' => const Duration(minutes: 20),
    _ => const Duration(minutes: 30),
  };

  String get _examClock {
    final minutes = _examRemaining.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = _examRemaining.inSeconds.remainder(60).toString().padLeft(2, '0');
    final hours = _examRemaining.inHours;
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }

  void _startExamTimer() {
    if (_examTimerRunning || _examRemaining == Duration.zero) return;
    _examTicker?.cancel();
    setState(() => _examTimerRunning = true);
    _examTicker = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) { timer.cancel(); return; }
      if (_examRemaining <= const Duration(seconds: 1)) {
        timer.cancel();
        setState(() { _examRemaining = Duration.zero; _examTimerRunning = false; });
      } else {
        setState(() => _examRemaining -= const Duration(seconds: 1));
      }
    });
  }

  void _pauseExamTimer() {
    _examTicker?.cancel();
    if (mounted) setState(() => _examTimerRunning = false);
  }

  void _resetExamTimer() {
    _examTicker?.cancel();
    if (mounted) setState(() {
      _examTimerRunning = false;
      _examRemaining = _examDurationForMode(_mode);
    });
  }

  String _uuid() {
    final r = Random.secure();
    String h(int n) => List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join();
    return '${h(8)}-${h(4)}-4${h(3)}-${['8','9','a','b'][r.nextInt(4)]}${h(3)}-${h(12)}';
  }
  String _rubric(_Mode c) => switch (c.id) {
    'ielts_t2' => 'Use the four public IELTS Writing Task 2 descriptors: Task Response, Coherence and Cohesion, Lexical Resource, Grammatical Range and Accuracy. Penalise under 250 words and unanswered parts of the question.',
    'ielts_t1' => 'IELTS Academic Task 1: assess Task Achievement, overview, selection/grouping of key features, accurate data and comparisons. No opinion or speculation. Penalise under 150 words.',
    'ielts_gt1' => 'IELTS General Training Task 1: assess coverage of all bullet points, purpose, tone/register, opening and closing, and clarity. Penalise under 150 words.',
    'toefl' => 'TOEFL Independent Writing: assess development, task fulfilment, language use and specific supporting reasons/examples. Report the 0-10 scale as official 0-5 rubric multiplied by two.',
    'toefl_integrated' => 'TOEFL Integrated: accurately summarise lecture points and explain how they challenge specific reading points. Penalise personal opinion, copied reading and inaccurate/missing lecture details.',
    'toefl_discussion' => 'TOEFL Academic Discussion: assess a clear opinion, meaningful engagement with a classmate, a new supported contribution and natural discussion-board language.',
    'cambridge' => 'Cambridge C1/C2: assess Content, Communicative Achievement, Organisation and Language. Use 0-10 equal to Cambridge 0-5 band multiplied by two.',
    'academic' => 'Formal academic essay: assess thesis clarity, argument depth, counterargument and rebuttal, evidence quality, paragraph structure and formal register. Flag invented or unverifiable claims.',
    'research' => 'Research abstract: assess background, aim, method, results and conclusion; accuracy of provided data, concision and formal register. Do not invent data.',
    'report' => 'Professional report: assess headings, accurate use of supplied information, objective formal tone, analysis rather than listing, and specific justified recommendations.',
    'article' => 'Magazine/feature article: assess title and hook, consistent audience-aware voice, smooth structure, concrete examples and engaging accurate language. Do not require formal essay structure.',
    'business' => 'Professional business writing: assess clarity, concise respectful tone, logical structure, practical call to action and absence of filler.',
    'email_letter' => 'Email/letter: assess purpose, greeting and sign-off, appropriate register, polite direct requests and paragraphing.',
    'sop' => 'Statement of Purpose: assess specific motivation, concrete evidence, programme fit, future goals and authentic voice. Penalise clichés and generic claims.',
    'lit_review' => 'Literature review: assess thematic synthesis, critical comparison, research gap and academic register. Do not reward invented citations; flag claims needing sources.',
    'research_proposal' => 'Research proposal: assess clear problem/gap, focused researchable questions, justified methodology, realistic scope and expected contribution.',
    'summary' => 'Summary/paraphrase: assess accuracy, concision, meaning preservation, original wording/structure and cohesion. Penalise copied phrases and added opinions.',
    _ => 'Free writing: assess clarity, coherence, language quality and depth of thought without a fixed task rubric.'
  };

  String _prompt(String essay) {
    final c = _mode;
    final dims = c.dims.isEmpty ? '"overall": <0-10>' : c.dims.map((d) => '"$d": <score ${c.scale == 'band' ? '0-9' : '0-10'}>').join(', ');
    final max = c.scale == 'band' ? '9.0 in 0.5 steps' : '10';
    return [
      'You are NIRVE — a Writing Intelligence Platform with a unique focus on THINKING QUALITY, not just language.',
      'Detect reasoning gaps: unsupported claims, logical leaps, missing counterarguments, overgeneralisations, assumptions, weak conclusions and undeveloped ideas.',
      'WRITING SCORE = language quality. THINKING SCORE = reasoning quality. These two scores must be INDEPENDENT.',
      'Analyse from three perspectives: Examiner, Teacher and Coach.',
      'Context: ${c.label}.',
      'Task prompt: ${_task.text.trim().isEmpty ? c.prompt : _task.text.trim()}.',
      'Official task rubric: ${_rubric(c)}',
      'Student word count: $_words (${c.min > 0 ? 'task minimum ${c.min}; penalise clearly under-length responses' : 'no minimum'}).',
      'Scoring scale: ${c.scale == 'band' ? 'IELTS band 0-9 in 0.5 steps' : c.scale == 'toefl' ? '0-10 equal to official TOEFL 0-5 multiplied by two' : c.scale == 'cambridge' ? '0-10 equal to Cambridge 0-5 multiplied by two' : '0-10 overall and per criterion'}.',
      'Criteria keys: ${c.dims.join(', ')}. Score each criterion using its exact task descriptor. TA = Task Achievement, TR = Task Response, CC = Coherence and Cohesion, LR = Lexical Resource, GA = Grammatical Range and Accuracy.',
      'For thinking score, detect claims without evidence, logical leaps, missing counterarguments, overgeneralisations, unsupported assumptions, weak conclusions and undeveloped ideas. Writing and thinking scores must remain independent.',
      'For cognitive map, treat introduction as opening/purpose/overview, body as main content points/stages, conclusion as closing/call to action. Include all main body points, up to three.',
      'Student response:\n---\n$essay\n---\n\nReturn ONLY valid JSON, no markdown, no extra text.',
      'Return ONLY valid JSON, no markdown.',
      '{"band":<$max>,"descriptor":"<descriptor>","writing_score":<0-10>,"thinking_score":<0-10>,"scores":{$dims},',
      '"cognitive":{"idea_quality":<0-10>,"structure":<0-10>,"reasoning":<0-10>,"coherence":<0-10>},',
      '"examiner":{"verdict":"<assessment>","strength":"<strength>","weakness":"<weakness>","tip":"<improvement>"},',
      '"teacher":{"observation":"<observation>","pattern":"<pattern>","lesson":"<lesson>","example":"<example>"},',
      '"coach":{"motivation":"<encouragement>","focus":"<focus>","action":"<action>","prediction":"<prediction>"},',
      '"thinking_gaps":["<gap>"],"rewrite":"<improved weakest paragraph only>","insight":"<personalised insight>",',
      '"cognitive_map":{"nodes":[{"id":"intro","type":"introduction","label":"<summary>","quality":<0-3>},{"id":"b1","type":"body","label":"<claim>","quality":<0-3>,"has_evidence":<true/false>,"has_example":<true/false>},{"id":"b2","type":"body","label":"<claim>","quality":<0-3>,"has_evidence":<true/false>,"has_example":<true/false>},{"id":"b3","type":"body","label":"<claim or null>","quality":<0-3>,"has_evidence":<true/false>,"has_example":<true/false>},{"id":"conc","type":"conclusion","label":"<summary>","quality":<0-3>}],"gaps":["<gap>"]}}'
    ].join('\n');
  }

  Future<void> _analyze() async {
    await _stopVoiceTools();
    final essay = _editor.text.trim();
    final wordCount = _words;
    final analysisMode = _mode;
    final analysisTask = _task.text.trim();
    final prompt = _prompt(essay);
    if (wordCount < 30 || _busy) return;
    if (!_api.isSignedIn) { await _auth(); return; }
    setState(() { _busy = true; _error = null; _result = null; _analyzedEssay = null; _analyzedWordCount = null; _analyzedModeLabel = null; _analyzedTask = null; _tab = 1; });
    try {
      final result = await _api.analyze(prompt: prompt, idempotencyKey: _uuid());
      List<Map<String, dynamic>> previousArchive;
      try {
        previousArchive = await _api.syncEssayArchive();
      } catch (_) {
        previousArchive = await _api.loadEssayArchive();
      }
      final previousWeaknesses = previousArchive.isNotEmpty && previousArchive.first['result'] is Map
          ? _weaknessesFromResult(Map<String, dynamic>.from(previousArchive.first['result'] as Map))
          : <String>[];
      List<Map<String, dynamic>> previousWeaknessHistory = [];
      try {
        final profile = await _api.loadLearningProfile();
        final raw = profile['weaknesses'];
        if (raw is List) {
          previousWeaknessHistory = raw
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .where((item) => (item['count'] as num?)?.toInt() != 0)
              .toList();
        }
      } catch (_) {}
      // Preserve the complete essay and report locally before attempting cloud sync.
      await _api.saveEssayArchive(essay: essay, context: analysisMode.id, wordCount: wordCount, analysis: result);
      try {
        await _api.syncEssayArchive();
      } catch (_) {
        if (mounted) setState(() => _error = 'Your full report is safe on this device. Sign in to NIR Intelligence to enable cross-device archive sync.');
      }
      try {
        await _api.saveSession(result: result.result, wordCount: wordCount, context: analysisMode.id, essay: essay);
      } catch (_) {
        if (mounted) setState(() => _error = 'Analysis completed and saved on this device, but cloud history could not be synced.');
      }
      try {
        await _api.saveLearningProfile(result.result);
      } catch (_) {
        if (mounted && _error == null) setState(() => _error = 'Analysis completed, but Writing DNA could not be synced. Your local report is safe.');
      }
      if (mounted) setState(() { _result = result; _analyzedEssay = essay; _analyzedWordCount = wordCount; _analyzedModeLabel = analysisMode.label; _analyzedTask = analysisTask; _previousWeaknesses = previousWeaknesses; _weaknessHistory = previousWeaknessHistory; _hasPreviousReport = previousArchive.isNotEmpty || previousWeaknessHistory.isNotEmpty; _evolution = null; _proofread = null; _exercises = []; _answers.clear(); _exerciseIndex = 0; });
    } on NirveException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Connection error. Your draft has been saved; please try again.');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _auth() async {
    final email = TextEditingController(text: _api.email ?? '');
    final pass = TextEditingController();
    bool signup = false;
    bool reset = false;
    await showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(
      title: Text(reset ? 'Reset NIRVE password' : signup ? 'Create NIRVE account' : 'Sign in to NIRVE'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
        if (!reset) TextField(controller: pass, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
        TextButton(onPressed: () => refresh(() { reset = false; signup = !signup; }), child: Text(signup ? 'I already have an account' : 'Create an account')),
        TextButton(onPressed: () => refresh(() { reset = true; signup = false; }), child: const Text('Forgot password?')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(onPressed: _authBusy ? null : () async {
          setState(() => _authBusy = true);
          try {
            if (reset) { await _api.sendPasswordReset(email.text); if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content:Text('Password reset email sent.'))); }
            else if (signup) { await _api.signUp(email.text, pass.text); }
            else { await _api.signIn(email.text, pass.text); }
            if (ctx.mounted) Navigator.pop(ctx);
            if (mounted) setState(() {});
          } catch (e) {
            if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.toString())));
          } finally { if (mounted) setState(() => _authBusy = false); }
        }, child: Text(reset ? 'Send reset email' : signup ? 'Sign up' : 'Sign in')),
      ],
    )));
    email.dispose(); pass.dispose();
  }

  Widget _panel(Widget child) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(
        color: Theme.of(context).dividerColor.withOpacity(.8),
        width: 1,
      ),
    ),
    child: Padding(padding: const EdgeInsets.all(18), child: child),
  );
  Widget _feedback(String title, dynamic raw) {
    if (raw is! Map) return const SizedBox.shrink();
    return _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      for (final e in raw.entries) if (e.value is String && (e.value as String).isNotEmpty)
        Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('${e.key.toString().replaceAll('_',' ').toUpperCase()} · ${e.value}')),
    ]));
  }
  Future<void> _generateExercises() async {
    final result = _result;
    if (result == null || result.runId == null || _followBusy) return;
    setState(() { _followBusy = true; _error = null; });
    try {
      final gaps = (result.result['thinking_gaps'] is List ? result.result['thinking_gaps'] as List : const []).map((e)=>e.toString()).toList();
      final items = await _api.generateThinkingExercises(essay:_analyzedEssay ?? _editor.text.trim(),gaps:gaps,runId:result.runId!);
      if (mounted) setState(() { _exercises=items; _answers.clear(); _exerciseIndex=0; _answer.clear(); });
    } catch(e) { if(mounted) setState(()=>_error=e.toString()); }
    finally { if(mounted) setState(()=>_followBusy=false); }
  }

  Future<void> _evaluateAnswer() async {
    if (_result?.runId == null || _exerciseIndex >= _exercises.length || _answer.text.trim().isEmpty || _followBusy) return;
    setState(() { _followBusy=true; _error=null; });
    try {
      final feedback=await _api.evaluateThinkingAnswer(exercise:_exercises[_exerciseIndex],answer:_answer.text.trim(),runId:_result!.runId!);
      if(mounted) setState(() { _answers.add({...feedback,'answer':_answer.text.trim()}); _answer.clear(); });
    } catch(e) { if(mounted) setState(()=>_error=e.toString()); }
    finally { if(mounted) setState(()=>_followBusy=false); }
  }

  Future<void> _runProofread() async {
    if (_result?.runId == null || _followBusy) return;
    setState(() { _followBusy=true; _error=null; });
    try { final value=await _api.proofread(essay:_analyzedEssay ?? _editor.text.trim(),runId:_result!.runId!); if(mounted)setState(()=>_proofread=value); }
    catch(e) { if(mounted)setState(()=>_error=e.toString()); }
    finally { if(mounted)setState(()=>_followBusy=false); }
  }

  Future<void> _runEvolution() async {
    if (_result == null || _result!.runId == null || _followBusy) return;
    setState(() { _followBusy = true; _error = null; });
    try {
      final value = await _api.evolution(
        context: _analyzedModeLabel ?? _mode.label,
        brief: (_analyzedTask ?? '').isEmpty ? _mode.prompt : _analyzedTask!,
        essay: _analyzedEssay ?? _editor.text.trim(),
        runId: _result!.runId!,
      );
      if (mounted) setState(() => _evolution = value);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _followBusy = false);
    }
  }

  Widget _evolutionPanel() {
    final e=_evolution;
    if(e==null)return _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Evolution Simulator',style:TextStyle(fontWeight:FontWeight.w700)),
      const Text('Compare your weakest paragraph across three progressive quality levels.'),
      OutlinedButton.icon(onPressed:_followBusy?null:_runEvolution,icon:const Icon(Icons.trending_up),label:Text(_followBusy?'Generating…':'Generate evolution')),
    ]));
    return _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Evolution Simulator',style:TextStyle(fontWeight:FontWeight.w700)),
      if(e['weakness_reason']!=null) Padding(padding:const EdgeInsets.only(top:8),child:Text(e['weakness_reason'].toString())),
      if(e['weakest_paragraph']!=null) Padding(padding:const EdgeInsets.only(top:8),child:Text('Original: ${e['weakest_paragraph']}')),
      for(final level in ['band6','band7','band8']) if(e[level] is Map) ...[
        const Divider(),
        Text(level.toUpperCase(),style:const TextStyle(fontWeight:FontWeight.w700)),
        Text((e[level] as Map)['text']?.toString()??''),
        if((e[level] as Map)['change']!=null) Text((e[level] as Map)['change'].toString(),style:Theme.of(context).textTheme.bodySmall),
      ],
    ]));
  }

  Widget _thinkingPanel() {
    if(_exercises.isEmpty) return _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Critical Thinking Coach',style:TextStyle(fontWeight:FontWeight.w700)),
      const SizedBox(height:6),const Text('Generate three targeted exercises from the reasoning gaps in this analysis.'),
      FilledButton.icon(onPressed:_followBusy?null:_generateExercises,icon:const Icon(Icons.psychology_alt_outlined),label:Text(_followBusy?'Preparing…':'Start training')),
    ]));
    if(_exerciseIndex>=_exercises.length) {
      final avg=_answers.isEmpty?0:_answers.map((e)=>(e['score'] as num?)?.toDouble()??0).reduce((a,b)=>a+b)/_answers.length;
      return _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('Training complete',style:TextStyle(fontWeight:FontWeight.w700)),
        Text('${_answers.length} / ${_exercises.length} exercises · Average ${avg.toStringAsFixed(1)}/10'),
        for(var i=0;i<_answers.length;i++) ListTile(title:Text('Exercise ${i+1}'),trailing:Text('${_answers[i]['score']??'—'}/10'),subtitle:Text(_answers[i]['verdict']?.toString()??'')),
      ]));
    }
    final ex=_exercises[_exerciseIndex];
    final answered=_answers.length>_exerciseIndex;
    return _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Critical Thinking Coach',style:TextStyle(fontWeight:FontWeight.w700)),
      Text('Exercise ${_exerciseIndex+1} / ${_exercises.length} · ${ex['type']??'Challenge'}',style:Theme.of(context).textTheme.labelSmall),
      const SizedBox(height:8),Text(ex['question']?.toString()??'',style:Theme.of(context).textTheme.titleMedium),
      if(ex['context']!=null) Padding(padding:const EdgeInsets.only(top:8),child:Text('“${ex['context']}”')),
      if(ex['hint']!=null) Padding(padding:const EdgeInsets.only(top:8),child:Text('Hint: ${ex['hint']}',style:Theme.of(context).textTheme.bodySmall)),
      if(!answered) ...[
        const SizedBox(height:10),TextField(controller:_answer,minLines:3,maxLines:6,decoration:const InputDecoration(labelText:'Your answer',border:OutlineInputBorder())),
        FilledButton(onPressed:_followBusy?null:_evaluateAnswer,child:Text(_followBusy?'Evaluating…':'Evaluate my answer')),
      ] else ...[
        Text('Score: ${_answers[_exerciseIndex]['score']??'—'}/10',style:const TextStyle(fontWeight:FontWeight.w700)),
        Text(_answers[_exerciseIndex]['verdict']?.toString()??''),
        if(_answers[_exerciseIndex]['points'] is List) for(final p in _answers[_exerciseIndex]['points'] as List) Text('• ${p.toString()}'),
        if(ex['model_answer']!=null) ExpansionTile(title:const Text('Model answer'),children:[Padding(padding:const EdgeInsets.all(12),child:Text(ex['model_answer'].toString()))]),
        FilledButton(onPressed:()=>setState(()=>_exerciseIndex++),child:Text(_exerciseIndex<_exercises.length-1?'Next exercise':'View training results')),
      ],
    ]));
  }

  Widget _proofreadPanel() {
    final p=_proofread;
    if(p==null)return _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Proofreading',style:TextStyle(fontWeight:FontWeight.w700)),
      const Text('Check grammar and spelling with sentence-level explanations.'),
      OutlinedButton.icon(onPressed:_followBusy?null:_runProofread,icon:const Icon(Icons.spellcheck),label:Text(_followBusy?'Checking…':'Proofread writing')),
    ]));
    final errors=(p['errors']??p['grammar']??p['spelling']) as List? ?? const [];
    return _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Proofreading results',style:TextStyle(fontWeight:FontWeight.w700)),
      if(errors.isEmpty) const Text('No grammar or spelling errors detected.'),
      for(final e in errors) if(e is Map) ListTile(dense:true,title:Text(e['text']?.toString()??e['original']?.toString()??''),subtitle:Text('${e['correction']??e['suggestion']??''} · ${e['explanation']??e['reason']??''}')),
    ]));
  }

  List<String> _weaknessesFromResult(Map<String, dynamic>? result) {
    if (result == null) return [];
    final values = <String>[];
    final gaps = result['thinking_gaps'];
    if (gaps is List) values.addAll(gaps.map((e) => e.toString().trim()).where((e) => e.isNotEmpty));
    final examiner = result['examiner'];
    if (examiner is Map) {
      final weakness = examiner['weakness']?.toString().trim() ?? '';
      if (weakness.isNotEmpty) values.add(weakness);
    }
    final seen = <String>{};
    return values.where((value) {
      final key = value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
      return key.isNotEmpty && seen.add(key);
    }).toList();
  }

  String _normaliseWeakness(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9 ]'), '')
      .replaceAll(RegExp(r'\s+'), '_')
      .substring(0, value.length > 60 ? 60 : value.length);

  static const Set<String> _weaknessStopWords = {
    'the','and','for','are','was','were','been','being','its','this','that','these','those',
    'with','without','from','has','have','had','not','any','more','most','very','can','could',
    'should','would','may','might','will','their','there','they','them','your','his','her',
    'our','which','who','what','when','where','while','into','than','then','also','only',
    'such','here','some','much','many','each','other','another','about','because','between',
    'during','before','after','again','further','just','own','same','both','few','over','under','too',
  };

  Set<String> _weaknessWords(String value) {
    return RegExp(r'[a-z]{3,}')
        .allMatches(value.toLowerCase())
        .map((match) => match.group(0)!)
        .where((word) => !_weaknessStopWords.contains(word))
        .map((word) => word.replaceFirst(RegExp(r'(ing|ed|es|ly|s)
  Widget _results() {
    final r = _result?.result;
    if (r == null) return _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('NIRVE Writing Intelligence', style: TextStyle(fontWeight: FontWeight.w700)),
      Text(_error ?? (_api.isSignedIn ? 'Your NIRVE account is connected.' : 'Sign in to access secure writing analysis.')),
      if (!_api.isSignedIn) TextButton(onPressed: _auth, child: const Text('Sign in')),
    ]));
    final scores = r['scores'] is Map ? r['scores'] as Map : const {};
    final cog = r['cognitive'] is Map ? r['cognitive'] as Map : const {};
    final map = r['cognitive_map'] is Map ? r['cognitive_map'] as Map : const {};
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _panel(Wrap(spacing: 26, runSpacing: 14, children: [
        _metric('OVERALL',r['band']), _metric('WRITING',r['writing_score']), _metric('THINKING',r['thinking_score']),
      ])),
      _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Assessment criteria', style: TextStyle(fontWeight: FontWeight.w700)),
        for (final e in scores.entries) ListTile(dense: true, title: Text(e.key.toString()), trailing: Text(e.value.toString(), style: const TextStyle(fontWeight: FontWeight.w700))),
      ])),
      _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Cognitive analysis', style: TextStyle(fontWeight: FontWeight.w700)),
        for (final e in cog.entries) ListTile(dense: true, title: Text(e.key.toString().replaceAll('_',' ')), trailing: Text(e.value.toString())),
      ])),
      _feedback('Examiner feedback',r['examiner']),
      _feedback('Teacher feedback',r['teacher']),
      _feedback('Coach feedback',r['coach']),
      _nextPracticePanel(),
      if (r['thinking_gaps'] is List) _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Thinking gaps', style: TextStyle(fontWeight: FontWeight.w700)),
        for (final g in r['thinking_gaps'] as List) ListTile(dense: true, leading: const Icon(Icons.psychology_alt_outlined), title: Text(g.toString())),
      ])),
      _progressValidationPanel(),
      if (r['insight'] != null) _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Personal insight',style:TextStyle(fontWeight:FontWeight.w700)),const SizedBox(height:8),Text(r['insight'].toString())])),
      if (r['rewrite'] != null) _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Suggested rewrite',style:TextStyle(fontWeight:FontWeight.w700)),const SizedBox(height:8),SelectableText(r['rewrite'].toString())])),
      if (map['nodes'] is List) _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Cognitive map',style:TextStyle(fontWeight:FontWeight.w700)),for(final n in map['nodes'] as List) if(n is Map) ListTile(dense:true,leading:const Icon(Icons.account_tree_outlined),title:Text(n['label']?.toString()??''),subtitle:Text('Quality: ${n['quality']??'—'}'))])),
      Align(alignment:Alignment.centerLeft,child:Wrap(spacing:8,runSpacing:8,children:[OutlinedButton.icon(onPressed:_copyReport,icon:const Icon(Icons.copy_all_outlined),label:const Text('Copy full report')),OutlinedButton.icon(onPressed:_exportPdf,icon:const Icon(Icons.picture_as_pdf_outlined),label:const Text('Export PDF')),OutlinedButton.icon(onPressed:()=>setState(()=>_tab=0),icon:const Icon(Icons.edit_outlined),label:const Text('Back to writing'))])),
      _evolutionPanel(),
      _thinkingPanel(),
      _proofreadPanel(),
      if (_error != null) Text(_error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      if (_result?.used != null) Text('Daily usage: ${_result!.used}/${_result!.limit ?? '—'}'),
    ]);
  }

  Widget _nextPracticePanel() {
    final coach = _result?.result['coach'];
    if (coach is! Map) return const SizedBox.shrink();
    final focus = coach['focus']?.toString().trim() ?? '';
    final action = coach['action']?.toString().trim() ?? '';
    final aim = _recurringWeaknessesFor(_weaknessesFromResult(_result?.result))
        .map((item) => item['label'].toString()).take(3).toList();
    if (focus.isEmpty && action.isEmpty) return const SizedBox.shrink();
    return _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Next Practice', style: TextStyle(fontWeight: FontWeight.w800)),
      if (focus.isNotEmpty) ListTile(dense: true, leading: const Icon(Icons.track_changes_outlined), title: const Text('Focus'), subtitle: Text(focus)),
      if (action.isNotEmpty) ListTile(dense: true, leading: const Icon(Icons.fitness_center_rounded), title: const Text('Suggested exercise'), subtitle: Text(action)),
      ListTile(dense: true, leading: const Icon(Icons.assignment_outlined), title: const Text('New task'), subtitle: Text('${_mode.label}: a fresh task in the same format')),
      if (aim.isNotEmpty) ListTile(dense: true, leading: const Icon(Icons.flag_outlined), title: const Text('Aim to clear'), subtitle: Text(aim.join('; '))),
      FilledButton.icon(
        onPressed: _busy ? null : _startNextPractice,
        icon: const Icon(Icons.play_arrow_rounded),
        label: const Text('Start this exercise'),
      ),
      Text('Your completed report remains saved in Archive.',
        style: Theme.of(context).textTheme.labelSmall),
    ]));
  }

  Future<void> _startNextPractice() async {
    final coach = _result?.result['coach'];
    if (coach is! Map) return;
    final focus = coach['focus']?.toString().trim() ?? '';
    final action = coach['action']?.toString().trim() ?? '';
    final aim = _recurringWeaknessesFor(_weaknessesFromResult(_result?.result))
        .map((item) => item['label'].toString()).take(3).toList();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Start targeted practice?'),
        content: const Text('Your current report is already saved in Archive. The writing editor will be cleared for a fresh exercise.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep writing')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Start practice')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _editor.clear();
    setState(() {
      _task.text = 'NEXT PRACTICE · Focus: $focus${action.isEmpty ? '' : ' · Exercise: $action'}';
      _result = null;
      _analyzedEssay = null;
      _analyzedWordCount = null;
      _analyzedModeLabel = null;
      _analyzedTask = null;
      _evolution = null;
      _proofread = null;
      _exercises = [];
      _answers.clear();
      _exerciseIndex = 0;
      _tab = 0;
      _error = null;
    });
  }

  Future<void> _exportPdf() async {
    final result = _result?.result;
    if (result == null) return;
    String section(String title, dynamic value) {
      if (value is Map) return '$title\n${value.entries.map((e) => '${e.key}: ${e.value}').join('\n')}';
      if (value is List) return '$title\n${value.map((e) => '- $e').join('\n')}';
      return '$title\n${value ?? '—'}';
    }
    final report = [
      'NIRVE - WRITING INTELLIGENCE REPORT',
      'Mode: ${_analyzedModeLabel ?? _mode.label}',
      'Date: ${DateTime.now().toLocal()}',
      'Words: ${_analyzedWordCount ?? _words}',
      'Overall: ${result['band'] ?? '—'}',
      'Writing score: ${result['writing_score'] ?? '—'}',
      'Thinking score: ${result['thinking_score'] ?? '—'}',
      section('ASSESSMENT CRITERIA', result['scores']),
      section('COGNITIVE ANALYSIS', result['cognitive']),
      section('EXAMINER FEEDBACK', result['examiner']),
      section('TEACHER FEEDBACK', result['teacher']),
      section('COACH FEEDBACK', result['coach']),
      section('THINKING GAPS', result['thinking_gaps']),
      section('SUGGESTED REWRITE', result['rewrite']),
      section('PERSONAL INSIGHT', result['insight']),
      section('ORIGINAL WRITING', _analyzedEssay ?? _editor.text),
    ].join('\n\n');
    final document = pw.Document();
    document.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(38),
      build: (_) => [
        pw.Text('NIRVE | Writing Intelligence', style: pw.TextStyle(fontSize: 19, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 14),
        pw.Text(report, style: const pw.TextStyle(fontSize: 9, lineSpacing: 3)),
      ],
    ));
    await Printing.layoutPdf(onLayout: (_) async => document.save());
  }

  Future<void> _copyReport() async {
    final result=_result?.result;
    if(result==null)return;
    final lines=<String>[
      'NIRVE · WRITING INTELLIGENCE REPORT',
      'Mode: '+(_analyzedModeLabel ?? _mode.label),
      'Date: '+DateTime.now().toLocal().toString(),
      'Words: '+(_analyzedWordCount ?? _words).toString(),
      'Overall: '+(result['band']??'—').toString(),
      'Writing score: '+(result['writing_score']??'—').toString(),
      'Thinking score: '+(result['thinking_score']??'—').toString(),
      '',
      'ASSESSMENT CRITERIA',
      if(result['scores'] is Map) for(final e in (result['scores'] as Map).entries) e.key.toString()+': '+e.value.toString(),
      '',
      'EXAMINER',
      if(result['examiner'] is Map) for(final e in (result['examiner'] as Map).entries) e.key.toString()+': '+e.value.toString(),
      '',
      'TEACHER',
      if(result['teacher'] is Map) for(final e in (result['teacher'] as Map).entries) e.key.toString()+': '+e.value.toString(),
      '',
      'COACH',
      if(result['coach'] is Map) for(final e in (result['coach'] as Map).entries) e.key.toString()+': '+e.value.toString(),
      '',
      'THINKING GAPS',
      if(result['thinking_gaps'] is List) ...(result['thinking_gaps'] as List).map((e)=>'• '+e.toString()),
      '',
      'SUGGESTED REWRITE',
      result['rewrite']?.toString()??'—',
      '',
      'PERSONAL INSIGHT',
      result['insight']?.toString()??'—',
      '',
      'ORIGINAL WRITING',
      _analyzedEssay ?? _editor.text,
    ];
    await Clipboard.setData(ClipboardData(text:lines.join('\n')));
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Full report copied to clipboard.')));
  }

  Widget _profile() => FutureBuilder<List<Map<String,dynamic>>>(
    future:_loadCombinedHistory(),
    builder:(context,snapshot){
      final rows=snapshot.data??const <Map<String,dynamic>>[];
      final bands=rows.map((e)=>double.tryParse(e['band']?.toString() ?? '')).whereType<double>().toList();
      final best=bands.isEmpty?null:bands.reduce((a,b)=>a>b?a:b);
      final current=bands.isEmpty?null:bands.first;
      final bandProgress=NirveBandProgress.fromRows(rows);
      final week=DateTime.now().toUtc().subtract(const Duration(days:7));
      final recent=rows.where((e){
        final raw=e['created_at'];
        final date=raw is String?DateTime.tryParse(raw):null;
        return date!=null&&date.isAfter(week);
      }).length;
      return ListView(padding:const EdgeInsets.all(16),children:[
        _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('NIRVE Account',style:TextStyle(fontWeight:FontWeight.w800,fontSize:18)),
          Text(_api.email??'Not signed in'),
          const SizedBox(height:8),
          Text(_api.isSignedIn?'Secure NIRVE identity · Separate from NIR Intelligence':'Sign in to unlock analysis and cloud profile'),
          if(!_api.isSignedIn)FilledButton(onPressed:_auth,child:const Text('Sign in / Create account')),
        ])),
        _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Writing progress',style:TextStyle(fontWeight:FontWeight.w700)),
          if(snapshot.connectionState==ConnectionState.waiting)const LinearProgressIndicator(),
          Wrap(spacing:24,runSpacing:18,children:[
            _metric('SESSIONS',rows.length),
            _metric('CURRENT BAND',current),
            _metric('BEST BAND',best),
            _metric('LAST 7 DAYS',recent),
          ]),
        ])),
        if(bandProgress!=null)_bandProgressPanel(bandProgress),
        _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Daily analysis allowance',style:TextStyle(fontWeight:FontWeight.w700)),
          Text('Plan: '+(_result?.plan?.toUpperCase()??'Sign in to check')),
          if(_result?.used!=null)Text('Used today: '+_result!.used.toString()+' / '+(_result!.limit??'—').toString()),
          const Text('The server enforces the official daily quota and follow-up limits.'),
        ])),
        if(_api.isSignedIn)Align(alignment:Alignment.centerLeft,child:OutlinedButton.icon(
          onPressed:()async{await _api.signOut();if(mounted)setState((){});},
          icon:const Icon(Icons.logout),label:const Text('Sign out of NIRVE'),
        )),
      ]);
    },
  );

  Widget _bandProgressPanel(NirveBandProgress progress) {
    final delta = progress.trendDelta;
    final direction = progress.trendDirection;
    final icon = direction == 'improving'
        ? Icons.trending_up_rounded
        : direction == 'declining'
            ? Icons.trending_down_rounded
            : Icons.trending_flat_rounded;
    final deltaText = '${delta > 0 ? '+' : ''}${delta.toStringAsFixed(1)}';
    final rateText = '${progress.trendRate > 0 ? '+' : ''}${progress.trendRate.toStringAsFixed(2)} / session';
    return _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('BAND TREND', style: TextStyle(fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      Wrap(spacing: 22, runSpacing: 14, children: [
        _metric('AVERAGE · LAST 5', progress.currentAverage.toStringAsFixed(1)),
        _metric('CHANGE FROM FIRST 3', deltaText),
        _metric('SESSIONS', progress.sessionCount),
      ]),
      const Divider(height: 24),
      Row(children: [
        const Expanded(child: Text('Band Prediction', style: TextStyle(fontWeight: FontWeight.w800))),
        Text('${progress.confidence} confidence', style: Theme.of(context).textTheme.labelSmall),
      ]),
      const SizedBox(height: 10),
      Wrap(spacing: 22, runSpacing: 14, children: [
        _metric('CURRENT BAND', progress.currentBand.toStringAsFixed(1)),
        _metric('PREDICTED TREND', progress.predictionTrend),
        _metric('TREND RATE', rateText),
      ]),
      if (progress.prediction10 != null || progress.prediction20 != null) ...[
        const Divider(height: 24),
        Wrap(spacing: 22, runSpacing: 14, children: [
          if (progress.prediction10 != null) _metric('AFTER 10 ESSAYS', progress.prediction10!.toStringAsFixed(1)),
          if (progress.prediction20 != null) _metric('AFTER 20 ESSAYS', progress.prediction20!.toStringAsFixed(1)),
        ]),
      ] else
        const Padding(padding: EdgeInsets.only(top: 8), child: Text('Complete one more analysis to unlock band predictions.')),
      const SizedBox(height: 8),
      Row(children: [
        Icon(icon, size: 18),
        const SizedBox(width: 6),
        Expanded(child: Text('Trend and projections use your saved band history. Predictions are estimates, not guaranteed exam scores.',
          style: Theme.of(context).textTheme.labelSmall)),
      ]),
    ]));
  }

  Widget _metric(String title,dynamic value) => Column(crossAxisAlignment: CrossAxisAlignment.start,children:[Text(title,style:Theme.of(context).textTheme.labelSmall),Text(value?.toString()??'—',style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w800))]);

  Widget _nirveHeader(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [const Color(0xFF102B26), colors.primary.withOpacity(.20), const Color(0xFF172321)],
        ),
        border: Border.all(color: colors.primary.withOpacity(.30)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: colors.primary.withOpacity(.16),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(Icons.edit_note_rounded, color: colors.primary, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('NIRVE', style: TextStyle(color: Colors.white, fontSize: 19, height: 1.05, fontWeight: FontWeight.w800, fontFamily: 'Georgia', letterSpacing: 1)),
                const SizedBox(height: 3),
                Text('Academic Writing Intelligence', maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white.withOpacity(.82), fontSize: 12, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonalIcon(
            onPressed: _busy ? null : () => setState(() => _tab = 0),
            icon: const Icon(Icons.add_rounded, size: 17),
            label: const Text('New analysis'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _featureStrip() {
    final items = <(IconData, String)>[
      (Icons.edit_note_rounded, 'Writing Analysis'),
      (Icons.psychology_alt_rounded, 'Cognitive Insight'),
      (Icons.trending_up_rounded, 'Progress Tracking'),
      (Icons.menu_book_rounded, 'Expert Feedback'),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        for (final item in items)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(.55),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(.45)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(item.$1, size: 15, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 6),
              Text(item.$2, style: Theme.of(context).textTheme.labelSmall),
            ]),
          ),
      ],
    );
  }

  Widget _performanceOverview() {
    final result = _result?.result;
    final scores = result?['scores'] is Map ? result!['scores'] as Map : const {};
    final band = result?['band'];
    return _panel(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Icon(Icons.query_stats_rounded, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 9),
          const Expanded(child: Text('Performance Overview', style: TextStyle(fontWeight: FontWeight.w800))),
        ]),
        const SizedBox(height: 18),
        if (result == null) ...[
          Center(
            child: Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Theme.of(context).colorScheme.primary.withOpacity(.35),
                  width: 7,
                ),
              ),
              child: Icon(Icons.analytics_outlined, size: 42, color: Theme.of(context).colorScheme.primary),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Your writing profile will appear here after your first analysis.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Writing quality and thinking quality are assessed independently.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ] else ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: _metric('OVERALL', band)),
              Expanded(child: _metric('WRITING', result['writing_score'])),
              Expanded(child: _metric('THINKING', result['thinking_score'])),
            ],
          ),
          const Divider(height: 26),
          for (final entry in scores.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Expanded(child: Text(entry.key.toString(), style: const TextStyle(fontSize: 12))),
                const SizedBox(width: 8),
                Text(entry.value.toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
            ),
        ],
      ],
    ));
  }

  Widget _nirveTabs() {
    const tabs = [
      (0, 'Write', Icons.edit_note_outlined),
      (1, 'Results', Icons.analytics_outlined),
      (2, 'Archive', Icons.history_rounded),
      (3, 'Writing DNA', Icons.psychology_alt_outlined),
      (4, 'Profile', Icons.person_outline_rounded),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(children: [
        for (final item in tabs)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: ChoiceChip(
              selected: _tab == item.$1,
              avatar: Icon(item.$3, size: 17),
              label: Text(item.$2),
              onSelected: _busy ? null : (_) => setState(() => _tab = item.$1),
            ),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: 'NIR Intelligence · NIRVE Workspace',
      actions: [
        if (_api.isSignedIn)
          IconButton(
            tooltip: 'Sign out of NIRVE',
            onPressed: () async { await _api.signOut(); if (mounted) setState(() {}); },
            icon: const Icon(Icons.logout_rounded),
          )
        else
          TextButton(onPressed: _auth, child: const Text('Sign in')),
        const SizedBox(width: 8),
      ],
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1280),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: _nirveHeader(context),
            ),
            if (_tab == 0)
              const SizedBox(height: 2),
            if (_tab == 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: _featureStrip(),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
              child: Row(children: [
                Expanded(
                  child: Text(
                    _api.isSignedIn
                      ? 'NIRVE account · ${_api.email ?? 'Signed in'}'
                      : 'Sign in for secure writing analysis',
                    style: Theme.of(context).textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text('$_words words', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(width: 8),
                PopupMenuButton<_Mode>(
                  tooltip: 'Writing mode',
                  onSelected: _busy ? null : (m) => setState(() {
                    _mode = m;
                    _examTicker?.cancel();
                    _examTimerRunning = false;
                    _examRemaining = _examDurationForMode(m);
                    _result = null;
                    _analyzedEssay = null;
                    _analyzedWordCount = null;
                    _analyzedModeLabel = null;
                    _analyzedTask = null;
                    _tab = 0;
                  }),
                  itemBuilder: (_) => _modes.map((m) => PopupMenuItem(value: m, child: Text(m.label))).toList(),
                  child: Chip(
                    avatar: const Icon(Icons.tune_rounded, size: 16),
                    label: Text(_mode.label),
                  ),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: _nirveTabs(),
            ),
            Expanded(
              child: _tab == 0
                ? _writing()
                : _tab == 1
                  ? SingleChildScrollView(padding: const EdgeInsets.all(16), child: _results())
                  : _tab == 2
                    ? _history()
                    : _tab == 3
                      ? _dna()
                      : _profile(),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _dna() => FutureBuilder<Map<String,dynamic>>(
    future:_api.loadLearningProfile(),
    builder:(context,snapshot) {
      if(snapshot.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      final data=snapshot.data??const <String,dynamic>{};
      final dna=data['dna'] is Map?Map<String,dynamic>.from(data['dna'] as Map):<String,dynamic>{};
      final weaknesses=data['weaknesses'] is List?data['weaknesses'] as List:const [];
      const labels={'analytical':'Analytical','academic':'Academic','persuasive':'Persuasive','structural':'Structural','evidence':'Evidence','vocabulary':'Vocabulary'};
      final values=labels.keys.where(dna.containsKey).map((k)=>(labels[k]!,((dna[k] as num?)?.toDouble()??0).clamp(0,100))).toList();
      final sorted=[...values]..sort((a,b)=>b.$2.compareTo(a.$2));
      return ListView(padding:const EdgeInsets.all(16),children:[
        _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Writing DNA',style:TextStyle(fontWeight:FontWeight.w800,fontSize:18)),
          const Text('Your evolving writing profile · six intelligence dimensions'),
          if(values.isEmpty)const Padding(padding:EdgeInsets.only(top:12),child:Text('Complete your first analysis to build your Writing DNA.')),
          for(final item in values)...[
            const SizedBox(height:12),
            Row(children:[Expanded(child:Text(item.$1)),Text(item.$2.round().toString()+'/100',style:const TextStyle(fontWeight:FontWeight.w700))]),
            const SizedBox(height:5),LinearProgressIndicator(value:item.$2/100,minHeight:7),
          ],
          if(sorted.isNotEmpty)...[
            const SizedBox(height:14),
            Text('Current strength: '+sorted.first.$1+' · '+sorted.first.$2.round().toString()),
            Text('Growth focus: '+sorted.last.$1+' · '+sorted.last.$2.round().toString()),
          ],
        ])),
        _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Learning Memory · Recurring weaknesses',style:TextStyle(fontWeight:FontWeight.w700)),
          if(weaknesses.isEmpty)const Padding(padding:EdgeInsets.only(top:8),child:Text('No recurring weaknesses recorded yet.')),
          for(final w in weaknesses)if(w is Map)ListTile(
            dense:true,leading:const Icon(Icons.track_changes_outlined),
            title:Text(w['label']?.toString()??''),
            trailing:Text('×'+(w['count']??1).toString()),
            subtitle:w['last_seen']==null?null:Text('Last seen '+w['last_seen'].toString()),
          ),
        ])),
        if(!_api.isSignedIn)TextButton(onPressed:_auth,child:const Text('Sign in to sync Writing DNA and learning memory')),
      ]);
    },
  );

  Future<List<Map<String,dynamic>>> _loadCombinedHistory() async {
    final local = await _api.syncEssayArchive();
    final cloud = await _api.loadHistory();
    final items = <Map<String,dynamic>>[];
    for (final row in local) {
      items.add({...row, '_local_archive': true});
    }
    for (final row in cloud) {
      final preview = row['essay_preview']?.toString() ?? '';
      final duplicate = local.any((saved) =>
        saved['ctx']?.toString() == row['ctx']?.toString() &&
        saved['word_count']?.toString() == row['word_count']?.toString() &&
        preview.isNotEmpty &&
        (saved['essay']?.toString() ?? '').startsWith(preview));
      if (!duplicate) items.add({...row, '_local_archive': false});
    }
    items.sort((a,b) {
      final da = DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
      final db = DateTime.tryParse(b['created_at']?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
      return db.compareTo(da);
    });
    return items;
  }

  Future<void> _openArchivedWriting(Map<String,dynamic> row) async {
    if (row['_local_archive'] != true) return;
    final essay = row['essay']?.toString() ?? '';
    final modeId = row['ctx']?.toString() ?? 'ielts_t2';
    final mode = _modes.where((m)=>m.id==modeId).firstOrNull ?? _modes.first;
    final rawResult = row['result'];
    final archive = await _api.loadEssayArchive();
    final currentIndex = archive.indexWhere((item) => item['id']?.toString() == row['id']?.toString());
    final previous = currentIndex >= 0 && currentIndex + 1 < archive.length ? archive[currentIndex + 1] : null;
    final previousWeaknesses = previous != null && previous['result'] is Map
        ? _weaknessesFromResult(Map<String, dynamic>.from(previous['result'] as Map))
        : <String>[];
    if (rawResult is! Map) {
      setState(() {
        _editor.text = essay;
        _mode = mode;
        _hasPreviousReport = previous != null;
        _previousWeaknesses = previousWeaknesses;
        _analyzedEssay = essay;
        _analyzedWordCount = (row['word_count'] as num?)?.toInt();
        _analyzedModeLabel = mode.label;
        _analyzedTask = '';
        _tab = 0;
        _error = 'The saved essay is available, but its full report is missing.';
      });
      return;
    }
    setState(() {
      _editor.text = essay;
      _mode = mode;
      _hasPreviousReport = previous != null;
      _previousWeaknesses = previousWeaknesses;
      _analyzedEssay = essay;
      _analyzedWordCount = (row['word_count'] as num?)?.toInt();
      _analyzedModeLabel = mode.label;
      _analyzedTask = '';
      _result = NirveAnalysis(
        result: Map<String,dynamic>.from(rawResult),
        runId: row['run_id']?.toString(),
        plan: row['plan']?.toString(),
        used: (row['used'] as num?)?.toInt(),
        limit: (row['limit'] as num?)?.toInt(),
      );
      _evolution = null;
      _proofread = null;
      _exercises = [];
      _answers.clear();
      _exerciseIndex = 0;
      _tab = 1;
      _error = null;
    });
  }

  Widget _compareWriting(List<Map<String,dynamic>> rows) {
    final selected = rows.where((r) => _compareIds.contains(r['id']?.toString())).toList();
    if (selected.length != 2) return const SizedBox.shrink();
    final left = selected[0], right = selected[1];
    final a = left['result'] is Map ? Map<String,dynamic>.from(left['result'] as Map) : <String,dynamic>{};
    final b = right['result'] is Map ? Map<String,dynamic>.from(right['result'] as Map) : <String,dynamic>{};
    final sa = a['scores'] is Map ? Map<String,dynamic>.from(a['scores'] as Map) : <String,dynamic>{};
    final sb = b['scores'] is Map ? Map<String,dynamic>.from(b['scores'] as Map) : <String,dynamic>{};
    final keys = <String>{...sa.keys.map((e)=>e.toString()), ...sb.keys.map((e)=>e.toString())}.toList()..sort();
    String value(dynamic v) => v == null ? '—' : v.toString();
    Widget metric(String label, dynamic x, dynamic y) => Padding(
      padding: const EdgeInsets.symmetric(vertical:6),
      child: Row(children:[
        Expanded(flex:3,child:Text(label)),
        Expanded(child:Text(value(x),textAlign:TextAlign.center,style:const TextStyle(fontWeight:FontWeight.w700))),
        Expanded(child:Text(value(y),textAlign:TextAlign.center,style:const TextStyle(fontWeight:FontWeight.w700))),
      ]),
    );
    final ga = a['thinking_gaps'] is List ? (a['thinking_gaps'] as List).map((e)=>e.toString()).toList() : <String>[];
    final gb = b['thinking_gaps'] is List ? (b['thinking_gaps'] as List).map((e)=>e.toString()).toList() : <String>[];
    return _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[
        const Expanded(child:Text('Writing comparison',style:TextStyle(fontWeight:FontWeight.w800,fontSize:17))),
        IconButton(tooltip:'Clear comparison',onPressed:()=>setState(_compareIds.clear),icon:const Icon(Icons.close)),
      ]),
      Text('Earlier / selected A',style:Theme.of(context).textTheme.labelSmall),
      Row(children:[const Spacer(),Expanded(child:Text(left['ctx']?.toString()??'Writing',textAlign:TextAlign.center)),Expanded(child:Text(right['ctx']?.toString()??'Writing',textAlign:TextAlign.center))]),
      const Divider(),
      metric('Band',a['band'],b['band']),
      metric('Writing score',a['writing_score'],b['writing_score']),
      metric('Thinking score',a['thinking_score'],b['thinking_score']),
      for(final k in keys)metric(k,sa[k],sb[k]),
      const Divider(),
      const Text('Thinking gaps · A',style:TextStyle(fontWeight:FontWeight.w700)),
      Text(ga.isEmpty?'No recorded gaps':ga.join(' · ')),
      const SizedBox(height:8),
      const Text('Thinking gaps · B',style:TextStyle(fontWeight:FontWeight.w700)),
      Text(gb.isEmpty?'No recorded gaps':gb.join(' · ')),
    ]));
  }

  void _toggleCompare(Map<String,dynamic> row) {
    if (row['_local_archive'] != true) return;
    final id = row['id']?.toString();
    if (id == null) return;
    setState(() {
      if (_compareIds.contains(id)) {
        _compareIds.remove(id);
      } else {
        if (_compareIds.length == 2) _compareIds.remove(_compareIds.first);
        _compareIds.add(id);
      }
    });
  }

  Widget _history() => FutureBuilder<List<Map<String,dynamic>>>(
    future: _loadCombinedHistory(),
    builder: (context, snapshot) {
      if (!_api.isSignedIn && snapshot.connectionState==ConnectionState.waiting) {
        return const Center(child:CircularProgressIndicator());
      }
      if (snapshot.connectionState == ConnectionState.waiting) return const Center(child:CircularProgressIndicator());
      final rows = snapshot.data ?? [];
      if (rows.isEmpty) return Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Text('No saved writing sessions yet.'),
        if(!_api.isSignedIn)TextButton(onPressed:_auth,child:const Text('Sign in to enable cloud history')),
      ]));
      return ListView(padding:const EdgeInsets.all(16),children:[
        if (rows.any((r)=>r['_local_archive']==true)) ...[
          _panel(Row(children:[
            const Expanded(child:Text('Compare two saved writings',style:TextStyle(fontWeight:FontWeight.w700))),
            Text('${_compareIds.length}/2 selected'),
          ])),
          _compareWriting(rows),
        ],
        for(final row in rows) Card(child:ListTile(
          leading:Icon(row['_local_archive']==true?Icons.description_outlined:Icons.cloud_outlined),
          title:Text('${row['ctx'] ?? 'Writing'} · Band ${row['band'] ?? '—'}'),
          subtitle:Text('${row['word_count'] ?? 0} words · ${row['essay'] ?? row['essay_preview'] ?? ''}',maxLines:2,overflow:TextOverflow.ellipsis),
          trailing:Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[
            if(row['_local_archive']==true)IconButton(
              tooltip:_compareIds.contains(row['id']?.toString())?'Remove from comparison':'Add to comparison',
              onPressed:()=>_toggleCompare(row),
              icon:Icon(_compareIds.contains(row['id']?.toString())?Icons.check_circle:Icons.compare_arrows),
            ),
            Column(mainAxisAlignment:MainAxisAlignment.center,children:[Text('W ${row['writing_score'] ?? '—'}'),Text('T ${row['thinking_score'] ?? '—'}')]),
          ]),
          onTap:row['_local_archive']==true?()=>_openArchivedWriting(row):null,
        )),
      ]);
    },
  );

  Widget _examTimerPanel() => _panel(Row(children:[
    const Icon(Icons.timer_outlined),
    const SizedBox(width:10),
    Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Exam timer',style:TextStyle(fontWeight:FontWeight.w700)),
      Text(_examClock,style:Theme.of(context).textTheme.titleLarge?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
      Text(_examRemaining == Duration.zero ? 'Time is up' : (_examTimerRunning ? 'Countdown running' : 'Ready · ${_examDurationForMode(_mode).inMinutes} min suggested time'),style:Theme.of(context).textTheme.bodySmall),
    ])),
    IconButton(tooltip:_examTimerRunning?'Pause timer':'Start timer',onPressed:_examRemaining==Duration.zero?null:(_examTimerRunning?_pauseExamTimer:_startExamTimer),icon:Icon(_examTimerRunning?Icons.pause_rounded:Icons.play_arrow_rounded)),
    IconButton(tooltip:'Reset timer',onPressed:_resetExamTimer,icon:const Icon(Icons.restart_alt_rounded)),
  ]));

  Widget _writing() => ListView(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
    children: [
      _panel(Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _mode.label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                _mode.min > 0 ? 'Min. ${_mode.min} words' : 'Open writing',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(_mode.prompt, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          TextField(
            controller: _task,
            maxLines: 2,
            readOnly: _busy,
            decoration: const InputDecoration(
              labelText: 'Task prompt (editable)',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      )),
      const SizedBox(height: 12),
      _examTimerPanel(),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, constraints) {
        final editor = _panel(Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.edit_note_rounded, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 8),
              const Expanded(child: Text('Your Writing Workspace', style: TextStyle(fontWeight: FontWeight.w800))),
              Text('$_words words', style: Theme.of(context).textTheme.labelSmall),
            ]),
            const SizedBox(height: 14),
            TextField(
              controller: _editor,
              style: TextStyle(fontSize: _editorFontSize),
              minLines: 14,
              maxLines: null,
              readOnly: _busy,
              keyboardType: TextInputType.multiline,
              decoration: const InputDecoration(
                hintText: 'Paste your essay or start writing...',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            _voiceToolsPanel(),
            if (_mode.min > 0) ...[
              const SizedBox(height: 12),
              LinearProgressIndicator(value: (_words / _mode.min).clamp(0.0, 1.0), minHeight: 6),
              const SizedBox(height: 6),
              Text('$_words / ${_mode.min} words', style: Theme.of(context).textTheme.labelSmall),
            ],
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: _busy ? null : () {
                    _editor.clear();
                    setState(() {
                      _result = null;
                      _analyzedEssay = null;
                      _analyzedWordCount = null;
                      _analyzedModeLabel = null;
                      _analyzedTask = null;
                    });
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Clear'),
                ),
                FilledButton.icon(
                  onPressed: _busy || _words < 30 ? null : _analyze,
                  icon: _busy
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.auto_awesome),
                  label: Text(_busy ? 'Analysing…' : 'Analyse My Writing'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                  ),
                ),
              ],
            ),
          ],
        ));
        if (constraints.maxWidth >= 940) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 7, child: editor),
              const SizedBox(width: 14),
              Expanded(flex: 4, child: _performanceOverview()),
            ],
          );
        }
        return Column(
          children: [
            editor,
            const SizedBox(height: 12),
            _performanceOverview(),
          ],
        );
      }),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
    ],
  );
}

class _Mode {
  const _Mode(this.id,this.label,this.min,this.scale,this.dims,this.prompt);
  final String id,label,scale,prompt;
  final int min;
  final List<String> dims;
}
), ''))
        .where((word) => word.isNotEmpty)
        .toSet();
  }

  bool _similarWeakness(String left, String right) {
    if (_normaliseWeakness(left) == _normaliseWeakness(right)) return true;
    final a = _weaknessWords(left);
    final b = _weaknessWords(right);
    if (a.isEmpty || b.isEmpty) return false;
    final common = a.intersection(b).length;
    final minSize = a.length < b.length ? a.length : b.length;
    final union = a.length + b.length - common;
    return (common >= 2 && common / minSize >= 0.5) || common / union >= 0.4;
  }

  List<Map<String, dynamic>> _recurringWeaknessesFor(List<String> current) {
    final recurring = <Map<String, dynamic>>[];
    for (final label in current) {
      final matches = _weaknessHistory.where((item) =>
          _similarWeakness(label, item['label']?.toString() ?? '')).toList();
      if (matches.isEmpty) continue;
      var best = matches.first;
      for (final candidate in matches.skip(1)) {
        if (((candidate['count'] as num?)?.toInt() ?? 0) >
            ((best['count'] as num?)?.toInt() ?? 0)) {
          best = candidate;
        }
      }
      recurring.add({
        'label': label,
        'times': ((best['count'] as num?)?.toInt() ?? 0) + 1,
      });
    }
    return recurring;
  }

  Widget _progressValidationPanel() {
    final current = _weaknessesFromResult(_result?.result);
    final recurring = _recurringWeaknessesFor(current);
    final recurringLabels = recurring.map((item) => item['label'].toString()).toSet();
    final newItems = current.where((label) => !recurringLabels.contains(label)).toList();
    final resolved = _previousWeaknesses
        .where((previous) => !current.any((now) => _similarWeakness(now, previous)))
        .toList();

    Widget group(String title, List<String> items, IconData icon) => items.isEmpty
        ? const SizedBox.shrink()
        : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SizedBox(height: 8),
            Text('$title (${items.length})', style: const TextStyle(fontWeight: FontWeight.w700)),
            for (final item in items) ListTile(dense: true, leading: Icon(icon), title: Text(item)),
          ]);
    return _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Progress Validation', style: TextStyle(fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      if (!_hasPreviousReport)
        const Text('First analysis: this is your baseline. Write again to see which weaknesses are resolved, recurring or new.')
      else
        Text('Compared with your previous writing: ${resolved.length} resolved · ${recurring.length} recurring · ${newItems.length} new'),
      if (!_hasPreviousReport)
        group('Baseline weaknesses', current, Icons.fiber_new_rounded),
      if (_hasPreviousReport) ...[
        group('Resolved — not flagged this time', resolved, Icons.check_circle_outline),
        if (recurring.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text('Recurring (${recurring.length})', style: const TextStyle(fontWeight: FontWeight.w700)),
          for (final item in recurring)
            ListTile(
              dense: true,
              leading: const Icon(Icons.repeat_rounded),
              title: Text(item['label'].toString()),
              trailing: Text('seen ${item['times']}×'),
            ),
        ],
        group('New', newItems, Icons.fiber_new_rounded),
      ],
      if (current.isEmpty && _previousWeaknesses.isEmpty)
        const Text('No recorded weaknesses were found in this report.'),
      const SizedBox(height: 4),
      Text('Uses the original NIRVE keyword-overlap matching against your saved weakness history.',
        style: Theme.of(context).textTheme.labelSmall),
    ]));
  }

  Widget _results() {
    final r = _result?.result;
    if (r == null) return _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('NIRVE Writing Intelligence', style: TextStyle(fontWeight: FontWeight.w700)),
      Text(_error ?? (_api.isSignedIn ? 'Your NIRVE account is connected.' : 'Sign in to access secure writing analysis.')),
      if (!_api.isSignedIn) TextButton(onPressed: _auth, child: const Text('Sign in')),
    ]));
    final scores = r['scores'] is Map ? r['scores'] as Map : const {};
    final cog = r['cognitive'] is Map ? r['cognitive'] as Map : const {};
    final map = r['cognitive_map'] is Map ? r['cognitive_map'] as Map : const {};
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _panel(Wrap(spacing: 26, runSpacing: 14, children: [
        _metric('OVERALL',r['band']), _metric('WRITING',r['writing_score']), _metric('THINKING',r['thinking_score']),
      ])),
      _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Assessment criteria', style: TextStyle(fontWeight: FontWeight.w700)),
        for (final e in scores.entries) ListTile(dense: true, title: Text(e.key.toString()), trailing: Text(e.value.toString(), style: const TextStyle(fontWeight: FontWeight.w700))),
      ])),
      _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Cognitive analysis', style: TextStyle(fontWeight: FontWeight.w700)),
        for (final e in cog.entries) ListTile(dense: true, title: Text(e.key.toString().replaceAll('_',' ')), trailing: Text(e.value.toString())),
      ])),
      _feedback('Examiner feedback',r['examiner']),
      _feedback('Teacher feedback',r['teacher']),
      _feedback('Coach feedback',r['coach']),
      _nextPracticePanel(),
      if (r['thinking_gaps'] is List) _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Thinking gaps', style: TextStyle(fontWeight: FontWeight.w700)),
        for (final g in r['thinking_gaps'] as List) ListTile(dense: true, leading: const Icon(Icons.psychology_alt_outlined), title: Text(g.toString())),
      ])),
      _progressValidationPanel(),
      if (r['insight'] != null) _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Personal insight',style:TextStyle(fontWeight:FontWeight.w700)),const SizedBox(height:8),Text(r['insight'].toString())])),
      if (r['rewrite'] != null) _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Suggested rewrite',style:TextStyle(fontWeight:FontWeight.w700)),const SizedBox(height:8),SelectableText(r['rewrite'].toString())])),
      if (map['nodes'] is List) _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Cognitive map',style:TextStyle(fontWeight:FontWeight.w700)),for(final n in map['nodes'] as List) if(n is Map) ListTile(dense:true,leading:const Icon(Icons.account_tree_outlined),title:Text(n['label']?.toString()??''),subtitle:Text('Quality: ${n['quality']??'—'}'))])),
      Align(alignment:Alignment.centerLeft,child:Wrap(spacing:8,runSpacing:8,children:[OutlinedButton.icon(onPressed:_copyReport,icon:const Icon(Icons.copy_all_outlined),label:const Text('Copy full report')),OutlinedButton.icon(onPressed:_exportPdf,icon:const Icon(Icons.picture_as_pdf_outlined),label:const Text('Export PDF')),OutlinedButton.icon(onPressed:()=>setState(()=>_tab=0),icon:const Icon(Icons.edit_outlined),label:const Text('Back to writing'))])),
      _evolutionPanel(),
      _thinkingPanel(),
      _proofreadPanel(),
      if (_error != null) Text(_error!,style:TextStyle(color:Theme.of(context).colorScheme.error)),
      if (_result?.used != null) Text('Daily usage: ${_result!.used}/${_result!.limit ?? '—'}'),
    ]);
  }

  Widget _nextPracticePanel() {
    final coach = _result?.result['coach'];
    if (coach is! Map) return const SizedBox.shrink();
    final focus = coach['focus']?.toString().trim() ?? '';
    final action = coach['action']?.toString().trim() ?? '';
    if (focus.isEmpty && action.isEmpty) return const SizedBox.shrink();
    return _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Next Practice', style: TextStyle(fontWeight: FontWeight.w800)),
      if (focus.isNotEmpty) ListTile(dense: true, leading: const Icon(Icons.track_changes_outlined), title: const Text('Focus'), subtitle: Text(focus)),
      if (action.isNotEmpty) ListTile(dense: true, leading: const Icon(Icons.fitness_center_rounded), title: const Text('Suggested exercise'), subtitle: Text(action)),
      FilledButton.icon(
        onPressed: _busy ? null : _startNextPractice,
        icon: const Icon(Icons.play_arrow_rounded),
        label: const Text('Start this exercise'),
      ),
      Text('Your completed report remains saved in Archive.',
        style: Theme.of(context).textTheme.labelSmall),
    ]));
  }

  Future<void> _startNextPractice() async {
    final coach = _result?.result['coach'];
    if (coach is! Map) return;
    final focus = coach['focus']?.toString().trim() ?? '';
    final action = coach['action']?.toString().trim() ?? '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Start targeted practice?'),
        content: const Text('Your current report is already saved in Archive. The writing editor will be cleared for a fresh exercise.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Keep writing')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Start practice')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _editor.clear();
    setState(() {
      _task.text = 'NEXT PRACTICE · Focus: $focus${action.isEmpty ? '' : ' · Exercise: $action'}';
      _result = null;
      _analyzedEssay = null;
      _analyzedWordCount = null;
      _analyzedModeLabel = null;
      _analyzedTask = null;
      _evolution = null;
      _proofread = null;
      _exercises = [];
      _answers.clear();
      _exerciseIndex = 0;
      _tab = 0;
      _error = null;
    });
  }

  Future<void> _exportPdf() async {
    final result = _result?.result;
    if (result == null) return;
    String section(String title, dynamic value) {
      if (value is Map) return '$title\n${value.entries.map((e) => '${e.key}: ${e.value}').join('\n')}';
      if (value is List) return '$title\n${value.map((e) => '- $e').join('\n')}';
      return '$title\n${value ?? '—'}';
    }
    final report = [
      'NIRVE - WRITING INTELLIGENCE REPORT',
      'Mode: ${_analyzedModeLabel ?? _mode.label}',
      'Date: ${DateTime.now().toLocal()}',
      'Words: ${_analyzedWordCount ?? _words}',
      'Overall: ${result['band'] ?? '—'}',
      'Writing score: ${result['writing_score'] ?? '—'}',
      'Thinking score: ${result['thinking_score'] ?? '—'}',
      section('ASSESSMENT CRITERIA', result['scores']),
      section('COGNITIVE ANALYSIS', result['cognitive']),
      section('EXAMINER FEEDBACK', result['examiner']),
      section('TEACHER FEEDBACK', result['teacher']),
      section('COACH FEEDBACK', result['coach']),
      section('THINKING GAPS', result['thinking_gaps']),
      section('SUGGESTED REWRITE', result['rewrite']),
      section('PERSONAL INSIGHT', result['insight']),
      section('ORIGINAL WRITING', _analyzedEssay ?? _editor.text),
    ].join('\n\n');
    final document = pw.Document();
    document.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(38),
      build: (_) => [
        pw.Text('NIRVE | Writing Intelligence', style: pw.TextStyle(fontSize: 19, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 14),
        pw.Text(report, style: const pw.TextStyle(fontSize: 9, lineSpacing: 3)),
      ],
    ));
    await Printing.layoutPdf(onLayout: (_) async => document.save());
  }

  Future<void> _copyReport() async {
    final result=_result?.result;
    if(result==null)return;
    final lines=<String>[
      'NIRVE · WRITING INTELLIGENCE REPORT',
      'Mode: '+(_analyzedModeLabel ?? _mode.label),
      'Date: '+DateTime.now().toLocal().toString(),
      'Words: '+(_analyzedWordCount ?? _words).toString(),
      'Overall: '+(result['band']??'—').toString(),
      'Writing score: '+(result['writing_score']??'—').toString(),
      'Thinking score: '+(result['thinking_score']??'—').toString(),
      '',
      'ASSESSMENT CRITERIA',
      if(result['scores'] is Map) for(final e in (result['scores'] as Map).entries) e.key.toString()+': '+e.value.toString(),
      '',
      'EXAMINER',
      if(result['examiner'] is Map) for(final e in (result['examiner'] as Map).entries) e.key.toString()+': '+e.value.toString(),
      '',
      'TEACHER',
      if(result['teacher'] is Map) for(final e in (result['teacher'] as Map).entries) e.key.toString()+': '+e.value.toString(),
      '',
      'COACH',
      if(result['coach'] is Map) for(final e in (result['coach'] as Map).entries) e.key.toString()+': '+e.value.toString(),
      '',
      'THINKING GAPS',
      if(result['thinking_gaps'] is List) ...(result['thinking_gaps'] as List).map((e)=>'• '+e.toString()),
      '',
      'SUGGESTED REWRITE',
      result['rewrite']?.toString()??'—',
      '',
      'PERSONAL INSIGHT',
      result['insight']?.toString()??'—',
      '',
      'ORIGINAL WRITING',
      _analyzedEssay ?? _editor.text,
    ];
    await Clipboard.setData(ClipboardData(text:lines.join('\n')));
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Full report copied to clipboard.')));
  }

  Widget _profile() => FutureBuilder<List<Map<String,dynamic>>>(
    future:_loadCombinedHistory(),
    builder:(context,snapshot){
      final rows=snapshot.data??const <Map<String,dynamic>>[];
      final bands=rows.map((e)=>double.tryParse(e['band']?.toString() ?? '')).whereType<double>().toList();
      final best=bands.isEmpty?null:bands.reduce((a,b)=>a>b?a:b);
      final current=bands.isEmpty?null:bands.first;
      final bandProgress=NirveBandProgress.fromRows(rows);
      final week=DateTime.now().toUtc().subtract(const Duration(days:7));
      final recent=rows.where((e){
        final raw=e['created_at'];
        final date=raw is String?DateTime.tryParse(raw):null;
        return date!=null&&date.isAfter(week);
      }).length;
      return ListView(padding:const EdgeInsets.all(16),children:[
        _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('NIRVE Account',style:TextStyle(fontWeight:FontWeight.w800,fontSize:18)),
          Text(_api.email??'Not signed in'),
          const SizedBox(height:8),
          Text(_api.isSignedIn?'Secure NIRVE identity · Separate from NIR Intelligence':'Sign in to unlock analysis and cloud profile'),
          if(!_api.isSignedIn)FilledButton(onPressed:_auth,child:const Text('Sign in / Create account')),
        ])),
        _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Writing progress',style:TextStyle(fontWeight:FontWeight.w700)),
          if(snapshot.connectionState==ConnectionState.waiting)const LinearProgressIndicator(),
          Wrap(spacing:24,runSpacing:18,children:[
            _metric('SESSIONS',rows.length),
            _metric('CURRENT BAND',current),
            _metric('BEST BAND',best),
            _metric('LAST 7 DAYS',recent),
          ]),
        ])),
        if(bandProgress!=null)_bandProgressPanel(bandProgress),
        _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Daily analysis allowance',style:TextStyle(fontWeight:FontWeight.w700)),
          Text('Plan: '+(_result?.plan?.toUpperCase()??'Sign in to check')),
          if(_result?.used!=null)Text('Used today: '+_result!.used.toString()+' / '+(_result!.limit??'—').toString()),
          const Text('The server enforces the official daily quota and follow-up limits.'),
        ])),
        if(_api.isSignedIn)Align(alignment:Alignment.centerLeft,child:OutlinedButton.icon(
          onPressed:()async{await _api.signOut();if(mounted)setState((){});},
          icon:const Icon(Icons.logout),label:const Text('Sign out of NIRVE'),
        )),
      ]);
    },
  );

  Widget _bandProgressPanel(NirveBandProgress progress) {
    final delta = progress.trendDelta;
    final direction = progress.trendDirection;
    final icon = direction == 'improving'
        ? Icons.trending_up_rounded
        : direction == 'declining'
            ? Icons.trending_down_rounded
            : Icons.trending_flat_rounded;
    final deltaText = '${delta > 0 ? '+' : ''}${delta.toStringAsFixed(1)}';
    final rateText = '${progress.trendRate > 0 ? '+' : ''}${progress.trendRate.toStringAsFixed(2)} / session';
    return _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('BAND TREND', style: TextStyle(fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      Wrap(spacing: 22, runSpacing: 14, children: [
        _metric('AVERAGE · LAST 5', progress.currentAverage.toStringAsFixed(1)),
        _metric('CHANGE FROM FIRST 3', deltaText),
        _metric('SESSIONS', progress.sessionCount),
      ]),
      const Divider(height: 24),
      Row(children: [
        const Expanded(child: Text('Band Prediction', style: TextStyle(fontWeight: FontWeight.w800))),
        Text('${progress.confidence} confidence', style: Theme.of(context).textTheme.labelSmall),
      ]),
      const SizedBox(height: 10),
      Wrap(spacing: 22, runSpacing: 14, children: [
        _metric('CURRENT BAND', progress.currentBand.toStringAsFixed(1)),
        _metric('PREDICTED TREND', progress.predictionTrend),
        _metric('TREND RATE', rateText),
      ]),
      if (progress.prediction10 != null || progress.prediction20 != null) ...[
        const Divider(height: 24),
        Wrap(spacing: 22, runSpacing: 14, children: [
          if (progress.prediction10 != null) _metric('AFTER 10 ESSAYS', progress.prediction10!.toStringAsFixed(1)),
          if (progress.prediction20 != null) _metric('AFTER 20 ESSAYS', progress.prediction20!.toStringAsFixed(1)),
        ]),
      ] else
        const Padding(padding: EdgeInsets.only(top: 8), child: Text('Complete one more analysis to unlock band predictions.')),
      const SizedBox(height: 8),
      Row(children: [
        Icon(icon, size: 18),
        const SizedBox(width: 6),
        Expanded(child: Text('Trend and projections use your saved band history. Predictions are estimates, not guaranteed exam scores.',
          style: Theme.of(context).textTheme.labelSmall)),
      ]),
    ]));
  }

  Widget _metric(String title,dynamic value) => Column(crossAxisAlignment: CrossAxisAlignment.start,children:[Text(title,style:Theme.of(context).textTheme.labelSmall),Text(value?.toString()??'—',style:Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w800))]);

  Widget _nirveHeader(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [const Color(0xFF102B26), colors.primary.withOpacity(.20), const Color(0xFF172321)],
        ),
        border: Border.all(color: colors.primary.withOpacity(.30)),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: colors.primary.withOpacity(.16),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(Icons.edit_note_rounded, color: colors.primary, size: 23),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('NIRVE', style: TextStyle(color: Colors.white, fontSize: 19, height: 1.05, fontWeight: FontWeight.w800, fontFamily: 'Georgia', letterSpacing: 1)),
                const SizedBox(height: 3),
                Text('Academic Writing Intelligence', maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white.withOpacity(.82), fontSize: 12, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.tonalIcon(
            onPressed: _busy ? null : () => setState(() => _tab = 0),
            icon: const Icon(Icons.add_rounded, size: 17),
            label: const Text('New analysis'),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _featureStrip() {
    final items = <(IconData, String)>[
      (Icons.edit_note_rounded, 'Writing Analysis'),
      (Icons.psychology_alt_rounded, 'Cognitive Insight'),
      (Icons.trending_up_rounded, 'Progress Tracking'),
      (Icons.menu_book_rounded, 'Expert Feedback'),
    ];
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        for (final item in items)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(.55),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(.45)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(item.$1, size: 15, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 6),
              Text(item.$2, style: Theme.of(context).textTheme.labelSmall),
            ]),
          ),
      ],
    );
  }

  Widget _performanceOverview() {
    final result = _result?.result;
    final scores = result?['scores'] is Map ? result!['scores'] as Map : const {};
    final band = result?['band'];
    return _panel(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Icon(Icons.query_stats_rounded, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 9),
          const Expanded(child: Text('Performance Overview', style: TextStyle(fontWeight: FontWeight.w800))),
        ]),
        const SizedBox(height: 18),
        if (result == null) ...[
          Center(
            child: Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Theme.of(context).colorScheme.primary.withOpacity(.35),
                  width: 7,
                ),
              ),
              child: Icon(Icons.analytics_outlined, size: 42, color: Theme.of(context).colorScheme.primary),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Your writing profile will appear here after your first analysis.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Writing quality and thinking quality are assessed independently.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ] else ...[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: _metric('OVERALL', band)),
              Expanded(child: _metric('WRITING', result['writing_score'])),
              Expanded(child: _metric('THINKING', result['thinking_score'])),
            ],
          ),
          const Divider(height: 26),
          for (final entry in scores.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Expanded(child: Text(entry.key.toString(), style: const TextStyle(fontSize: 12))),
                const SizedBox(width: 8),
                Text(entry.value.toString(), style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
            ),
        ],
      ],
    ));
  }

  Widget _nirveTabs() {
    const tabs = [
      (0, 'Write', Icons.edit_note_outlined),
      (1, 'Results', Icons.analytics_outlined),
      (2, 'Archive', Icons.history_rounded),
      (3, 'Writing DNA', Icons.psychology_alt_outlined),
      (4, 'Profile', Icons.person_outline_rounded),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(children: [
        for (final item in tabs)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: ChoiceChip(
              selected: _tab == item.$1,
              avatar: Icon(item.$3, size: 17),
              label: Text(item.$2),
              onSelected: _busy ? null : (_) => setState(() => _tab = item.$1),
            ),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: 'NIR Intelligence · NIRVE Workspace',
      actions: [
        if (_api.isSignedIn)
          IconButton(
            tooltip: 'Sign out of NIRVE',
            onPressed: () async { await _api.signOut(); if (mounted) setState(() {}); },
            icon: const Icon(Icons.logout_rounded),
          )
        else
          TextButton(onPressed: _auth, child: const Text('Sign in')),
        const SizedBox(width: 8),
      ],
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1280),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: _nirveHeader(context),
            ),
            if (_tab == 0)
              const SizedBox(height: 2),
            if (_tab == 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: _featureStrip(),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 2),
              child: Row(children: [
                Expanded(
                  child: Text(
                    _api.isSignedIn
                      ? 'NIRVE account · ${_api.email ?? 'Signed in'}'
                      : 'Sign in for secure writing analysis',
                    style: Theme.of(context).textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text('$_words words', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(width: 8),
                PopupMenuButton<_Mode>(
                  tooltip: 'Writing mode',
                  onSelected: _busy ? null : (m) => setState(() {
                    _mode = m;
                    _examTicker?.cancel();
                    _examTimerRunning = false;
                    _examRemaining = _examDurationForMode(m);
                    _result = null;
                    _analyzedEssay = null;
                    _analyzedWordCount = null;
                    _analyzedModeLabel = null;
                    _analyzedTask = null;
                    _tab = 0;
                  }),
                  itemBuilder: (_) => _modes.map((m) => PopupMenuItem(value: m, child: Text(m.label))).toList(),
                  child: Chip(
                    avatar: const Icon(Icons.tune_rounded, size: 16),
                    label: Text(_mode.label),
                  ),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: _nirveTabs(),
            ),
            Expanded(
              child: _tab == 0
                ? _writing()
                : _tab == 1
                  ? SingleChildScrollView(padding: const EdgeInsets.all(16), child: _results())
                  : _tab == 2
                    ? _history()
                    : _tab == 3
                      ? _dna()
                      : _profile(),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _dna() => FutureBuilder<Map<String,dynamic>>(
    future:_api.loadLearningProfile(),
    builder:(context,snapshot) {
      if(snapshot.connectionState==ConnectionState.waiting)return const Center(child:CircularProgressIndicator());
      final data=snapshot.data??const <String,dynamic>{};
      final dna=data['dna'] is Map?Map<String,dynamic>.from(data['dna'] as Map):<String,dynamic>{};
      final weaknesses=data['weaknesses'] is List?data['weaknesses'] as List:const [];
      const labels={'analytical':'Analytical','academic':'Academic','persuasive':'Persuasive','structural':'Structural','evidence':'Evidence','vocabulary':'Vocabulary'};
      final values=labels.keys.where(dna.containsKey).map((k)=>(labels[k]!,((dna[k] as num?)?.toDouble()??0).clamp(0,100))).toList();
      final sorted=[...values]..sort((a,b)=>b.$2.compareTo(a.$2));
      return ListView(padding:const EdgeInsets.all(16),children:[
        _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Writing DNA',style:TextStyle(fontWeight:FontWeight.w800,fontSize:18)),
          const Text('Your evolving writing profile · six intelligence dimensions'),
          if(values.isEmpty)const Padding(padding:EdgeInsets.only(top:12),child:Text('Complete your first analysis to build your Writing DNA.')),
          for(final item in values)...[
            const SizedBox(height:12),
            Row(children:[Expanded(child:Text(item.$1)),Text(item.$2.round().toString()+'/100',style:const TextStyle(fontWeight:FontWeight.w700))]),
            const SizedBox(height:5),LinearProgressIndicator(value:item.$2/100,minHeight:7),
          ],
          if(sorted.isNotEmpty)...[
            const SizedBox(height:14),
            Text('Current strength: '+sorted.first.$1+' · '+sorted.first.$2.round().toString()),
            Text('Growth focus: '+sorted.last.$1+' · '+sorted.last.$2.round().toString()),
          ],
        ])),
        _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
          const Text('Learning Memory · Recurring weaknesses',style:TextStyle(fontWeight:FontWeight.w700)),
          if(weaknesses.isEmpty)const Padding(padding:EdgeInsets.only(top:8),child:Text('No recurring weaknesses recorded yet.')),
          for(final w in weaknesses)if(w is Map)ListTile(
            dense:true,leading:const Icon(Icons.track_changes_outlined),
            title:Text(w['label']?.toString()??''),
            trailing:Text('×'+(w['count']??1).toString()),
            subtitle:w['last_seen']==null?null:Text('Last seen '+w['last_seen'].toString()),
          ),
        ])),
        if(!_api.isSignedIn)TextButton(onPressed:_auth,child:const Text('Sign in to sync Writing DNA and learning memory')),
      ]);
    },
  );

  Future<List<Map<String,dynamic>>> _loadCombinedHistory() async {
    final local = await _api.syncEssayArchive();
    final cloud = await _api.loadHistory();
    final items = <Map<String,dynamic>>[];
    for (final row in local) {
      items.add({...row, '_local_archive': true});
    }
    for (final row in cloud) {
      final preview = row['essay_preview']?.toString() ?? '';
      final duplicate = local.any((saved) =>
        saved['ctx']?.toString() == row['ctx']?.toString() &&
        saved['word_count']?.toString() == row['word_count']?.toString() &&
        preview.isNotEmpty &&
        (saved['essay']?.toString() ?? '').startsWith(preview));
      if (!duplicate) items.add({...row, '_local_archive': false});
    }
    items.sort((a,b) {
      final da = DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
      final db = DateTime.tryParse(b['created_at']?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
      return db.compareTo(da);
    });
    return items;
  }

  Future<void> _openArchivedWriting(Map<String,dynamic> row) async {
    if (row['_local_archive'] != true) return;
    final essay = row['essay']?.toString() ?? '';
    final modeId = row['ctx']?.toString() ?? 'ielts_t2';
    final mode = _modes.where((m)=>m.id==modeId).firstOrNull ?? _modes.first;
    final rawResult = row['result'];
    final archive = await _api.loadEssayArchive();
    final currentIndex = archive.indexWhere((item) => item['id']?.toString() == row['id']?.toString());
    final previous = currentIndex >= 0 && currentIndex + 1 < archive.length ? archive[currentIndex + 1] : null;
    final previousWeaknesses = previous != null && previous['result'] is Map
        ? _weaknessesFromResult(Map<String, dynamic>.from(previous['result'] as Map))
        : <String>[];
    if (rawResult is! Map) {
      setState(() {
        _editor.text = essay;
        _mode = mode;
        _hasPreviousReport = previous != null;
        _previousWeaknesses = previousWeaknesses;
        _analyzedEssay = essay;
        _analyzedWordCount = (row['word_count'] as num?)?.toInt();
        _analyzedModeLabel = mode.label;
        _analyzedTask = '';
        _tab = 0;
        _error = 'The saved essay is available, but its full report is missing.';
      });
      return;
    }
    setState(() {
      _editor.text = essay;
      _mode = mode;
      _hasPreviousReport = previous != null;
      _previousWeaknesses = previousWeaknesses;
      _analyzedEssay = essay;
      _analyzedWordCount = (row['word_count'] as num?)?.toInt();
      _analyzedModeLabel = mode.label;
      _analyzedTask = '';
      _result = NirveAnalysis(
        result: Map<String,dynamic>.from(rawResult),
        runId: row['run_id']?.toString(),
        plan: row['plan']?.toString(),
        used: (row['used'] as num?)?.toInt(),
        limit: (row['limit'] as num?)?.toInt(),
      );
      _evolution = null;
      _proofread = null;
      _exercises = [];
      _answers.clear();
      _exerciseIndex = 0;
      _tab = 1;
      _error = null;
    });
  }

  Widget _compareWriting(List<Map<String,dynamic>> rows) {
    final selected = rows.where((r) => _compareIds.contains(r['id']?.toString())).toList();
    if (selected.length != 2) return const SizedBox.shrink();
    final left = selected[0], right = selected[1];
    final a = left['result'] is Map ? Map<String,dynamic>.from(left['result'] as Map) : <String,dynamic>{};
    final b = right['result'] is Map ? Map<String,dynamic>.from(right['result'] as Map) : <String,dynamic>{};
    final sa = a['scores'] is Map ? Map<String,dynamic>.from(a['scores'] as Map) : <String,dynamic>{};
    final sb = b['scores'] is Map ? Map<String,dynamic>.from(b['scores'] as Map) : <String,dynamic>{};
    final keys = <String>{...sa.keys.map((e)=>e.toString()), ...sb.keys.map((e)=>e.toString())}.toList()..sort();
    String value(dynamic v) => v == null ? '—' : v.toString();
    Widget metric(String label, dynamic x, dynamic y) => Padding(
      padding: const EdgeInsets.symmetric(vertical:6),
      child: Row(children:[
        Expanded(flex:3,child:Text(label)),
        Expanded(child:Text(value(x),textAlign:TextAlign.center,style:const TextStyle(fontWeight:FontWeight.w700))),
        Expanded(child:Text(value(y),textAlign:TextAlign.center,style:const TextStyle(fontWeight:FontWeight.w700))),
      ]),
    );
    final ga = a['thinking_gaps'] is List ? (a['thinking_gaps'] as List).map((e)=>e.toString()).toList() : <String>[];
    final gb = b['thinking_gaps'] is List ? (b['thinking_gaps'] as List).map((e)=>e.toString()).toList() : <String>[];
    return _panel(Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Row(children:[
        const Expanded(child:Text('Writing comparison',style:TextStyle(fontWeight:FontWeight.w800,fontSize:17))),
        IconButton(tooltip:'Clear comparison',onPressed:()=>setState(_compareIds.clear),icon:const Icon(Icons.close)),
      ]),
      Text('Earlier / selected A',style:Theme.of(context).textTheme.labelSmall),
      Row(children:[const Spacer(),Expanded(child:Text(left['ctx']?.toString()??'Writing',textAlign:TextAlign.center)),Expanded(child:Text(right['ctx']?.toString()??'Writing',textAlign:TextAlign.center))]),
      const Divider(),
      metric('Band',a['band'],b['band']),
      metric('Writing score',a['writing_score'],b['writing_score']),
      metric('Thinking score',a['thinking_score'],b['thinking_score']),
      for(final k in keys)metric(k,sa[k],sb[k]),
      const Divider(),
      const Text('Thinking gaps · A',style:TextStyle(fontWeight:FontWeight.w700)),
      Text(ga.isEmpty?'No recorded gaps':ga.join(' · ')),
      const SizedBox(height:8),
      const Text('Thinking gaps · B',style:TextStyle(fontWeight:FontWeight.w700)),
      Text(gb.isEmpty?'No recorded gaps':gb.join(' · ')),
    ]));
  }

  void _toggleCompare(Map<String,dynamic> row) {
    if (row['_local_archive'] != true) return;
    final id = row['id']?.toString();
    if (id == null) return;
    setState(() {
      if (_compareIds.contains(id)) {
        _compareIds.remove(id);
      } else {
        if (_compareIds.length == 2) _compareIds.remove(_compareIds.first);
        _compareIds.add(id);
      }
    });
  }

  Widget _history() => FutureBuilder<List<Map<String,dynamic>>>(
    future: _loadCombinedHistory(),
    builder: (context, snapshot) {
      if (!_api.isSignedIn && snapshot.connectionState==ConnectionState.waiting) {
        return const Center(child:CircularProgressIndicator());
      }
      if (snapshot.connectionState == ConnectionState.waiting) return const Center(child:CircularProgressIndicator());
      final rows = snapshot.data ?? [];
      if (rows.isEmpty) return Center(child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Text('No saved writing sessions yet.'),
        if(!_api.isSignedIn)TextButton(onPressed:_auth,child:const Text('Sign in to enable cloud history')),
      ]));
      return ListView(padding:const EdgeInsets.all(16),children:[
        if (rows.any((r)=>r['_local_archive']==true)) ...[
          _panel(Row(children:[
            const Expanded(child:Text('Compare two saved writings',style:TextStyle(fontWeight:FontWeight.w700))),
            Text('${_compareIds.length}/2 selected'),
          ])),
          _compareWriting(rows),
        ],
        for(final row in rows) Card(child:ListTile(
          leading:Icon(row['_local_archive']==true?Icons.description_outlined:Icons.cloud_outlined),
          title:Text('${row['ctx'] ?? 'Writing'} · Band ${row['band'] ?? '—'}'),
          subtitle:Text('${row['word_count'] ?? 0} words · ${row['essay'] ?? row['essay_preview'] ?? ''}',maxLines:2,overflow:TextOverflow.ellipsis),
          trailing:Wrap(crossAxisAlignment:WrapCrossAlignment.center,children:[
            if(row['_local_archive']==true)IconButton(
              tooltip:_compareIds.contains(row['id']?.toString())?'Remove from comparison':'Add to comparison',
              onPressed:()=>_toggleCompare(row),
              icon:Icon(_compareIds.contains(row['id']?.toString())?Icons.check_circle:Icons.compare_arrows),
            ),
            Column(mainAxisAlignment:MainAxisAlignment.center,children:[Text('W ${row['writing_score'] ?? '—'}'),Text('T ${row['thinking_score'] ?? '—'}')]),
          ]),
          onTap:row['_local_archive']==true?()=>_openArchivedWriting(row):null,
        )),
      ]);
    },
  );

  Widget _examTimerPanel() => _panel(Row(children:[
    const Icon(Icons.timer_outlined),
    const SizedBox(width:10),
    Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Exam timer',style:TextStyle(fontWeight:FontWeight.w700)),
      Text(_examClock,style:Theme.of(context).textTheme.titleLarge?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
      Text(_examRemaining == Duration.zero ? 'Time is up' : (_examTimerRunning ? 'Countdown running' : 'Ready · ${_examDurationForMode(_mode).inMinutes} min suggested time'),style:Theme.of(context).textTheme.bodySmall),
    ])),
    IconButton(tooltip:_examTimerRunning?'Pause timer':'Start timer',onPressed:_examRemaining==Duration.zero?null:(_examTimerRunning?_pauseExamTimer:_startExamTimer),icon:Icon(_examTimerRunning?Icons.pause_rounded:Icons.play_arrow_rounded)),
    IconButton(tooltip:'Reset timer',onPressed:_resetExamTimer,icon:const Icon(Icons.restart_alt_rounded)),
  ]));

  Widget _writing() => ListView(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
    children: [
      _panel(Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _mode.label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              Text(
                _mode.min > 0 ? 'Min. ${_mode.min} words' : 'Open writing',
                style: Theme.of(context).textTheme.labelSmall,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(_mode.prompt, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          TextField(
            controller: _task,
            maxLines: 2,
            readOnly: _busy,
            decoration: const InputDecoration(
              labelText: 'Task prompt (editable)',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      )),
      const SizedBox(height: 12),
      _examTimerPanel(),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (context, constraints) {
        final editor = _panel(Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.edit_note_rounded, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 8),
              const Expanded(child: Text('Your Writing Workspace', style: TextStyle(fontWeight: FontWeight.w800))),
              Text('$_words words', style: Theme.of(context).textTheme.labelSmall),
            ]),
            const SizedBox(height: 14),
            TextField(
              controller: _editor,
              style: TextStyle(fontSize: _editorFontSize),
              minLines: 14,
              maxLines: null,
              readOnly: _busy,
              keyboardType: TextInputType.multiline,
              decoration: const InputDecoration(
                hintText: 'Paste your essay or start writing...',
                alignLabelWithHint: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            _voiceToolsPanel(),
            if (_mode.min > 0) ...[
              const SizedBox(height: 12),
              LinearProgressIndicator(value: (_words / _mode.min).clamp(0.0, 1.0), minHeight: 6),
              const SizedBox(height: 6),
              Text('$_words / ${_mode.min} words', style: Theme.of(context).textTheme.labelSmall),
            ],
            const SizedBox(height: 16),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: [
                OutlinedButton.icon(
                  onPressed: _busy ? null : () {
                    _editor.clear();
                    setState(() {
                      _result = null;
                      _analyzedEssay = null;
                      _analyzedWordCount = null;
                      _analyzedModeLabel = null;
                      _analyzedTask = null;
                    });
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Clear'),
                ),
                FilledButton.icon(
                  onPressed: _busy || _words < 30 ? null : _analyze,
                  icon: _busy
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.auto_awesome),
                  label: Text(_busy ? 'Analysing…' : 'Analyse My Writing'),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
                  ),
                ),
              ],
            ),
          ],
        ));
        if (constraints.maxWidth >= 940) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 7, child: editor),
              const SizedBox(width: 14),
              Expanded(flex: 4, child: _performanceOverview()),
            ],
          );
        }
        return Column(
          children: [
            editor,
            const SizedBox(height: 12),
            _performanceOverview(),
          ],
        );
      }),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
    ],
  );
}

class _Mode {
  const _Mode(this.id,this.label,this.min,this.scale,this.dims,this.prompt);
  final String id,label,scale,prompt;
  final int min;
  final List<String> dims;
}
