import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/ext.dart';
import '../../core/widgets.dart';
import '../../data/modes.dart';

/// Wraps every screen: permanent sidebar on wide screens, drawer on phones.
class ShellScaffold extends StatelessWidget {
  const ShellScaffold({
    super.key,
    required this.body,
    this.title = '',
    this.titleWidget,
    this.actions = const [],
  });

  final Widget body;
  final String title;
  final Widget? titleWidget;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final nir = context.nir;
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= 900;
      final bar = AppBar(
        title: titleWidget ??
            Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        actions: actions,
      );
      if (wide) {
        return Scaffold(
          body: Row(
            children: [
              SizedBox(
                width: 280,
                child: Material(color: nir.sidebar, child: const Sidebar()),
              ),
              VerticalDivider(width: 1, color: nir.border),
              Expanded(child: Scaffold(appBar: bar, body: body)),
            ],
          ),
        );
      }
      return Scaffold(
        appBar: bar,
        drawer: const Drawer(child: Sidebar(inDrawer: true)),
        body: body,
      );
    });
  }
}

class Sidebar extends StatelessWidget {
  const Sidebar({super.key, this.inDrawer = false});
  final bool inDrawer;

  void _go(BuildContext context, VoidCallback action) {
    action();
    if (inDrawer) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final nir = context.nir;

    final items = <(Section, IconData, String)>[
      (Section.chat, Icons.chat_bubble_outline_rounded, 'nav_chat'),
      (Section.history, Icons.history_rounded, 'nav_history'),
      (Section.modes, Icons.apps_rounded, 'nav_modes'),
      (Section.niron, Icons.spellcheck_rounded, 'NIRON'),
      (Section.nira, Icons.school_outlined, 'NIRA AI'),
      (Section.nirve, Icons.edit_note_rounded, 'NIRVE'),
      (Section.profile, Icons.person_outline_rounded, 'nav_profile'),
      (Section.settings, Icons.settings_outlined, 'nav_settings'),
    ];

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 16, 12),
            child: Row(
              children: [
                const LogoMark(size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'NIR Intelligence',
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: _SideTile(
              icon: Icons.add_rounded,
              label: context.t('newChat'),
              selected: false,
              outlined: true,
              onTap: () => _go(context, () => app.newChat()),
            ),
          ),
          const SizedBox(height: 8),
          for (final it in items)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
              child: _SideTile(
                icon: it.$2,
                label: context.t(it.$3),
                selected: app.section == it.$1,
                onTap: () => _go(context, () => app.setSection(it.$1)),
              ),
            ),
          Divider(height: 24, color: nir.border),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: SectionLabel(context.t('recent')),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final c in app.chats.take(15))
                  _SideTile(
                    icon: modeById(c.modeId).icon,
                    iconColor: modeById(c.modeId).color,
                    label: c.title.isEmpty ? context.t('newChat') : c.title,
                    selected: app.section == Section.chat && app.activeId == c.id,
                    onTap: () => _go(context, () => app.openChat(c.id)),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: nir.border),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: context.cs.primary.withAlpha(50),
                  child: Text(
                    (app.profileName.isEmpty ? 'N' : app.profileName[0]).toUpperCase(),
                    style: TextStyle(
                      color: context.cs.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    app.profileName.isEmpty ? context.t('nav_profile') : app.profileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SideTile extends StatelessWidget {
  const _SideTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.outlined = false,
    this.iconColor,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool outlined;
  final Color? iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final nir = context.nir;
    final onSurface = context.cs.onSurface;
    return Material(
      color: selected ? onSurface.withAlpha(22) : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: outlined ? BorderSide(color: nir.border) : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            children: [
              Icon(icon, size: 20, color: iconColor ?? (selected ? onSurface : nir.secondaryText)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
