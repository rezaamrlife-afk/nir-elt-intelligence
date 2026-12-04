import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/ext.dart';
import '../../core/l10n.dart';
import '../../core/widgets.dart';
import '../../data/modes.dart';
import '../shell/shell_scaffold.dart';
import 'cloud_account_card.dart';

const _skills = [
  ('Speaking', 'skSpeaking'),
  ('Listening', 'skListening'),
  ('Reading', 'skReading'),
  ('Writing', 'skWriting'),
  ('Grammar', 'skGrammar'),
  ('Vocabulary', 'skVocabulary'),
];

const _interests = [
  ('Travel', 'inTravel'),
  ('Business', 'inBusiness'),
  ('Academic', 'inAcademic'),
  ('Technology', 'inTech'),
  ('Culture', 'inCulture'),
  ('Exams', 'inExams'),
];

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _name;
  late final TextEditingController _goal;
  final Map<String, TextEditingController> _c = {};
  late final Map<String, String> _pf;
  late String _level;
  late String _role;
  late String _prefLang;
  late Set<String> _skillSet;
  late Set<String> _interestSet;
  late double _progress;
  late final AppState _app;

  Set<String> _csv(String? v) =>
      (v ?? '').split(',').where((e) => e.isNotEmpty).toSet();

  @override
  void initState() {
    super.initState();
    final app = context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
    _app = app;
    app.registerDirtyProbe(_isDirty);
    _pf = Map<String, String>.of(app.pf);
    _name = TextEditingController(text: app.profileName);
    _goal = TextEditingController(text: app.profileGoal);
    _level = app.profileLevel;
    _role = app.role;
    _prefLang = _pf['gLang'] ?? app.locale.languageCode;
    _skillSet = _csv(_pf['lSkills']);
    _interestSet = _csv(_pf['gInterests']);
    _progress = double.tryParse(_pf['lProgress'] ?? '') ?? 0;
  }

  @override
  void dispose() {
    _app.unregisterDirtyProbe(_isDirty);
    _name.dispose();
    _goal.dispose();
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// True when the form holds edits that are not saved yet (blocks automatic updates).
  bool _isDirty() {
    final a = _app;
    if (_name.text.trim() != a.profileName ||
        _goal.text.trim() != a.profileGoal ||
        _level != a.profileLevel ||
        _role != a.role) {
      return true;
    }
    for (final e in _c.entries) {
      if (e.value.text.trim() != (a.pf[e.key] ?? '')) return true;
    }
    bool differs(Set<String> x, Set<String> y) => x.length != y.length || !x.containsAll(y);
    if (differs(_skillSet, _csv(a.pf['lSkills'])) ||
        differs(_interestSet, _csv(a.pf['gInterests']))) {
      return true;
    }
    if (_progress.round() != (double.tryParse(a.pf['lProgress'] ?? '') ?? 0).round()) return true;
    return _prefLang != (a.pf['gLang'] ?? a.locale.languageCode);
  }

  TextEditingController _ctl(String key) =>
      _c.putIfAbsent(key, () => TextEditingController(text: _pf[key] ?? ''));

  InputDecoration _dec(String label, {String? hint}) => InputDecoration(
        labelText: label,
        hintText: hint,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: context.nir.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: context.cs.primary, width: 1.5),
        ),
      );

  Widget _field(String key, String labelKey,
      {String? hintKey, int lines = 1, TextInputType? type}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: _ctl(key),
        minLines: lines,
        maxLines: lines == 1 ? 1 : lines + 2,
        keyboardType: type,
        decoration: _dec(context.t(labelKey), hint: hintKey == null ? null : context.t(hintKey)),
      ),
    );
  }

  void _save(AppState app) {
    app.saveProfile(name: _name.text, level: _level, goal: _goal.text);
    app.saveRoleProfile(_role, {
      for (final e in _c.entries) e.key: e.value.text.trim(),
      'lSkills': _skillSet.join(','),
      'gInterests': _interestSet.join(','),
      'lProgress': _progress.round().toString(),
      'gLang': _prefLang,
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(context.t('saved')),
        duration: const Duration(seconds: 1),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final nir = context.nir;
    final initial = (_name.text.isEmpty ? 'N' : _name.text[0]).toUpperCase();
    final roleKey = switch (_role) {
      'teacher' => 'roleTeacher',
      'learner' => 'roleLearner',
      _ => 'roleGeneral',
    };

    return ShellScaffold(
      title: context.t('nav_profile'),
      body: Centered(
        maxWidth: 600,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            const CloudAccountCard(),
            // ---- header -------------------------------------------------
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [context.cs.primary.withAlpha(40), nir.surface],
                ),
                border: Border.all(color: nir.border),
                borderRadius: BorderRadius.circular(22),
                boxShadow: [
                  BoxShadow(
                    color: context.cs.primary.withAlpha(20),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: context.cs.primary.withAlpha(60),
                    child: Text(initial,
                        style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                            color: context.cs.primary)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _name.text.isEmpty ? context.t('nav_profile') : _name.text,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: context.cs.primary.withAlpha(28),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(context.t(roleKey),
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: context.cs.primary)),
                        ),
                      ],
                    ),
                  ),
                  _Stat(label: context.t('statChats'), value: app.chats.length),
                  const SizedBox(width: 8),
                  _Stat(label: context.t('statMsgs'), value: app.messageCount),
                ],
              ),
            ),

            // ---- role selector -----------------------------------------
            SectionLabel(context.t('role')),
            Row(
              children: [
                for (final r in <(String, IconData, String)>[
                  ('teacher', Icons.school_outlined, 'roleTeacher'),
                  ('learner', Icons.menu_book_outlined, 'roleLearner'),
                  ('general', Icons.person_outline_rounded, 'roleGeneral'),
                ])
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: _RoleTile(
                        icon: r.$2,
                        label: context.t(r.$3),
                        selected: _role == r.$1,
                        onTap: () => setState(() => _role = r.$1),
                      ),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
              child: Text(
                context.t(switch (_role) {
                  'teacher' => 'roleTeacherD',
                  'learner' => 'roleLearnerD',
                  _ => 'roleGeneralD',
                }),
                style: TextStyle(fontSize: 12.5, color: nir.secondaryText),
              ),
            ),

            // ---- personal ----------------------------------------------
            SectionLabel(context.t('secPersonal')),
            _Card(children: [
              TextField(
                controller: _name,
                onChanged: (_) => setState(() {}),
                decoration: _dec(context.t('profileName')),
              ),
            ]),

            // ---- role details ------------------------------------------
            SectionLabel(context.t('secRole')),
            _Card(children: [
              if (_role == 'teacher') ...[
                _field('tSpec', 'tSpec', hintKey: 'tSpecH'),
                _field('tQual', 'tQual', hintKey: 'tQualH', lines: 2),
                _field('tExp', 'tExp', type: TextInputType.number),
                _field('tLangs', 'tLangs'),
                _field('tInst', 'tInst'),
                _field('tPro', 'tPro', lines: 3),
              ],
              if (_role == 'learner') ...[
                _Label(context.t('cefrLevel')),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final l in kLevels)
                      ChoiceChip(
                        label: Text(l),
                        selected: _level == l,
                        onSelected: (_) => setState(() => _level = l),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                _field('lTarget', 'lTarget'),
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: TextField(
                    controller: _goal,
                    minLines: 2,
                    maxLines: 4,
                    decoration: _dec(context.t('goal')),
                  ),
                ),
                _Label(context.t('lSkills')),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final s in _skills)
                      FilterChip(
                        label: Text(context.t(s.$2)),
                        selected: _skillSet.contains(s.$1),
                        onSelected: (v) => setState(
                            () => v ? _skillSet.add(s.$1) : _skillSet.remove(s.$1)),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: _Label(context.t('lProgress'))),
                    Text('${_progress.round()}%',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, color: context.cs.primary)),
                  ],
                ),
                Slider(
                  value: _progress,
                  min: 0,
                  max: 100,
                  divisions: 20,
                  onChanged: (v) => setState(() => _progress = v),
                ),
              ],
              if (_role == 'general') ...[
                _field('gEmail', 'gEmail', type: TextInputType.emailAddress),
                _field('gCountry', 'gCountry'),
                _Label(context.t('gLang')),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final e in L.nativeNames.entries)
                      ChoiceChip(
                        label: Text(e.value),
                        selected: _prefLang == e.key,
                        onSelected: (_) => setState(() => _prefLang = e.key),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                _Label(context.t('gInterests')),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final s in _interests)
                      FilterChip(
                        label: Text(context.t(s.$2)),
                        selected: _interestSet.contains(s.$1),
                        onSelected: (v) => setState(
                            () => v ? _interestSet.add(s.$1) : _interestSet.remove(s.$1)),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.tune_rounded),
                  title: Text(context.t('gPrefs')),
                  subtitle: Text(context.t('gPrefsD')),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => app.setSection(Section.settings),
                ),
              ],
            ]),

            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => _save(app),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(context.t('save')),
            ),
            const SizedBox(height: 14),
            Text(context.t('localOnly'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: nir.secondaryText)),
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.nir.surface,
        border: Border.all(color: context.nir.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: TextStyle(
                fontSize: 13, fontWeight: FontWeight.w600, color: context.nir.secondaryText)),
      );
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$value', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          Text(label, style: TextStyle(fontSize: 11, color: context.nir.secondaryText)),
        ],
      );
}

class _RoleTile extends StatelessWidget {
  const _RoleTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.cs.primary;
    return Material(
      color: selected ? accent.withAlpha(30) : context.nir.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: selected ? accent : context.nir.border, width: selected ? 1.5 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          child: Column(
            children: [
              Icon(icon, color: selected ? accent : context.nir.secondaryText),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? accent : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
