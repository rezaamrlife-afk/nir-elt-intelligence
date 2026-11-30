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
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final m in kModes)
                    ListTile(
                      leading: ModeAvatar(mode: m, size: 38),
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
                          app.setSection(Section.niron);
                        } else {
                          app.setMode(m.id);
                        }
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
