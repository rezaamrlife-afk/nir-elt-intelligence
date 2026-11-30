import 'package:flutter/material.dart';

import '../../core/ext.dart';
import '../../core/l10n.dart';
import '../../core/widgets.dart';
import '../shell/shell_scaffold.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmClear(BuildContext context) async {
    final app = context.app;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(ctx.t('confirmClear')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(ctx.t('cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(ctx.t('delete'))),
        ],
      ),
    );
    if (ok == true) app.clearHistory();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final nir = context.nir;
    final code = app.locale.languageCode;

    return ShellScaffold(
      title: context.t('nav_settings'),
      body: Centered(
        maxWidth: 640,
        child: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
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
            SectionLabel(context.t('language')),
            for (final e in L.nativeNames.entries)
              ListTile(
                title: Text(e.value),
                trailing: code == e.key ? Icon(Icons.check_rounded, color: context.cs.primary) : null,
                onTap: () => app.setLocale(e.key),
              ),
            SectionLabel(context.t('data')),
            ListTile(
              leading: const Icon(Icons.delete_sweep_outlined),
              title: Text(context.t('clearHistory')),
              onTap: () => _confirmClear(context),
            ),
            ListTile(
              leading: const Icon(Icons.restore_rounded),
              title: Text(context.t('restoreSamples')),
              onTap: app.restoreSamples,
            ),
            SectionLabel(context.t('aiConnection')),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: nir.surface,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: app.ai.isLive ? context.cs.primary : nir.secondaryText,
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
