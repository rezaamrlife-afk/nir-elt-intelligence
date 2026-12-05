import 'package:flutter/material.dart';

/// Shared presentation-only identity header for the five independent workspaces.
/// Module-specific navigation and workflows remain outside this component.
class NirModuleHeader extends StatelessWidget {
  const NirModuleHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.icon,
    this.leading,
    this.titleStyle,
    this.statusLabel,
    this.statusDetail,
    this.actions = const [],
  }) : assert(icon != null || leading != null);

  final String title;
  final String subtitle;
  final IconData? icon;
  final Widget? leading;
  final TextStyle? titleStyle;
  final String? statusLabel;
  final String? statusDetail;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final border = theme.dividerColor;
    final compact = MediaQuery.sizeOf(context).width < 600;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 14 : 20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            colors.primary.withAlpha(24),
            theme.scaffoldBackgroundColor,
          ],
        ),
        border: Border.all(color: border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              leading ??
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: colors.primary,
                      borderRadius: BorderRadius.circular(15),
                      boxShadow: [
                        BoxShadow(
                          color: colors.primary.withAlpha(45),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Icon(icon, color: colors.onPrimary, size: 26),
                  ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: titleStyle ??
                          theme.textTheme.titleLarge?.copyWith(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 13,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (statusLabel != null || statusDetail != null) ...[
            const SizedBox(height: 14),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 9,
              runSpacing: 6,
              children: [
                if (statusLabel != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: colors.primary.withAlpha(18),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(
                        color: colors.primary.withAlpha(65),
                      ),
                    ),
                    child: Text(
                      statusLabel!,
                      style: TextStyle(
                        color: colors.primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: .45,
                      ),
                    ),
                  ),
                if (statusDetail != null)
                  Text(
                    statusDetail!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium,
                  ),
              ],
            ),
          ],
          if (actions.isNotEmpty) ...[
            const Divider(height: 26),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final action in actions)
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: action,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Consistent focus-mode app bar; section-switch actions remain module-owned.
class NirModuleFocusAppBar extends StatelessWidget
    implements PreferredSizeWidget {
  const NirModuleFocusAppBar({
    super.key,
    required this.title,
    required this.onExit,
    this.actions = const [],
  });

  final String title;
  final VoidCallback onExit;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      leading: IconButton(
        tooltip: 'Exit focus mode',
        icon: const Icon(Icons.close_fullscreen_rounded),
        onPressed: onExit,
      ),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      actions: actions,
    );
  }
}
