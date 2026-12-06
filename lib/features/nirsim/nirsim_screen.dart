import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/ext.dart';
import '../../core/nir_toast.dart';
import '../../core/nir_module_header.dart';
import '../../data/modes.dart';
import '../../services/nir_sim_api_service.dart';
import '../shell/shell_scaffold.dart';

enum _SimPhase { setup, scenario, classroom, report }

class NirSimScreen extends StatefulWidget {
  const NirSimScreen({super.key});

  @override
  State<NirSimScreen> createState() => _NirSimScreenState();
}

class _NirSimScreenState extends State<NirSimScreen> {
  static const _storageKey = 'nir_sim_sessions_v1';
  static const _levels = ['A1', 'A2', 'B1', 'B2', 'C1'];
  static const _profiles = [
    'Shy Teen',
    'Curious Adult',
    'Struggling Learner',
    'Advanced Pro',
    'Distracted Learner',
    'Custom learner',
  ];
  static const _stages = ['Introduction', 'Presentation', 'Practice', 'Wrap-up'];

  final _topic = TextEditingController(text: 'Present perfect vs past simple');
  final _customProfile = TextEditingController();
  final _teacherInput = TextEditingController();
  final _scroll = ScrollController();

  String _level = 'B1';
  String _profile = 'Curious Adult';
  _SimPhase _phase = _SimPhase.setup;
  String _scenario = '';
  String _report = '';
  int _stage = 0;
  bool _busy = false;
  List<String> _goals = [];
  final List<Map<String, String>> _turns = [];
  List<Map<String, dynamic>> _sessions = [];

  @override
  void initState() {
    super.initState();
    _loadSessions();
  }

  @override
  void dispose() {
    _topic.dispose();
    _customProfile.dispose();
    _teacherInput.dispose();
    _scroll.dispose();
    _api.dispose();
    super.dispose();
  }

  Future<void> _loadSessions() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null) return;
    try {
      final decoded = jsonDecode(raw) as List;
      if (mounted) {
        setState(() => _sessions = decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList());
      }
    } catch (_) {
      // Keep the simulator usable if an older or partial local record exists.
    }
  }

  Future<void> _persistSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(_sessions.take(50).toList()));
  }

  String get _studentProfile =>
      _profile == 'Custom learner' && _customProfile.text.trim().isNotEmpty
          ? _customProfile.text.trim()
          : _profile;

  final NirSimApiService _api = NirSimApiService();

  Future<String> _ask(String prompt, {List<Map<String, String>>? history}) {
    return _api.send(
      prompt: prompt,
      cefrLevel: _level,
      learnerProfile: _studentProfile,
      history: history ?? const [],
    );
  }

  Future<void> _startSimulation() async {
    if (_topic.text.trim().isEmpty || _busy) return;
    setState(() => _busy = true);
    try {
      final result = await _ask('''
You are the NIR SIM classroom-simulation engine for ELT professionals.
Create a realistic, teachable ELT lesson scenario for: ${_topic.text.trim()}. Include class context, prior knowledge, learner need, target-language meaning/form/use, likely misconceptions, and practical teaching challenge.
Learner CEFR level: $_level. AI student profile: $_studentProfile.
Return concise, clearly labelled sections:
SCENARIO: (class context, learner needs, what is happening now)
STUDENT PROFILE: describe observable, consistent behaviour for this learner profile; include strengths, support needs and a realistic challenge without stereotyping.
TEACHING GOALS: exactly five numbered, observable and assessable learner outcomes. Each must state learner behaviour and a success criterion.
Do not start role-play. Output in English. Keep the scenario and goals coherent with CEFR ${_level} and the learner profile; do not invent learner history.
''');
      final marker = result.toUpperCase().indexOf('TEACHING GOALS:');
      final goalText = marker >= 0 ? result.substring(marker + 'TEACHING GOALS:'.length) : '';
      final parsed = RegExp(r'(?:^|\n)\s*[1-5][.)]\s*(.+)')
          .allMatches(goalText)
          .map((m) => m.group(1)!.trim())
          .take(5)
          .toList();
      if (mounted) setState(() {
        _scenario = result;
        _goals = parsed;
        _phase = _SimPhase.scenario;
        _turns.clear();
        _stage = 0;
        _report = '';
      });
    } catch (e) {
      if (mounted) NirToast.show(context, e.toString(), type: NirToastType.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _beginClassroom() async {
    if (_busy) return;
    setState(() {
      _phase = _SimPhase.classroom;
      _busy = true;
    });
    try {
      final first = await _ask('''
Begin the live classroom simulation. You are the student described in this scenario:
$_scenario
The teacher is beginning the Introduction stage. Respond as the student with one natural, level-appropriate opening reaction or question. Stay in character. Do not coach the teacher or explain the simulation.
''');
      if (mounted) setState(() => _turns.add({'role': 'student', 'stage': _stages[0], 'text': first}));
    } catch (e) {
      if (mounted) NirToast.show(context, e.toString(), type: NirToastType.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendTeacherTurn() async {
    final text = _teacherInput.text.trim();
    if (text.isEmpty || _busy) return;
    _teacherInput.clear();
    setState(() {
      _turns.add({'role': 'teacher', 'stage': _stages[_stage], 'text': text});
      _busy = true;
    });
    try {
      final response = await _ask('''
Continue the classroom role-play. You are the AI student, not the teacher.
Scenario and learner profile:
$_scenario
Current lesson stage: ${_stages[_stage]}.
Teaching goals:
${_goals.asMap().entries.map((e) => '${e.key + 1}. ${e.value}').join('\n')}
Respond only as the same student to the latest teacher move. Match CEFR $_level and $_studentProfile. Maintain continuity, use selective plausible errors, and show improvement when effective teaching supports it. Do not make every answer wrong. Do not give the teacher feedback or reveal evaluation criteria. Follow the current stage: Introduction—share prior knowledge and build rapport; Presentation—notice meaning/form/use; Practice—attempt target language and respond to feedback; Wrap-up—summarise learning and remaining uncertainty. Reply in 1–3 natural sentences.
Teacher's latest message: $text
''', history: _turns.take(_turns.length - 1).toList());
      if (mounted) setState(() => _turns.add({'role': 'student', 'stage': _stages[_stage], 'text': response}));
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(_scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
        }
      });
    } catch (e) {
      if (mounted) setState(() => _turns.removeLast());
      if (mounted) NirToast.show(context, e.toString(), type: NirToastType.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  int _words(String value) =>
      RegExp(r"\b[\w’'-]+\b").allMatches(value).length;

  int get _teacherWords => _turns
      .where((t) => t['role'] == 'teacher')
      .fold(0, (n, t) => n + _words(t['text'] ?? ''));
  int get _studentWords => _turns
      .where((t) => t['role'] == 'student')
      .fold(0, (n, t) => n + _words(t['text'] ?? ''));
  int get _exchangeCount => _turns.where((t) => t['role'] == 'teacher').length;
  Map<String, int> get _stageTurnCounts => {
        for (final stage in _stages)
          stage: _turns.where((t) => t['role'] == 'teacher' && t['stage'] == stage).length,
      };
  bool get _allStagesPractised => _stageTurnCounts.values.every((count) => count >= 2);
  int get _teacherTalkPercent {
    final total = _teacherWords + _studentWords;
    return total == 0 ? 0 : (_teacherWords * 100 / total).round();
  }

  Future<void> _finishLesson() async {
    if (_busy || !_allStagesPractised) return;
    setState(() => _busy = true);
    final transcript = _turns
        .map((t) => '[${t['stage'] ?? 'Stage not recorded'}] ${t['role'] == 'teacher' ? 'TEACHER' : 'STUDENT'}: ${t['text']}')
        .join('\n');
    try {
      final result = await _ask('''
You are an independent, rigorous ELT teacher educator. Evaluate ONLY transcript evidence. The learner is AI-simulated; never treat generated responses as proof of real-world learning.
Scenario: $_scenario
CEFR level: $_level
Teaching goals:
${_goals.asMap().entries.map((e) => '${e.key + 1}. ${e.value}').join('\n')}
Measured text metrics: teacher words = $_teacherWords; student words = $_studentWords; teacher word share = $_teacherTalkPercent%; teacher turns = $_exchangeCount. This is a text-based proxy, not elapsed audio speaking time.
Use this fixed weighted rubric (rate each 0–4; weighted points = weight × rating ÷ 4): lesson aims/target language/CEFR 15; staging/instructions/modelling 15; interaction/elicitation 15; CCQs/ICQs/diagnosis 15; feedback/error correction/self-correction 15; engagement/rapport/responsiveness 10; learning evidence/goal alignment 15. Sum weighted points and round to an integer. Not evidenced is unobserved, not proof of incompetence. If evidence is insufficient, label the score provisional.\nWrite a report with these headings:
1. Overall teaching evaluation (score out of 100, with a short justification)
2. Teacher talk balance (use the supplied word-share proxy; explicitly state that elapsed audio speaking time was not measured)
3. Strengths (cite concrete teacher utterances)
4. Areas for development (cite concrete evidence)
5. Pedagogical dimensions: interaction quality, elicitation, CCQs, error correction, engagement, classroom management and CEFR alignment. Mark dimensions as observed, partly observed or not evidenced; never assume an unobserved action occurred.
6. Student response and learning evidence
7. Three practical next steps
8. Suggested next lesson
For every judgement, cite exact teacher utterances or mark not evidenced. Distinguish participation from demonstrated understanding and transfer. State that word share is not speaking-time share and that elapsed audio time was not measured. Be candid; never invent events, quotations, scores or learner progress.
TRANSCRIPT:
$transcript
''');
      final session = <String, dynamic>{
        'id': DateTime.now().microsecondsSinceEpoch.toString(),
        'topic': _topic.text.trim(),
        'level': _level,
        'profile': _studentProfile,
        'date': DateTime.now().toIso8601String(),
        'teacherTalk': _teacherTalkPercent,
        'exchanges': _exchangeCount,
        'report': result,
        'transcript': List<Map<String, String>>.from(_turns),
      };
      if (mounted) setState(() {
        _report = result;
        _sessions.insert(0, session);
        _phase = _SimPhase.report;
      });
      if (mounted) await _persistSession();
    } catch (e) {
      if (mounted) NirToast.show(context, e.toString(), type: NirToastType.error);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _reset() {
    setState(() {
      _phase = _SimPhase.setup;
      _scenario = '';
      _report = '';
      _goals = [];
      _turns.clear();
      _stage = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final mode = modeById('sim');
    return ShellScaffold(
      title: 'NIR SIM',
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
            children: [
              _header(mode.color),
              const SizedBox(height: 18),
              if (_phase == _SimPhase.setup) _setup(),
              if (_phase == _SimPhase.scenario) _scenarioView(),
              if (_phase == _SimPhase.classroom) _classroom(),
              if (_phase == _SimPhase.report) _reportView(),
              if (_sessions.isNotEmpty && _phase == _SimPhase.setup) ...[
                const SizedBox(height: 24),
                _history(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _header(Color accent) {
    return NirModuleHeader(
      title: 'NIR SIM',
      subtitle: 'AI Teaching Simulator · Practise teaching, reflect on evidence, and develop your classroom skills.',
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: accent.withAlpha(22),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Icon(Icons.theater_comedy_rounded, color: accent, size: 25),
      ),
      statusLabel: _busy ? 'WORKING' : 'TEACHER DEVELOPMENT',
      statusDetail: _busy ? 'AI simulation in progress' : 'CEFR A1–C1 · No separate sign-in',
    );
  }

  Widget _panel({required Widget child}) => Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: child,
        ),
      );

  Widget _setup() => _panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Configure your teaching simulation',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            TextField(
              controller: _topic,
              decoration: const InputDecoration(
                labelText: 'Lesson topic',
                hintText: 'e.g. Present perfect, giving directions, conditionals',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              value: _level,
              decoration: const InputDecoration(labelText: 'Learner CEFR level', border: OutlineInputBorder()),
              items: _levels.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: _busy ? null : (v) => setState(() => _level = v ?? _level),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              value: _profile,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'AI student profile', border: OutlineInputBorder()),
              items: _profiles.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: _busy ? null : (v) => setState(() => _profile = v ?? _profile),
            ),
            if (_profile == 'Custom learner') ...[
              const SizedBox(height: 12),
              TextField(
                controller: _customProfile,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Describe your learner',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _busy ? null : _startSimulation,
              icon: const Icon(Icons.auto_awesome_rounded),
              label: const Text('Generate teaching scenario'),
            ),
            const SizedBox(height: 8),
            Text('Free to use · No separate NIR SIM sign-in required',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ],
        ),
      );

  Widget _scenarioView() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Your teaching scenario',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                SelectableText(_scenario),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Five teaching goals',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                const SizedBox(height: 10),
                if (_goals.isEmpty)
                  const Text('The scenario response did not provide a numbered goal list. Use the goals in the scenario above.')
                else
                  for (var i = 0; i < _goals.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(radius: 12, child: Text('${i + 1}', style: const TextStyle(fontSize: 11))),
                          const SizedBox(width: 10),
                          Expanded(child: Text(_goals[i])),
                        ],
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _busy ? null : _beginClassroom,
            icon: const Icon(Icons.play_arrow_rounded),
            label: const Text('Enter live classroom'),
          ),
          TextButton(onPressed: _busy ? null : _reset, child: const Text('Change simulation')),
        ],
      );

  Widget _classroom() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Lesson stages', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var i = 0; i < _stages.length; i++)
                      ChoiceChip(
                        label: Text(_stages[i]),
                        selected: _stage == i,
                        onSelected: _busy ? null : (_) => setState(() => _stage = i),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text('Teacher word share: $_teacherTalkPercent% (text proxy) · Turns: $_exchangeCount',
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
                const SizedBox(height: 5),
                Text(_stages.map((stage) => stage + ': ' + (_stageTurnCounts[stage] ?? 0).toString() + '/2').join(' · '),
                    style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          _panel(
            child: SizedBox(
              height: 340,
              child: ListView.builder(
                controller: _scroll,
                itemCount: _turns.length,
                itemBuilder: (context, index) {
                  final turn = _turns[index];
                  final teacher = turn['role'] == 'teacher';
                  return Align(
                    alignment: teacher ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 680),
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: teacher
                            ? Theme.of(context).colorScheme.primaryContainer
                            : Theme.of(context).colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(teacher ? 'TEACHER' : 'AI STUDENT',
                              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800, letterSpacing: .7)),
                          const SizedBox(height: 4),
                          Text(turn['text'] ?? ''),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 10),
          _panel(
            child: Column(
              children: [
                TextField(
                  controller: _teacherInput,
                  minLines: 2,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    labelText: 'Your teacher response',
                    hintText: 'Explain, ask a question, check understanding or guide the activity…',
                    border: OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _sendTeacherTurn(),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: _busy || _stage == 0 ? null : () => setState(() => _stage--),
                      child: const Text('Previous stage'),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _busy || _stage == _stages.length - 1 ? null : () => setState(() => _stage++),
                        child: const Text('Next stage'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _busy ? null : _sendTeacherTurn,
                      child: const Icon(Icons.send_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: _busy || !_allStagesPractised ? null : _finishLesson,
                  icon: const Icon(Icons.assessment_outlined),
                  label: Text(_allStagesPractised ? 'Finish lesson & generate report' : 'Complete all four stages to generate report'),
                ),
              ],
            ),
          ),
        ],
      );

  Widget _reportView() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Teaching performance',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    _metric('Teacher word share', '$_teacherTalkPercent%'),
                    _metric('Teacher turns', '$_exchangeCount'),
                    _metric('Teacher words', '$_teacherWords'),
                    _metric('Student words', '$_studentWords'),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _panel(child: SelectableText(_report)),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _reset,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Start a new simulation'),
          ),
          TextButton(
            onPressed: () => setState(() => _phase = _SimPhase.setup),
            child: const Text('Back to NIR SIM home'),
          ),
        ],
      );

  Widget _metric(String label, String value) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            Text(label, style: const TextStyle(fontSize: 11)),
          ],
        ),
      );

  Widget _history() => _panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Recent simulations', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            Text('Saved on this device', style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            const SizedBox(height: 8),
            for (final session in _sessions.take(8))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.history_rounded),
                title: Text((session['topic'] ?? 'Teaching simulation').toString()),
                subtitle: Text('${session['level'] ?? ''} · ${session['profile'] ?? ''} · Word share ${session['teacherTalk'] ?? 0}%'),
                trailing: IconButton(
                  tooltip: 'View report',
                  icon: const Icon(Icons.open_in_new_rounded),
                  onPressed: () => setState(() {
                    _topic.text = (session['topic'] ?? '').toString();
                    _level = (session['level'] ?? 'B1').toString();
                    final savedProfile = (session['profile'] ?? 'Curious Adult').toString();
                    _profile = _profiles.contains(savedProfile) ? savedProfile : 'Custom learner';
                    _customProfile.text = _profile == 'Custom learner' ? savedProfile : '';
                    _turns
                      ..clear()
                      ..addAll((session['transcript'] as List? ?? const [])
                          .whereType<Map>()
                          .map((e) => Map<String, String>.from(e)));
                    _report = (session['report'] ?? '').toString();
                    _phase = _SimPhase.report;
                  }),
                ),
              ),
          ],
        ),
      );
}
