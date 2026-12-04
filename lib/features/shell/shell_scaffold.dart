import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/ext.dart';
import '../../core/widgets.dart';
import '../../data/modes.dart';

/// Responsive application shell. Integrated modules remain untouched.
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
    return LayoutBuilder(builder: (context, constraints) {
      final wide = constraints.maxWidth >= 900;
      final drawerWidth =
          (constraints.maxWidth * 0.84).clamp(260.0, 320.0).toDouble();
      final bar = AppBar(
        title: titleWidget ??
            Text(title,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        actions: actions,
      );

      if (wide) {
        final sidebarWidth = constraints.maxWidth >= 1200 ? 288.0 : 264.0;
        return Scaffold(
          body: Row(
            children: [
              SizedBox(
                width: sidebarWidth,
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
        drawer: Drawer(
          width: drawerWidth,
          child: const Sidebar(inDrawer: true),
        ),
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
      (Section.nirvo, Icons.record_voice_over_rounded, 'nav_nirvo'),
      (Section.niron, Icons.spellcheck_rounded, 'NIRON'),
      (Section.nira, Icons.school_outlined, 'NIRA AI'),
      (Section.nirve, Icons.edit_note_rounded, 'NIRVE'),
      (Section.nirev, Icons.assessment_outlined, 'NIREV'),
      (Section.profile, Icons.person_outline_rounded, 'nav_profile'),
      (Section.settings, Icons.settings_outlined, 'nav_settings'),
    ];

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 14, 16, 12),
            child: Row(
              children: [
                const _BrandLogo(),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'NIR Intelligence',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 8),
              children: [
                for (final item in items)
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
                    child: _SideTile(
                      icon: item.$2,
                      label: context.t(item.$3),
                      selected: app.section == item.$1,
                      onTap: () => _go(context, () => app.setSection(item.$1)),
                    ),
                  ),
                Divider(height: 24, color: nir.border),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: SectionLabel(context.t('recent')),
                  ),
                ),
                for (final chat in app.chats.take(15))
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
                    child: _SideTile(
                      icon: modeById(chat.modeId).icon,
                      iconColor: modeById(chat.modeId).color,
                      label: chat.title.isEmpty
                          ? context.t('newChat')
                          : chat.title,
                      selected: app.section == Section.chat &&
                          app.activeId == chat.id,
                      onTap: () => _go(context, () => app.openChat(chat.id)),
                    ),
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
                    (app.profileName.isEmpty ? 'N' : app.profileName[0])
                        .toUpperCase(),
                    style: TextStyle(
                      color: context.cs.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    app.profileName.isEmpty
                        ? context.t('nav_profile')
                        : app.profileName,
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

class _BrandLogo extends StatelessWidget {
  const _BrandLogo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? const Color(0xFF202A26)
            : const Color(0xFFEAF3EE),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: context.nir.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        'assets/images/nir_logo.jpeg',
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) =>
            const Center(child: LogoMark(size: 30)),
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
    final accent = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF65C995)
        : const Color(0xFF18794E);

    return Material(
      color: selected ? accent.withAlpha(22) : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: outlined ? BorderSide(color: nir.border) : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        splashFactory: NoSplash.splashFactory,
        splashColor: Colors.transparent,
        highlightColor: Colors.transparent,
        hoverColor: Colors.transparent,
        focusColor: Colors.transparent,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: iconColor ??
                      (selected ? accent : nir.secondaryText),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected ? onSurface : null,
                      fontSize: 14.5,
                      fontWeight:
                          selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
