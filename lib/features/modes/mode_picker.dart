import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/ext.dart';
import '../../core/l10n.dart';
import '../../core/widgets.dart';
import '../../data/modes.dart';

/// The chat selector contains chat-specific modes only. Full learning modules
/// are opened directly from the sidebar; legacy chat records keep their mode IDs.
const Set<String> _chatModeIds = {'general', 'niras', 'sim', 'cefr'};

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
                  for (final m in kModes.where((mode) => _chatModeIds.contains(mode.id)))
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
