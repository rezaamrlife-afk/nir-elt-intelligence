import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/ext.dart';
import '../../core/l10n.dart';
import '../../core/widgets.dart';
import '../../data/modes.dart';

/// Bottom-sheet mode selector used from the chat title.
void showModePicker(BuildContext context) {
  final app = context.app;
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(ctx.t('chooseMode'),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.2)),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final m in kModes)
                    ListTile(
                      selected: app.current.modeId == m.id,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
                      leading: ModeAvatar(mode: m, size: 40),
                      title: Text(m.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        '${m.tagline} · ${L.mode(ctx, m.id)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: app.current.modeId == m.id
                          ? Icon(Icons.check_rounded, color: ctx.cs.primary)
                          : null,
                      onTap: () {
                        if (m.id == 'niron') {
                          // Close the modal first, then switch the root screen.
                          // This avoids the selector route overlaying navigation.
                          Navigator.of(ctx).pop();
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (context.mounted) app.setSection(Section.niron);
                          });
                          return;
                        }
                        app.setMode(m.id);
                        Navigator.pop(ctx);
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
