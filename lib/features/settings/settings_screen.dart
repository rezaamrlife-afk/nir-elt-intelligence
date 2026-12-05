import 'package:flutter/material.dart';

import '../../core/ext.dart';
import '../../core/l10n.dart';
import '../../core/widgets.dart';
import '../../core/design_system/colors/semantic_palette.dart';
import '../shell/shell_scaffold.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _confirm(BuildContext context, String messageKey, VoidCallback onYes) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(ctx.t(messageKey)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.t('cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.t('delete'))),
        ],
      ),
    );
    if (ok == true) onYes();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final nir = context.nir;
    final code = app.locale.languageCode;
    final rtl = Directionality.of(context) == TextDirection.rtl;

    return ShellScaffold(
      title: context.t('nav_settings'),
      body: Centered(
        maxWidth: 640,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 40),
          children: [
            // ---- appearance -------------------------------------------
            SectionLabel(context.t('appearance')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: ThemeMode.dark,
                    icon: const Icon(Icons.dark_mode_outlined),
                    label: Text(context.t('dark')),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    icon: const Icon(Icons.light_mode_outlined),
                    label: Text(context.t('light')),
                  ),
                  ButtonSegment(
                    value: ThemeMode.system,
                    icon: const Icon(Icons.brightness_auto_outlined),
                    label: Text(context.t('system')),
                  ),
                ],
                selected: {app.themeMode},
                onSelectionChanged: (s) => app.setTheme(s.first),
              ),
            ),

            // ---- language + direction ---------------------------------
            SectionLabel(context.t('language')),
            _Group(children: [
              for (final e in L.nativeNames.entries)
                ListTile(
                  title: Text(e.value),
                  trailing: code == e.key
                      ? Icon(Icons.check_rounded, color: context.cs.primary)
                      : null,
                  onTap: () => app.setLocale(e.key),
                ),
              ListTile(
                leading: const Icon(Icons.format_textdirection_l_to_r_rounded),
                title: Text(context.t('sDir')),
                subtitle: Text(context.t('sDirNote')),
                trailing: Text(context.t(rtl ? 'dirRtl' : 'dirLtr'),
                    style: TextStyle(color: nir.secondaryText, fontSize: 13)),
              ),
            ]),

            // ---- notifications ----------------------------------------
            SectionLabel(context.t('sNotif')),
            _Group(children: [
              _Switch(context.t('nPush'), app.pref('nPush', def: true), (v) => app.setPref('nPush', v ? '1' : '0')),
              _Switch(context.t('nReminders'), app.pref('nReminders'), (v) => app.setPref('nReminders', v ? '1' : '0')),
              _Switch(context.t('nTips'), app.pref('nTips', def: true), (v) => app.setPref('nTips', v ? '1' : '0')),
            ]),
            _Note(context.t('nNote')),

            // ---- AI preferences ---------------------------------------
            SectionLabel(context.t('aiPrefs')),
            _Group(children: [
              _Segments(
                title: context.t('aiDepth'),
                value: app.prefs['aiDepth'] ?? 'balanced',
                options: {
                  'concise': context.t('dConcise'),
                  'balanced': context.t('dBalanced'),
                  'detailed': context.t('dDetailed'),
                },
                onChanged: (v) => app.setPref('aiDepth', v),
              ),
              _Segments(
                title: context.t('aiLang'),
                value: app.prefs['aiLang'] ?? 'en',
                options: {'en': context.t('lEnglish'), 'ui': context.t('lUi')},
                onChanged: (v) => app.setPref('aiLang', v),
              ),
              _Segments(
                title: context.t('aiCorr'),
                value: app.prefs['aiCorr'] ?? 'end',
                options: {
                  'instant': context.t('cInstant'),
                  'end': context.t('cEnd'),
                  'off': context.t('cOff'),
                },
                onChanged: (v) => app.setPref('aiCorr', v),
              ),
            ]),
            _Note(context.t('aiPrefNote')),

            // ---- accessibility ----------------------------------------
            SectionLabel(context.t('sAccess')),
            _Group(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(context.t('aText'),
                          style: const TextStyle(fontWeight: FontWeight.w500)),
                    ),
                    Text('${(app.textScale * 100).round()}%',
                        style: TextStyle(color: nir.secondaryText, fontSize: 13)),
                  ],
                ),
              ),
              Slider(
                value: app.textScale,
                min: 0.85,
                max: 1.4,
                divisions: 11,
                onChanged: (v) => app.setPref('textScale', v.toStringAsFixed(2)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(context.t('aSample'),
                    style: TextStyle(color: nir.secondaryText)),
              ),
              _Switch(context.t('aBold'), app.boldText, (v) => app.setPref('bold', v ? '1' : '0')),
            ]),

            // ---- privacy & security -----------------------------------
            SectionLabel(context.t('sPriv')),
            _Group(children: [
              _Switch(
                context.t('pvHistory'),
                app.saveHistory,
                (v) => app.setPref('saveHistory', v ? '1' : '0'),
                subtitle: context.t('pvHistoryD'),
              ),
              ListTile(
                leading: const Icon(Icons.delete_sweep_outlined),
                title: Text(context.t('clearHistory')),
                onTap: () => _confirm(context, 'confirmClear', app.clearHistory),
              ),
              ListTile(
                leading: const Icon(Icons.restore_rounded),
                title: Text(context.t('restoreSamples')),
                onTap: app.restoreSamples,
              ),
            ]),
            _Note(context.t('pvLocal')),

            // ---- account ----------------------------------------------
            SectionLabel(context.t('sAccount')),
            _Group(children: [
              ListTile(
                leading: const Icon(Icons.lock_outline_rounded),
                title: Text(context.t('authTitle')),
                subtitle: Text(context.t('authNote')),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showDialog<void>(
                  context: context,
                  builder: (dialogContext) => const _AccountAccessPreview(),
                ),
              ),
              ListTile(
                leading: Icon(Icons.person_remove_outlined, color: context.cs.error),
                title: Text(context.t('accDelete'), style: TextStyle(color: context.cs.error)),
                onTap: () => _confirm(context, 'accDeleteQ', app.resetProfileAndData),
              ),
            ]),

            // ---- AI connection ----------------------------------------
            SectionLabel(context.t('aiConnection')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: nir.surface,
                  border: Border.all(color: nir.border),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: app.ai.isLive ? NirSemanticPalette.success(Theme.of(context).brightness) : nir.secondaryText,
                            boxShadow: app.ai.isLive
                                ? [BoxShadow(color: NirSemanticPalette.success(Theme.of(context).brightness).withAlpha(90), blurRadius: 8)]
                                : null,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(context.t('aiStatus'),
                            style: const TextStyle(fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(context.t('aiStatusDesc'),
                        style: TextStyle(fontSize: 13, height: 1.45, color: nir.secondaryText)),
                  ],
                ),
              ),
            ),

            // ---- about --------------------------------------------------
            SectionLabel(context.t('about')),
            ListTile(
              title: const Text('NIR Intelligence'),
              subtitle: Text('${context.t('version')} 0.1.0 · prototype'),
              leading: const LogoMark(size: 34),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountAccessPreview extends StatefulWidget {
  const _AccountAccessPreview();

  @override
  State<_AccountAccessPreview> createState() => _AccountAccessPreviewState();
}

class _AccountAccessPreviewState extends State<_AccountAccessPreview> {
  bool _create = false;
  bool _forgot = false;
  bool _showPassword = false;
  bool _showConfirmPassword = false;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final title = context.t('authTitle');
    return AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 'signin', label: Text(context.t('authSignIn'))),
                ButtonSegment(value: 'create', label: Text(context.t('authCreate'))),
              ],
              selected: {_create ? 'create' : 'signin'},
              onSelectionChanged: (s) => setState(() {
                _create = s.first == 'create';
                _forgot = false;
              }),
            ),
            if (_create) ...[
              const SizedBox(height: 14),
              TextField(decoration: InputDecoration(labelText: context.t('authName'))),
            ],
            const SizedBox(height: 12),
            TextField(
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(labelText: context.t('authEmail')),
            ),
            if (!_forgot) ...[
              const SizedBox(height: 12),
              TextField(
                obscureText: !_showPassword,
                decoration: InputDecoration(
                  labelText: context.t('authPassword'),
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => _showPassword = !_showPassword),
                    icon: Icon(_showPassword ? Icons.visibility_off : Icons.visibility),
                  ),
                ),
              ),
            ],
            if (_create) ...[
              const SizedBox(height: 12),
              TextField(
                obscureText: !_showConfirmPassword,
                decoration: InputDecoration(labelText: context.t('authConfirm'), suffixIcon: IconButton(
                  tooltip: _showConfirmPassword ? 'Hide password' : 'Show password',
                  onPressed: () => setState(() => _showConfirmPassword = !_showConfirmPassword),
                  icon: Icon(_showConfirmPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                )),
              ),
            ],
            if (!_create && !_forgot)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: () => setState(() => _forgot = true),
                  child: Text(context.t('authForgot')),
                ),
              ),
            if (_forgot)
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  onPressed: () => setState(() => _forgot = false),
                  child: Text(context.t('authBack')),
                ),
              ),
            const SizedBox(height: 8),
            Text(
              context.t('authNote'),
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12, height: 1.4),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: null,
              icon: const Icon(Icons.link_off_rounded),
              label: Text(context.t('authDisabled')),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.t('cancel')),
        ),
      ],
    );
  }
}

/// Rounded surface that keeps ink splashes visible.
class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final nir = context.nir;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: context.cs.primary.withAlpha(14),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: nir.surface,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: nir.border),
          ),
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) Divider(height: 1, color: nir.border),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        child: Text(text,
            style: TextStyle(fontSize: 12, height: 1.4, color: context.nir.secondaryText)),
      );
}

class _Switch extends StatelessWidget {
  const _Switch(this.title, this.value, this.onChanged, {this.subtitle});
  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
        title: Text(title),
        subtitle: subtitle == null ? null : Text(subtitle!),
        value: value,
        onChanged: onChanged,
      );
}

class _Segments extends StatelessWidget {
  const _Segments({
    required this.title,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String title;
  final String value;
  final Map<String, String> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: [
                for (final e in options.entries)
                  ButtonSegment(
                    value: e.key,
                    label: Text(e.value, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
              ],
              selected: {value},
              onSelectionChanged: (s) => onChanged(s.first),
            ),
          ),
        ],
      ),
    );
  }
}
