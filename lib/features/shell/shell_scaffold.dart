import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/ext.dart';
import '../../core/l10n.dart';
import '../../core/widgets.dart';
import '../../core/design_system/colors/brand_palette.dart';
import '../../data/modes.dart';

/// Responsive application shell. Integrated modules and their data stay independent.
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
          (constraints.maxWidth * 0.88).clamp(280.0, 340.0).toDouble();
      final bar = AppBar(
        title: titleWidget ??
            Text(title,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        actions: actions,
        shape: Border(bottom: BorderSide(color: nir.border)),
      );

      if (wide) {
        final sidebarWidth = constraints.maxWidth >= 1200 ? 304.0 : 280.0;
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
    final labels = _SidebarLabels.forLocale(
      Localizations.localeOf(context).languageCode,
    );

    Widget sectionTitle(String title, {String? count}) => Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 18, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  title.toUpperCase(),
                  style: TextStyle(
                    color: nir.secondaryText,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.05,
                  ),
                ),
              ),
              if (count != null)
                Text(
                  count,
                  style: TextStyle(
                    color: nir.secondaryText,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        );

    Widget moduleTile({
        required IconData icon,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
      required bool selected,
      bool tool = false,
    }) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          child: _SideTile(
            icon: icon,
            label: title,
            subtitle: subtitle,
            selected: selected,
            onTap: () => _go(context, onTap),
            compact: tool,
          ),
        );

    final coreModules = <(String, IconData, String)>[
      ('nira', Icons.psychology_alt_rounded, 'NIRA AI'),
      ('niron', Icons.auto_stories_rounded, 'NIRON'),
      ('nirvo', Icons.mic_rounded, 'NIRVO'),
      ('nirve', Icons.edit_note_rounded, 'NIRVE'),
      ('nirev', Icons.fact_check_rounded, 'NIREV'),
      ('niras', Icons.quiz_rounded, 'NIRAS'),
    ];
    final tools = <(String, IconData, String)>[
      ('sim', Icons.forum_rounded, 'NIR SIM'),
      ('cefr', Icons.school_rounded, 'NIR CEFR Checker'),
    ];

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 16, 14, 14),
            child: Row(
              children: [
                const _BrandLogo(),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'NIR Intelligence',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'AI-POWERED ELT PLATFORM',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: nir.secondaryText,
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.85,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: _NewChatButton(
              label: context.t('newChat'),
              onTap: () => _go(context, () => app.newChat()),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.only(top: 4, bottom: 8),
              children: [
                sectionTitle(labels.workspace),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  child: _SideTile(
                    icon: Icons.chat_bubble_outline_rounded,
                    label: context.t('nav_chat'),
                    subtitle: labels.aiConversations,
                    selected: app.section == Section.chat &&
                        !const {'niras', 'sim', 'cefr'}.contains(app.current.modeId),
                    onTap: () => _go(context, () => app.setSection(Section.chat)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  child: _SideTile(
                    icon: Icons.history_rounded,
                    label: context.t('nav_history'),
                    subtitle: labels.previousConversations,
                    selected: app.section == Section.history,
                    onTap: () =>
                        _go(context, () => app.setSection(Section.history)),
                  ),
                ),
                sectionTitle(labels.coreModules, count: '06'),
                for (final item in coreModules)
                  moduleTile(
                    icon: item.$2,
                    title: item.$3,
                    subtitle: L.mode(context, item.$1),
                    selected: app.section == switch (item.$1) {
                      'nira' => Section.nira,
                      'niron' => Section.niron,
                      'nirvo' => Section.nirvo,
                      'nirve' => Section.nirve,
                      'niras' => Section.niras,
                      _ => Section.nirev,
                    },
                    onTap: () => app.setSection(switch (item.$1) {
                      'nira' => Section.nira,
                      'niron' => Section.niron,
                      'nirvo' => Section.nirvo,
                      'nirve' => Section.nirve,
                      'niras' => Section.niras,
                      _ => Section.nirev,
                    }),
                  ),
                sectionTitle(labels.specializedTools, count: '02'),
                for (final item in tools)
                  moduleTile(
                    icon: item.$2,
                    title: item.$3,
                    subtitle: L.mode(context, item.$1),
                    selected: item.$1 == 'sim'
                        ? app.section == Section.nirsim
                        : app.section == Section.chat && app.current.modeId == item.$1,
                    tool: true,
                    onTap: () => item.$1 == 'sim'
                        ? app.setSection(Section.nirsim)
                        : app.newChat(mode: item.$1),
                  ),
                sectionTitle(labels.personal),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  child: _SideTile(
                    icon: Icons.person_outline_rounded,
                    label: context.t('nav_profile'),
                    selected: app.section == Section.profile,
                    onTap: () =>
                        _go(context, () => app.setSection(Section.profile)),
                    compact: true,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  child: _SideTile(
                    icon: Icons.settings_outlined,
                    label: context.t('nav_settings'),
                    selected: app.section == Section.settings,
                    onTap: () =>
                        _go(context, () => app.setSection(Section.settings)),
                    compact: true,
                  ),
                ),
                if (app.chats.isNotEmpty) ...[
                  Divider(height: 26, color: nir.border),
                  Padding(
                    padding:
                        const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: SectionLabel(context.t('recent')),
                    ),
                  ),
                  for (final chat in app.chats.take(10))
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 1),
                      child: _SideTile(
                        icon: modeById(chat.modeId).icon,
                        iconColor: modeById(chat.modeId).color,
                        label: chat.title.isEmpty
                            ? context.t('newChat')
                            : chat.title,
                        selected: app.section == Section.chat &&
                            app.activeId == chat.id,
                        onTap: () =>
                            _go(context, () => app.openChat(chat.id)),
                        compact: true,
                      ),
                    ),
                ],
              ],
            ),
          ),
          Divider(height: 1, color: nir.border),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 12),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: NirBrandPalette.navigationAccent(Theme.of(context).brightness).withAlpha(34),
                  child: Text(
                    (app.profileName.isEmpty ? 'N' : app.profileName[0])
                        .toUpperCase(),
                    style: TextStyle(
                      color: NirBrandPalette.navigationAccent(Theme.of(context).brightness),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        app.profileName.isEmpty
                            ? context.t('nav_profile')
                            : app.profileName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.w700),
                      ),
                      Row(
                        children: [
                          Icon(Icons.person_outline_rounded,
                              size: 12, color: nir.secondaryText),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              labels.account,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  fontSize: 11, color: nir.secondaryText),
                            ),
                          ),
                        ],
                      ),
                    ],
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

class _SidebarLabels {
  const _SidebarLabels({
    required this.workspace,
    required this.aiConversations,
    required this.previousConversations,
    required this.coreModules,
    required this.specializedTools,
    required this.personal,
    required this.account,
  });

  final String workspace;
  final String aiConversations;
  final String previousConversations;
  final String coreModules;
  final String specializedTools;
  final String personal;
  final String account;

  static _SidebarLabels forLocale(String code) {
    switch (code) {
      case 'fa':
        return const _SidebarLabels(
          workspace: 'فضای کاری',
          aiConversations: 'گفتگو با هوش مصنوعی',
          previousConversations: 'گفتگوهای قبلی',
          coreModules: 'ماژول‌های اصلی یادگیری',
          specializedTools: 'ابزارهای تخصصی هوش مصنوعی',
          personal: 'حساب کاربری',
          account: 'فضای شخصی',
        );
      case 'ar':
        return const _SidebarLabels(
          workspace: 'مساحة العمل',
          aiConversations: 'محادثات الذكاء الاصطناعي',
          previousConversations: 'المحادثات السابقة',
          coreModules: 'وحدات التعلّم الأساسية',
          specializedTools: 'أدوات الذكاء الاصطناعي المتخصصة',
          personal: 'الحساب والتفضيلات',
          account: 'مساحة شخصية',
        );
      case 'zh':
        return const _SidebarLabels(
          workspace: '工作区',
          aiConversations: 'AI 对话',
          previousConversations: '历史对话',
          coreModules: '核心学习模块',
          specializedTools: '专业 AI 工具',
          personal: '账户与偏好设置',
          account: '个人工作区',
        );
      case 'tr':
        return const _SidebarLabels(
          workspace: 'ÇALIŞMA ALANI',
          aiConversations: 'Yapay zekâ sohbetleri',
          previousConversations: 'Önceki sohbetler',
          coreModules: 'TEMEL ÖĞRENME MODÜLLERİ',
          specializedTools: 'UZMANLAŞMIŞ AI ARAÇLARI',
          personal: 'HESAP VE TERCİHLER',
          account: 'Kişisel alan',
        );
      default:
        return const _SidebarLabels(
          workspace: 'Workspace',
          aiConversations: 'AI conversations',
          previousConversations: 'Previous conversations',
          coreModules: 'Core learning modules',
          specializedTools: 'Specialized AI tools',
          personal: 'Account & preferences',
          account: 'Personal workspace',
        );
    }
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
        color: context.nir.surface,
        borderRadius: BorderRadius.circular(13),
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
    this.iconColor,
    this.subtitle,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final Color? iconColor;
  final String? subtitle;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final nir = context.nir;
    final accent = NirBrandPalette.navigationAccent(Theme.of(context).brightness);

    return Material(
      color: selected ? accent.withAlpha(22) : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: BorderSide(
          color: selected ? accent.withAlpha(65) : Colors.transparent,
          width: 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        splashFactory: NoSplash.splashFactory,
        hoverColor: accent.withAlpha(12),
        focusColor: accent.withAlpha(18),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: compact ? 42 : 60),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 11 : 10,
              vertical: compact ? 7 : 8,
            ),
            child: Row(
              children: [
                Container(
                  width: compact ? 32 : 38,
                  height: compact ? 32 : 38,
                  decoration: BoxDecoration(
                    color: selected
                        ? accent.withAlpha(20)
                        : nir.surface.withAlpha(150),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    icon,
                    size: compact ? 18 : 20,
                    color: iconColor ?? (selected ? accent : nir.secondaryText),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: selected ? accent : null,
                          fontSize: compact ? 13.5 : 14,
                          fontWeight:
                              selected ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                      if (!compact && subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: nir.secondaryText,
                            fontSize: 11,
                            height: 1.2,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (selected)
                  Container(
                    width: 3,
                    height: compact ? 18 : 26,
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  )
                else if (!compact)
                  Icon(Icons.chevron_right_rounded,
                      size: 17, color: nir.secondaryText.withAlpha(150)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NewChatButton extends StatelessWidget {
  const _NewChatButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = NirBrandPalette.navigationAccent(Theme.of(context).brightness);
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: onTap,
        icon: const Icon(Icons.add_rounded, size: 19),
        label: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor: NirBrandPalette.navigationOnAccent(Theme.of(context).brightness),
          minimumSize: const Size.fromHeight(46),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
          elevation: 0,
        ),
      ),
    );
  }
}
