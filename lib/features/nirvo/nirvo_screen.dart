import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/nir_cloud_service.dart';
import '../../services/nirvo_auth_service.dart';
import '../../services/nirvo_service.dart';
import '../../services/nirvo_store.dart';
import '../../core/module_login_gate.dart';
import '../../services/nirvo_voice_service.dart';
import '../shell/shell_scaffold.dart';

enum _NirvoTab { chat, practice, ielts, learning, progress, account }

class NirvoScreen extends StatefulWidget {
  const NirvoScreen({super.key});
  @override
  State<NirvoScreen> createState() => _NirvoScreenState();
}

class _NirvoScreenState extends State<NirvoScreen> {
  bool _authReady = false;
  bool _immersive = false;
  bool _showImmersiveSettings = false;
  final _api = NirvoService();
  final _store = NirvoStore();
  final _voice = NirvoVoiceService();
  final _message = TextEditingController();
  final _practice = TextEditingController();
  final _ielts = TextEditingController();
  final _topic = TextEditingController(text: 'Daily Life');
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _displayName = TextEditingController();
  final _lastName = TextEditingController();
  final _nativeLanguage = TextEditingController();
  final _purpose = TextEditingController();
  final _workspaceScrollController = ScrollController();
  final List<Map<String, String>> _chat = [];

  _NirvoTab _tab = _NirvoTab.chat;
  String _level = 'B1', _mode = 'Speaking Coach', _focus = 'Grammar';
  String _language = 'en', _accent = 'American';
  String _feedback = 'Concise corrections';
  String _currentLevel = 'B1', _targetLevel = 'B2';
  String _dailyMinutes = '20', _weeklyDays = '5', _weeklySessions = '5';
  String _profileFeedback = 'Balanced';
  final Set<String> _profileFocus = {'Speaking', 'Vocabulary'};
  String _practiceFeedback = '', _ieltsFeedback = '', _status = '';
  Map<String, dynamic> _practiceResult = {};
  bool _busy = false, _listening = false, _voiceReady = false;
  bool _voiceConversation = false, _syncing = false;
  int _part = 1, _questionIndex = 0, _ieltsSeconds = 0;
  bool _ieltsPrep = false;
  Timer? _ieltsTimer;
  double _confidence = 0;
  List<Map<String, dynamic>> _sessions = [];
  Map<String, dynamic> _memory = {}, _path = {};

  static const _topics = [
    'Daily Life', 'Business', 'Travel', 'Job Interview', 'Education',
    'Public Speaking', 'Technology', 'Culture', 'Health and Lifestyle'
  ];
  static const _modes = [
    'Speaking Coach', 'Free Conversation', 'Roleplay',
    'Vocabulary Focus', 'Weakness Focus'
  ];
  static const _questions = {
    1: ['Do you work or study?', 'What do you enjoy doing in your free time?',
      'Do you prefer spending time alone or with friends?'],
    2: ['Describe a skill you would like to learn.',
      'Describe a memorable journey.', 'Describe a person who influenced you.'],
    3: ['Why should people continue learning throughout life?',
      'How has technology changed communication?',
      'Should schools focus more on practical skills?'],
  };

  String get _question => _questions[_part]![_questionIndex % _questions[_part]!.length];
  bool get _signedIn => NirCloudService.instance.currentUser != null;
  bool get _nirvoSignedIn => NirvoAuthService.instance.currentUser != null;

  @override
  void initState() {
    super.initState();
    _restore();
    _initVoice();
  }

  Future<void> _restore() async {
    try { await NirvoAuthService.instance.initialize(); } catch (_) {}
    if (NirCloudService.instance.currentUser != null) {
      try {
        await _store.syncCloud();
      } catch (_) {
        // Local records remain available if cloud sync is temporarily offline.
      }
    }
    final sessions = await _store.sessionsForDashboard();
    final memory = await _store.memory();
    final path = await _store.learningPath();
    final user = NirvoAuthService.instance.currentUser;
    if (!mounted) return;
    if (user != null) {
      final metadata = user.userMetadata ?? {};
      _displayName.text = metadata['first_name']?.toString() ?? '';
      _lastName.text = metadata['last_name']?.toString() ?? '';
      _nativeLanguage.text = metadata['native_language']?.toString() ?? '';
      _purpose.text = metadata['goal_purpose']?.toString() ?? '';
      _accent = metadata['pref_accent'] == 'British' ? 'British' : 'American';
      _currentLevel = metadata['level_current']?.toString() ?? 'B1';
      _targetLevel = metadata['level_target']?.toString() ?? 'B2';
      _dailyMinutes = (metadata['goal_daily_min'] ?? 20).toString();
      _weeklyDays = (metadata['goal_weekly_days'] ?? 5).toString();
      _weeklySessions = (metadata['goal_weekly_sessions'] ?? 5).toString();
      _profileFeedback = metadata['pref_feedback']?.toString() ?? 'Balanced';
      final focus = metadata['goal_focus'];
      if (focus is List) {
        _profileFocus
          ..clear()
          ..addAll(focus.map((e) => e.toString()));
      }
    }
    setState(() {
      _sessions = sessions;
      _memory = memory;
      _path = path;
      _authReady = true;
    });
  }

  Future<void> _initVoice() async {
    final ready = await _voice.initialize(
      onStatus: (status) {
        if (mounted) setState(() => _listening = status == 'listening');
      },
      onError: (error) {
        if (mounted) setState(() => _status = 'Microphone error: $error');
      },
    );
    if (mounted) setState(() => _voiceReady = ready);
  }

  @override
  void dispose() {
    _ieltsTimer?.cancel();
    _message.dispose();
    _practice.dispose();
    _ielts.dispose();
    _topic.dispose();
    _email.dispose();
    _password.dispose();
    _displayName.dispose();
    _lastName.dispose();
    _nativeLanguage.dispose();
    _purpose.dispose();
    _workspaceScrollController.dispose();
    unawaited(_voice.dispose());
    _api.dispose();
    super.dispose();
  }

  Future<void> _save(
    String type, List<Map<String, String>> transcript, String summary, {
    Map<String, dynamic>? scores,
    Map<String, dynamic>? memory,
  }) async {
    final now = DateTime.now();
    final localSession = {
      'id': now.microsecondsSinceEpoch.toString(),
      'type': type, 'topic': _topic.text, 'level': _level,
      'createdAt': now.toIso8601String(), 'transcript': transcript,
      'summary': summary,
      if (scores != null) 'scores': scores,
      if (memory != null) 'memory': memory,
    };
    await _store.saveSession(localSession);
    if (_nirvoSignedIn) {
      try {
        final remoteId = await _store.saveOriginalSession(
          source: type == 'Speaking Chat' ? 'chat' : 'practice',
          topic: type.startsWith('IELTS') ? '$type · ${_topic.text}' : _topic.text,
          transcript: transcript.map((turn) =>
            '${turn['role']}: ${turn['content']}').join('\n'),
          insight: summary,
          scores: scores,
          memory: memory,
        );
        if (remoteId != null) {
          localSession['originalSessionId'] = remoteId.toString();
          await _store.saveSession(localSession);
        }
      } catch (_) {
        if (mounted) setState(() =>
          _status = 'Saved on this device. Original NIRVO cloud history is temporarily unavailable.');
      }
    }
    if (_signedIn) {
      try { await _store.syncCloud(); } catch (_) {}
    }
    final sessions = await _store.sessionsForDashboard();
    if (mounted) setState(() => _sessions = sessions);
  }

  Future<void> _send() async {
    final text = _message.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() {
      _busy = true; _status = '';
      _chat.add({'role': 'user', 'content': text});
      _message.clear();
    });
    try {
      final reply = await _api.respond(
        learnerText: text, history: List.of(_chat), level: _level,
        mode: _mode, topic: _topic.text, feedbackPreference: _feedback,
        outputLanguage: _language, memory: _memory,
      );
      if (!mounted) return;
      setState(() => _chat.add({'role': 'assistant', 'content': reply}));
      await _save('Speaking Chat', List.of(_chat), reply);
      if (_voiceConversation) await _speak(reply);
    } catch (error) {
      if (mounted) setState(() => _status = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _spokenEnglish(String reply) {
    final first = _language != 'en'
        ? reply.split(RegExp(r'\n\s*\n|\n')).first.trim()
        : reply.trim();
    return first.length > 600 ? first.substring(0, 600) : first;
  }

  Future<void> _speak(String reply) async {
    try {
      final audio = await _api.synthesizeSpeech(
        _spokenEnglish(reply), accent: _accent);
      await _voice.playAudio(audio);
    } catch (error) {
      if (mounted) setState(() => _status = error.toString());
    }
  }

  Future<void> _mic(TextEditingController controller) async {
    if (_listening) { await _voice.stopListening(); return; }
    if (!_voiceReady) {
      await _initVoice();
      if (!_voiceReady) {
        if (mounted) setState(() =>
          _status = 'Speech recognition unavailable. Check microphone permission.');
        return;
      }
    }
    final base = controller.text;
    final ok = await _voice.listen(
      locale: 'en-US',
      onResult: (words, done, confidence) {
        if (!mounted) return;
        final value = base.isEmpty ? words : '$base $words';
        controller.value = TextEditingValue(
          text: value, selection: TextSelection.collapsed(offset: value.length));
        setState(() => _confidence = confidence);
        if (done && _voiceConversation && controller == _message) {
          _send();
        }
      },
    );
    if (!ok && mounted) setState(() => _status = 'Could not start microphone.');
  }

  Future<void> _runPractice() async {
    final text = _practice.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() { _busy = true; _status = ''; });
    try {
      final result = await _api.evaluatePractice(
        transcript: text, level: _level, focus: _focus);
      final feedback = _formatPracticeFeedback(result);
      final practiceMemory = Map<String, dynamic>.from(result['memory'] as Map? ?? {});
      final weaknesses = List<String>.from(
        _memory['recurringWeaknesses'] ?? [])..add(_focus);
      _memory = {
        ..._memory,
        'lastPractice': DateTime.now().toIso8601String(),
        'updatedAt': DateTime.now().toIso8601String(),
        'recurringWeaknesses': weaknesses.toSet().toList(),
        'lastTranscript': text,
        'latestPracticeMemory': practiceMemory,
      };
      if (!mounted) return;
      setState(() { _practiceFeedback = feedback; _practiceResult = result; });
      await _store.saveMemory(_memory);
      await _save('Speaking Practice', [{'role': 'user', 'content': text}],
        feedback,
        scores: {
          'overall': result['overall_score'],
          'pronunciation': result['pronunciation_score'],
          'fluency': result['fluency_score'],
          'grammar': result['grammar_score'],
          'vocabulary': result['vocabulary_score'],
        },
        memory: practiceMemory,
      );
      if (_signedIn) { try { await _store.syncCloud(); } catch (_) {} }
    } catch (error) {
      if (mounted) setState(() => _status = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _formatPracticeFeedback(Map<String, dynamic> result) {
    final lines = <String>[];
    final vocabulary = result['vocabulary_score'];
    lines.add('Vocabulary: ${vocabulary == null ? 'Not scored (short sample)' : '$vocabulary/100'}'
      '${result['vocabulary_cefr'] == null ? '' : ' · ${result['vocabulary_cefr']}'}');
    final feedback = result['feedback'];
    if (feedback is List && feedback.isNotEmpty) {
      lines.add('');
      lines.add('Detailed Feedback');
      for (final item in feedback.whereType<Map>()) {
        final title = item['title']?.toString() ?? '';
        final detail = item['detail']?.toString() ?? '';
        if (title.isNotEmpty || detail.isNotEmpty) lines.add('• $title: $detail');
      }
    }
    final encouragement = result['encouragement']?.toString() ?? '';
    if (encouragement.isNotEmpty) {
      lines.add('');
      lines.add(encouragement);
    }
    final watch = result['pron_watch'];
    if (watch is List && watch.isNotEmpty) {
      lines.add('');
      lines.add('Spelling-based pronunciation practice');
      for (final item in watch.whereType<Map>()) {
        lines.add('• ${item['word']}: ${item['tip']}');
      }
    }
    return lines.join('\n');
  }


  Future<void> _runIelts() async {
    final text = _ielts.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() { _busy = true; _status = ''; });
    try {
      final result = await _api.evaluateIelts(
        part: _part, question: _question, answer: text);
      if (!mounted) return;
      setState(() => _ieltsFeedback = result);
      await _save('IELTS Speaking Part $_part', [
        {'role': 'examiner', 'content': _question},
        {'role': 'candidate', 'content': text},
      ], result);
    } catch (error) {
      if (mounted) setState(() => _status = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _startIeltsTimer() {
    _ieltsTimer?.cancel();
    setState(() {
      _ieltsPrep = _part == 2;
      _ieltsSeconds = _part == 2 ? 60 : (_part == 1 ? 30 : 60);
    });
    _ieltsTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) { timer.cancel(); return; }
      if (_ieltsSeconds <= 1) {
        if (_ieltsPrep) {
          setState(() { _ieltsPrep = false; _ieltsSeconds = 120; });
        } else {
          timer.cancel();
          setState(() { _ieltsSeconds = 0; _status = 'IELTS response time is over. You can submit your answer for feedback.'; });
        }
      } else {
        setState(() => _ieltsSeconds--);
      }
    });
  }

  void _nextIeltsQuestion() {
    _ieltsTimer?.cancel();
    setState(() {
      _questionIndex = (_questionIndex + 1) % _questions[_part]!.length;
      _ieltsSeconds = 0;
      _ieltsPrep = false;
      _ieltsFeedback = '';
      _ielts.clear();
    });
  }

  String get _ieltsTimerLabel =>
      '${(_ieltsSeconds ~/ 60).toString().padLeft(2, '0')}:${(_ieltsSeconds % 60).toString().padLeft(2, '0')}';

  Future<void> _savePath() async {
    const levels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];
    final index = levels.indexOf(_level);
    _path = {
      'currentLevel': _level,
      'targetLevel': levels[(index + 1).clamp(0, 5)],
      'dailyGoalMinutes': 20, 'focus': _focus,
      'updatedAt': DateTime.now().toIso8601String(),
    };
    await _store.saveLearningPath(_path);
    if (_signedIn) { try { await _store.syncCloud(); } catch (_) {} }
    if (mounted) setState(() {});
  }

  Future<void> _syncNow() async {
    if (!_signedIn) {
      setState(() => _status = 'Sign in to your NIR Intelligence account to sync NIRVO data.');
      return;
    }
    setState(() { _syncing = true; _status = ''; });
    try {
      await _store.syncCloud();
      await _restore();
      if (mounted) setState(() => _status = 'NIRVO data synced successfully.');
    } catch (error) {
      if (mounted) setState(() => _status = 'Cloud sync unavailable: $error');
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _signIn({required bool create}) async {
    try {
      final auth = NirvoAuthService.instance;
      if (create) {
        await auth.signUp(_email.text, _password.text,
          firstName: _displayName.text);
      } else {
        await auth.signIn(_email.text, _password.text);
      }
      await _restore();
      if (_signedIn) { try { await _store.syncCloud(); } catch (_) {} }
      if (mounted) setState(() => _status = auth.currentUser == null
        ? 'Check your email to confirm your NIRVO account.'
        : 'Original NIRVO account connected.');
    } catch (error) {
      if (mounted) setState(() => _status = error.toString());
    }
  }

  Future<void> _resetPassword() async {
    try {
      await NirvoAuthService.instance.resetPassword(_email.text);
      if (mounted) setState(() => _status = 'Password reset email sent.');
    } catch (error) {
      if (mounted) setState(() => _status = error.toString());
    }
  }

  Future<void> _saveNirvoProfile() async {
    try {
      await NirvoAuthService.instance.updateProfile({
        'first_name': _displayName.text.trim(),
        'last_name': _lastName.text.trim(),
        'native_language': _nativeLanguage.text.trim(),
        'level_current': _currentLevel,
        'level_target': _targetLevel,
        'goal_purpose': _purpose.text.trim(),
        'goal_daily_min': int.tryParse(_dailyMinutes),
        'goal_weekly_days': int.tryParse(_weeklyDays),
        'goal_weekly_sessions': int.tryParse(_weeklySessions),
        'goal_focus': _profileFocus.toList(),
        'pref_accent': _accent,
        'pref_feedback': _profileFeedback,
      });
      if (mounted) setState(() => _status = 'NIRVO profile updated.');
    } catch (error) {
      if (mounted) setState(() => _status = error.toString());
    }
  }

  Widget _drop(String label, String value, List<String> values,
    ValueChanged<String?> change) => DropdownButtonFormField<String>(
      isExpanded: true,
      value: value,
      decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
      items: values.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
      onChanged: change,
    );

  Widget _card(String title, String subtitle, Widget child) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium
          ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 14), child,
      ]),
    ),
  );

  Widget _output(String text) => text.isEmpty ? const SizedBox.shrink()
    : Container(
      width: double.infinity, padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12)),
      child: SelectableText(text));

  Widget _micButton(TextEditingController controller) => OutlinedButton.icon(
    onPressed: _busy ? null : () => _mic(controller),
    icon: Icon(_listening ? Icons.mic_off : Icons.mic),
    label: Text(_listening ? 'Stop listening' : 'Speak'));

  String _tabLabel(_NirvoTab tab) => switch (tab) {
    _NirvoTab.chat => 'Speaking Chat',
    _NirvoTab.practice => 'Practice',
    _NirvoTab.ielts => 'IELTS Mock Test',
    _NirvoTab.learning => 'Learning Path',
    _NirvoTab.progress => 'Dashboard',
    _NirvoTab.account => 'Account',
  };

  IconData _tabIcon(_NirvoTab tab) => switch (tab) {
    _NirvoTab.chat => Icons.forum_outlined,
    _NirvoTab.practice => Icons.graphic_eq_rounded,
    _NirvoTab.ielts => Icons.assignment_turned_in_outlined,
    _NirvoTab.learning => Icons.route_outlined,
    _NirvoTab.progress => Icons.insights_rounded,
    _NirvoTab.account => Icons.person_outline_rounded,
  };

  Widget _workspaceHeader() {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final accent = Theme.of(context).colorScheme.primary;
    final blush = Theme.of(context).colorScheme.secondary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsetsDirectional.fromSTEB(18, 17, 18, 17),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: accent.withOpacity(.30)),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            accent.withOpacity(dark ? .13 : .075),
            Theme.of(context).colorScheme.surface,
            blush.withOpacity(dark ? .07 : .035),
          ],
        ),
      ),
      child: LayoutBuilder(builder: (context, constraints) {
        final compact = constraints.maxWidth < 520;
        final brand = Row(children: [
          Container(
            width: 48, height: 48,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent.withOpacity(.12),
              border: Border.all(color: accent.withOpacity(.55)),
              boxShadow: [BoxShadow(color: accent.withOpacity(.12), blurRadius: 18)],
            ),
            alignment: Alignment.center,
            child: Text('N', style: TextStyle(
              color: accent, fontSize: 25, fontWeight: FontWeight.w800,
              fontFamily: 'serif', letterSpacing: 1.5,
            )),
          ),
          const SizedBox(width: 13),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('NIRVO', style: TextStyle(
                color: accent, fontSize: 23, fontWeight: FontWeight.w700,
                letterSpacing: 4.2, fontFamily: 'serif',
              )),
              Text('S P E A K I N G   I N T E L L I G E N C E',
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  letterSpacing: compact ? .65 : 1.05,
                  fontWeight: FontWeight.w700,
                )),
              const SizedBox(height: 4),
              Text('AI speaking coach · NIR Academy',
                maxLines: 2, overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall),
            ],
          )),
        ]);
        final focusBtn = FilledButton.icon(
          onPressed: () => setState(() => _immersive = true),
          icon: const Icon(Icons.center_focus_strong_rounded, size: 18),
          label: const Text('Focus mode'),
          style: FilledButton.styleFrom(visualDensity: VisualDensity.compact),
        );
        final workspaceStatus = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: accent.withOpacity(.12),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: accent.withOpacity(.35)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.circle, size: 7, color: accent),
                const SizedBox(width: 6),
                Text('WORKSPACE', style: TextStyle(
                  color: accent, fontSize: 9, letterSpacing: 1.1,
                  fontWeight: FontWeight.w800,
                )),
              ]),
            ),
            const SizedBox(height: 6),
            Text('${_sessions.length} saved sessions',
              style: Theme.of(context).textTheme.labelSmall),
          ],
        );
        if (compact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              brand,
              const SizedBox(height: 12),
              Row(children: [
                Expanded(child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: workspaceStatus)),
                const SizedBox(width: 10),
                focusBtn,
              ]),
            ],
          );
        }
        return Row(children: [
          Expanded(child: brand),
          const SizedBox(width: 12),
          workspaceStatus,
          const SizedBox(width: 12),
          focusBtn,
        ]);
      }),
    );
  }

  Widget _workspaceNavigation() => SizedBox(
    height: 58,
    child: Scrollbar(
      thumbVisibility: true,
      interactive: true,
      child: ListView(
      controller: _workspaceScrollController,
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsetsDirectional.fromSTEB(16, 7, 16, 7),
      children: [
        for (final tab in _NirvoTab.values)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: ChoiceChip(
              avatar: Icon(_tabIcon(tab), size: 17),
              label: Text(_tabLabel(tab)),
              selected: _tab == tab,
              showCheckmark: false,
              onSelected: (_) => setState(() => _tab = tab),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
      ],
      ),
    ),
  );

  Widget _chatSettingsBar() {
    final cs = Theme.of(context).colorScheme;
    final summary = [
      _level,
      _mode,
      _topic.text.isEmpty ? 'Daily Life' : _topic.text,
      _accent,
      'Reply: $_language',
    ].join('  ·  ');
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 0),
      child: Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          onTap: () => setState(() => _showImmersiveSettings = !_showImmersiveSettings),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              Icon(Icons.tune_rounded, size: 20, color: cs.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Conversation Studio',
                      style: Theme.of(context).textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w800)),
                    Text(summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              Icon(_showImmersiveSettings
                ? Icons.expand_less_rounded : Icons.expand_more_rounded),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _chatSettingsPanel() => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .42),
    child: SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 0),
      child: _card('Session settings',
        'Choose how NIRVO guides your speaking session.',
        LayoutBuilder(builder: (context, c) {
          final cols = c.maxWidth < 420 ? 2 : (c.maxWidth < 760 ? 3 : 6);
          final w = (c.maxWidth - 8 * (cols - 1)) / cols;
          return Wrap(spacing: 8, runSpacing: 12, children: [
            SizedBox(width: w, child: _drop('CEFR', _level,
              ['A1','A2','B1','B2','C1','C2'], (v) => setState(() => _level = v!))),
            SizedBox(width: w, child: _drop('Mode', _mode, _modes,
              (v) => setState(() => _mode = v!))),
            SizedBox(width: w, child: _drop('Topic', _topics.contains(_topic.text) ? _topic.text : 'Daily Life', _topics,
              (v) => setState(() => _topic.text = v!))),
            SizedBox(width: w, child: _drop('Feedback', _feedback,
              ['Concise corrections','Detailed feedback','Fluency first','Vocabulary first'],
              (v) => setState(() => _feedback = v!))),
            SizedBox(width: w, child: _drop('Reply', _language, ['en','fa','tr'],
              (v) => setState(() => _language = v!))),
            SizedBox(width: w, child: _drop('Voice', _accent, ['American','British'],
              (v) => setState(() => _accent = v!))),
          ]);
        }),
      ),
    ),
  );

  Widget _chatQuickActions() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 0),
    child: Row(children: [
      FilterChip(label: const Text('Voice Conversation'),
        selected: _voiceConversation,
        onSelected: (v) => setState(() => _voiceConversation = v)),
      const SizedBox(width: 8),
      ActionChip(label: const Text('Continue'),
        onPressed: () { _message.text = 'Please continue our conversation with a follow-up question.'; _send(); }),
      const SizedBox(width: 8),
      ActionChip(label: const Text('Challenge Me'),
        onPressed: () { _message.text = 'Give me a challenging speaking question at my current level.'; _send(); }),
      const SizedBox(width: 8),
      ActionChip(label: const Text('Use New Vocabulary'),
        onPressed: () { _message.text = 'Introduce useful new vocabulary for this topic and help me use it naturally.'; _send(); }),
    ]),
  );

  Widget _chatTab() => Column(children: [
    _chatSettingsBar(),
    if (_showImmersiveSettings) _chatSettingsPanel(),
    _chatQuickActions(),
    const SizedBox(height: 4),
    Expanded(
      child: _chat.isEmpty
        ? SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            physics: const ClampingScrollPhysics(),
            child: Center(child: Padding(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 76, height: 76,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Theme.of(context).colorScheme.primary.withOpacity(.10),
                    border: Border.all(color: Theme.of(context).colorScheme.primary.withOpacity(.35)),
                  ),
                  child: Icon(Icons.graphic_eq_rounded, size: 34,
                    color: Theme.of(context).colorScheme.primary),
                ),
                const SizedBox(height: 18),
                Text('Your speaking space',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700, fontFamily: 'serif')),
                const SizedBox(height: 7),
                Text('Start with a topic below, or speak naturally. NIRVO will adapt to your CEFR level and selected coaching mode.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium),
                const SizedBox(height: 18),
                Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8,
                  children: [
                    for (final prompt in [
                      'Talk about your daily routine',
                      'Describe a memorable journey',
                      'Discuss a future career goal',
                    ])
                      ActionChip(
                        avatar: const Icon(Icons.auto_awesome_outlined, size: 16),
                        label: Text(prompt),
                        onPressed: _busy ? null : () {
                          _message.text = prompt;
                          _send();
                        },
                      ),
                  ],
                ),
              ]),
            ),
          )))
        : ListView(padding: const EdgeInsets.all(16), children: [
          for (final message in _chat)
            Align(
              alignment: message['role'] == 'user'
                ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
              child: Container(
                constraints: const BoxConstraints(maxWidth: 760),
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  gradient: message['role'] == 'user'
                    ? LinearGradient(colors: [
                        Theme.of(context).colorScheme.primaryContainer,
                        Theme.of(context).colorScheme.primaryContainer.withOpacity(.82),
                      ])
                    : null,
                  color: message['role'] == 'user'
                    ? null : Theme.of(context).colorScheme.surfaceContainerHighest,
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant.withOpacity(.65)),
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(message['role'] == 'user' ? 18 : 5),
                    bottomRight: Radius.circular(message['role'] == 'user' ? 5 : 18),
                  ),
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(message['role'] == 'user'
                      ? Icons.person_outline_rounded : Icons.auto_awesome_rounded,
                      size: 15, color: Theme.of(context).colorScheme.primary),
                    const SizedBox(width: 6),
                    Text(message['role'] == 'user' ? 'YOU' : 'NIRVO',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        letterSpacing: 1.1, fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.primary)),
                  ]),
                  const SizedBox(height: 7),
                  SelectableText(message['content']!),
                  if (message['role'] == 'assistant')
                    Align(alignment: AlignmentDirectional.centerEnd,
                      child: IconButton(
                        tooltip: 'Listen to this response',
                        onPressed: _busy ? null : () => _speak(message['content']!),
                        icon: const Icon(Icons.volume_up_outlined))),
                ]),
              ),
            ),
        ]),
    ),
    if (_status.isNotEmpty)
      ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 52),
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Text(_status,
            style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
      ),
    Padding(
      padding: const EdgeInsets.all(12),
      child: Row(children: [
        Expanded(child: TextField(
          controller: _message, minLines: 1, maxLines: 4,
          onSubmitted: (_) => _send(),
          decoration: const InputDecoration(
            hintText: 'Say something in English…', border: OutlineInputBorder()))),
        const SizedBox(width: 6),
        IconButton.filledTonal(
          onPressed: _busy ? null : () => _mic(_message),
          icon: Icon(_listening ? Icons.mic_off : Icons.mic)),
        IconButton.filled(
          onPressed: _busy ? null : _send,
          icon: _busy
            ? const SizedBox(width: 18, height: 18,
                child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.send)),
      ]),
    ),
  ]);

  Widget _practiceScoreCard(String label, dynamic score, {String? note}) =>
    SizedBox(width: 142, child: Card(
      child: Padding(padding: const EdgeInsets.all(12), child: Column(
        crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 8),
          Text(score is num ? '${score.round()}/100' : '—',
            style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.bold)),
          if (note != null)
            Text(note, style: Theme.of(context).textTheme.bodySmall),
        ],
      )),
    ));

  Widget _practiceScoreCards() => Wrap(spacing: 8, runSpacing: 8, children: [
    _practiceScoreCard('Overall', _practiceResult['overall_score']),
    _practiceScoreCard('Speech Clarity', _practiceResult['pronunciation_score'],
      note: 'Not acoustically measured'),
    _practiceScoreCard('Fluency', _practiceResult['fluency_score'],
      note: 'Not acoustically measured'),
    _practiceScoreCard('Grammar', _practiceResult['grammar_score'],
      note: _practiceResult['grammar_cefr']?.toString()),
  ]);

  Widget _practiceTab() => ListView(padding: const EdgeInsets.all(16), children: [
    _card('Speaking Practice',
      'Speak about a topic or paste a transcript for focused feedback.',
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        TextField(controller: _topic,
          decoration: const InputDecoration(labelText: 'Topic', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        _drop('Focus area', _focus,
          ['Grammar','Vocabulary','Fluency','Coherence','Confidence'],
          (v) => setState(() => _focus = v!)),
        const SizedBox(height: 12),
        TextField(controller: _practice, minLines: 5, maxLines: 10,
          decoration: const InputDecoration(
            labelText: 'Your spoken response / transcript', border: OutlineInputBorder())),
        Wrap(spacing: 8, children: [
          _micButton(_practice),
          FilledButton.icon(onPressed: _busy ? null : _runPractice,
            icon: const Icon(Icons.analytics), label: const Text('Analyse')),
        ]),
        if (_confidence > 0)
          Text('Speech recognition confidence: ${(_confidence * 100).round()}% (not a pronunciation score)'),
        const SizedBox(height: 12),
        if (_practiceResult.isNotEmpty) ...[
          _practiceScoreCards(),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Pronunciation estimate: spelling-based practice only. Audio-level pronunciation is not scored.'),
          ),
        ],
        _output(_practiceFeedback),
      ])),
  ]);

  Widget _ieltsTab() => ListView(padding: const EdgeInsets.all(16), children: [
    _card('IELTS Speaking Mock Test',
      'Practice Parts 1, 2 and 3. Results are AI estimates, not official IELTS scores.',
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 1, label: Text('Part 1')),
            ButtonSegment(value: 2, label: Text('Part 2')),
            ButtonSegment(value: 3, label: Text('Part 3')),
          ],
          selected: {_part},
          onSelectionChanged: (s) => setState(() {
            _ieltsTimer?.cancel();
            _part = s.first; _questionIndex = 0; _ieltsSeconds = 0;
            _ieltsPrep = false; _ieltsFeedback = '';
          })),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            FilledButton.tonalIcon(
              onPressed: _startIeltsTimer,
              icon: const Icon(Icons.timer_outlined),
              label: Text(_part == 2 ? 'Start 1-min prep + 2-min talk' : 'Start answer timer')),
            if (_ieltsSeconds > 0)
              Chip(label: Text('${_ieltsPrep ? 'Preparation' : 'Speaking'} · $_ieltsTimerLabel')),
            OutlinedButton.icon(
              onPressed: _nextIeltsQuestion,
              icon: const Icon(Icons.skip_next),
              label: const Text('Next question')),
          ]),
        const SizedBox(height: 14),
        Container(width: double.infinity, padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12)),
          child: Text(_question, style: Theme.of(context).textTheme.titleMedium)),
        const SizedBox(height: 12),
        TextField(controller: _ielts, minLines: 5, maxLines: 10,
          decoration: const InputDecoration(
            labelText: 'Candidate response', border: OutlineInputBorder())),
        Wrap(spacing: 8, children: [
          _micButton(_ielts),
          FilledButton.icon(onPressed: _busy ? null : _runIelts,
            icon: const Icon(Icons.fact_check), label: const Text('Examiner feedback')),
        ]),
        const SizedBox(height: 12), _output(_ieltsFeedback),
      ])),
  ]);

  Widget _learningTab() => ListView(padding: const EdgeInsets.all(16), children: [
    _card('Adaptive Learning Path',
      'Set your current level and a weekly speaking focus.',
      Column(children: [
        _drop('Current CEFR', _level, ['A1','A2','B1','B2','C1','C2'],
          (v) => setState(() => _level = v!)),
        const SizedBox(height: 12),
        _drop('Focus', _focus,
          ['Grammar','Vocabulary','Fluency','Coherence','Confidence'],
          (v) => setState(() => _focus = v!)),
        Align(alignment: AlignmentDirectional.centerEnd,
          child: FilledButton(onPressed: _savePath, child: const Text('Save path'))),
        if (_path.isNotEmpty)
          Text('Target: ${_path['targetLevel'] ?? ''} · 20 minutes daily'),
      ])),
    _card('Learning Memory',
      'Your NIRVO learning memory is isolated from other module records.',
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Last practice: ${_memory['lastPractice'] ?? 'Not yet recorded'}'),
        const SizedBox(height: 8),
        Text('Recurring focus: ${List<String>.from(_memory['recurringWeaknesses'] ?? []).join(', ')}'),
        const SizedBox(height: 8),
        const Text('Memory is saved locally and synced to your NIR Intelligence account when signed in.'),
      ])),
  ]);

  Widget _metric(String label, String value) => SizedBox(width: 130,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(value, style: Theme.of(context).textTheme.titleLarge
        ?.copyWith(fontWeight: FontWeight.bold)),
      Text(label, style: Theme.of(context).textTheme.bodySmall),
    ]));

  Widget _progressTab() => ListView(padding: const EdgeInsets.all(16), children: [
    _card('Speaking Dashboard', 'Your saved NIRVO activity.',
      Wrap(spacing: 24, runSpacing: 16, children: [
        _metric('Sessions', _sessions.length.toString()),
        _metric('Current level', _level), _metric('Focus', _focus),
      ])),
    _card('Recent Sessions', 'Saved chat, practice and mock-test feedback.',
      _sessions.isEmpty ? const Text('No sessions saved yet.')
        : Column(children: [
          for (final session in _sessions.take(30))
            ListTile(
              leading: const Icon(Icons.record_voice_over),
              title: Text((session['type'] ?? 'Speaking session').toString()),
              subtitle: Text('${session['topic'] ?? ''} · ${session['createdAt'] ?? ''}'),
              onTap: () => showDialog<void>(context: context, builder: (_) =>
                AlertDialog(
                  title: Text((session['type'] ?? 'Session').toString()),
                  content: SingleChildScrollView(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SelectableText((session['summary'] ?? '').toString()),
                      const SizedBox(height: 12),
                      for (final turn in (session['transcript'] as List? ?? const []))
                        if (turn is Map)
                          Padding(padding: const EdgeInsets.only(bottom: 8),
                            child: Text('${turn['role']}: ${turn['content']}')),
                    ]),
                  ),
                  actions: [TextButton(onPressed: () => Navigator.pop(context),
                    child: const Text('Close'))],
                )),
            ),
        ])),
  ]);

  Widget _accountTab() {
    final user = NirvoAuthService.instance.currentUser;
    return ListView(padding: const EdgeInsets.all(16), children: [
      _card('Original NIRVO Account & Profile',
        'Uses your existing NIRVO login and Supabase history. Existing account data is not migrated or overwritten.',
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (user != null) ...[
            Text('Signed in as ${user.email ?? 'NIRVO account'}'),
            const SizedBox(height: 10),
            TextField(controller: _displayName,
              decoration: const InputDecoration(labelText: 'First name', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: _lastName,
              decoration: const InputDecoration(labelText: 'Last name', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: _nativeLanguage,
              decoration: const InputDecoration(labelText: 'Native language', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            _drop('Current CEFR level', _currentLevel, ['A1','A2','B1','B2','C1','C2'],
              (v) => setState(() => _currentLevel = v!)),
            const SizedBox(height: 10),
            _drop('Target CEFR level', _targetLevel, ['A1','A2','B1','B2','C1','C2'],
              (v) => setState(() => _targetLevel = v!)),
            const SizedBox(height: 10),
            TextField(controller: _purpose,
              decoration: const InputDecoration(labelText: 'Learning purpose', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            _drop('Daily goal (minutes)', _dailyMinutes, ['10','15','20','30','45','60'],
              (v) => setState(() => _dailyMinutes = v!)),
            const SizedBox(height: 10),
            _drop('Weekly learning days', _weeklyDays, ['1','2','3','4','5','6','7'],
              (v) => setState(() => _weeklyDays = v!)),
            const SizedBox(height: 10),
            _drop('Weekly sessions', _weeklySessions, ['1','2','3','4','5','6','7'],
              (v) => setState(() => _weeklySessions = v!)),
            const SizedBox(height: 10),
            _drop('Speaking voice', _accent, ['American','British'],
              (v) => setState(() => _accent = v!)),
            const SizedBox(height: 10),
            _drop('Feedback style', _profileFeedback, ['Brief','Balanced','Detailed'],
              (v) => setState(() => _profileFeedback = v!)),
            const SizedBox(height: 10),
            const Text('Focus areas'),
            Wrap(spacing: 6, children: [
              for (final area in ['Speaking','Grammar','Vocabulary','Fluency','Pronunciation','Confidence'])
                FilterChip(label: Text(area), selected: _profileFocus.contains(area),
                  onSelected: (selected) => setState(() {
                    selected ? _profileFocus.add(area) : _profileFocus.remove(area);
                  })),
            ]),
            const SizedBox(height: 10),
            FilledButton(onPressed: _saveNirvoProfile,
              child: const Text('Save NIRVO profile & preferences')),
            OutlinedButton.icon(
              onPressed: () async {
                await NirvoAuthService.instance.signOut();
                if (mounted) {
                  setState(() => _status = 'NIRVO signed out. Saved local history is preserved.');
                  await _restore();
                }
              },
              icon: const Icon(Icons.logout), label: const Text('Sign out of NIRVO')),
          ] else ...[
            TextField(controller: _displayName,
              decoration: const InputDecoration(labelText: 'First name (for new account)', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: _email, keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            TextField(controller: _password, obscureText: true,
              decoration: const InputDecoration(labelText: 'Password', border: OutlineInputBorder())),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              FilledButton(onPressed: () => _signIn(create: false), child: const Text('Sign in')),
              OutlinedButton(onPressed: () => _signIn(create: true), child: const Text('Create account')),
              TextButton(onPressed: _resetPassword, child: const Text('Forgot password?')),
            ]),
          ],
          const SizedBox(height: 12),
          Text(_status, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ])),
      _card('NIR Intelligence Cloud Sync',
        _signedIn
          ? 'Your NIRVO learning records can also sync to your signed-in NIR Intelligence account in isolated collections.'
          : 'Sign in to NIR Intelligence from its Profile section to enable a second, isolated cloud backup.',
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_signedIn ? 'NIR Intelligence account connected.' : 'NIR Intelligence account not connected.'),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: !_signedIn || _syncing ? null : _syncNow,
            icon: _syncing
              ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.sync),
            label: const Text('Sync NIRVO learning data')),
        ])),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final dark = base.brightness == Brightness.dark;
    final accent = base.colorScheme.primary;
    final blush = base.colorScheme.secondary;
    final scheme = base.colorScheme.copyWith(
      primary: accent,
      secondary: blush,
    );
    if (!_authReady) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_nirvoSignedIn) {
      return Theme(
        data: base.copyWith(colorScheme: scheme),
        child: ShellScaffold(
          title: 'NIRVO | Speaking Intelligence',
          body: ModuleLoginGate(
            module: 'NIRVO',
            description: 'Sign in with your original NIRVO account to enter the speaking workspace.',
            onSignIn: (email, password) => NirvoAuthService.instance.signIn(email, password),
            onSignUp: (email, password, name) async {
              await NirvoAuthService.instance.signUp(email, password, firstName: name);
              if (NirvoAuthService.instance.currentUser == null) {
                throw Exception('Check your email to confirm your NIRVO account, then sign in.');
              }
            },
            onResetPassword: (email) => NirvoAuthService.instance.resetPassword(email),
            onAuthenticated: () { _restore(); if (mounted) setState(() {}); },
          ),
        ),
      );
    }
    final tabBody = switch (_tab) {
      _NirvoTab.chat => _chatTab(),
      _NirvoTab.practice => _practiceTab(),
      _NirvoTab.ielts => _ieltsTab(),
      _NirvoTab.learning => _learningTab(),
      _NirvoTab.progress => _progressTab(),
      _NirvoTab.account => _accountTab(),
    };
    return Theme(
      data: base.copyWith(
        colorScheme: scheme,
        cardTheme: CardThemeData(
          elevation: 0,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: scheme.outlineVariant),
          ),
        ),
        inputDecorationTheme: base.inputDecorationTheme.copyWith(
          filled: true,
          fillColor: scheme.surfaceContainerHighest.withOpacity(.48),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: BorderSide(color: scheme.outlineVariant),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: BorderSide(color: scheme.outlineVariant),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(13),
            borderSide: BorderSide(color: accent, width: 1.5),
          ),
        ),
      ),
      child: _immersive
        ? Scaffold(
            appBar: AppBar(
              leading: IconButton(
                tooltip: 'Exit focus mode',
                icon: const Icon(Icons.close_fullscreen_rounded),
                onPressed: () => setState(() => _immersive = false),
              ),
              title: Text('NIRVO · ${_tabLabel(_tab)}', overflow: TextOverflow.ellipsis),
              actions: [
                PopupMenuButton<_NirvoTab>(
                  tooltip: 'Switch section',
                  icon: const Icon(Icons.swap_horiz_rounded),
                  onSelected: (t) => setState(() => _tab = t),
                  itemBuilder: (_) => [
                    for (final t in _NirvoTab.values)
                      PopupMenuItem(
                        value: t,
                        child: Row(children: [
                          Icon(_tabIcon(t), size: 18),
                          const SizedBox(width: 10),
                          Flexible(child: Text(_tabLabel(t))),
                        ]),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: TextButton.icon(
                    onPressed: () => setState(() => _immersive = false),
                    icon: const Icon(Icons.fullscreen_exit_rounded),
                    label: const Text('Exit focus'),
                  ),
                ),
              ],
            ),
            body: SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: tabBody,
                ),
              ),
            ),
          )
        : ShellScaffold(
        title: 'NIRVO | Speaking Intelligence',
        body: SafeArea(
          child: Column(children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 4),
            child: _workspaceHeader(),
          ),
          _workspaceNavigation(),
          Expanded(child: tabBody),
        ]),
        ),
      ),
    );
  }
}
