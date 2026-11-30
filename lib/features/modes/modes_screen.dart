import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/ext.dart';
import '../../core/l10n.dart';
import '../../core/widgets.dart';
import '../../data/modes.dart';
import '../shell/shell_scaffold.dart';

class ModesScreen extends StatelessWidget {
  const ModesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final nir = context.nir;
    return ShellScaffold(
      title: context.t('nav_modes'),
      body: Centered(
        maxWidth: 980,
        child: GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 300,
            mainAxisExtent: 176,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
          ),
          itemCount: kModes.length,
          itemBuilder: (_, i) {
            final m = kModes[i];
            final active = app.current.modeId == m.id;
            return Material(
              color: nir.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                  color: active ? context.cs.primary : Colors.transparent,
                  width: 1.5,
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  if (m.id == 'niron') {
                    app.setSection(Section.niron);
                  } else {
                    app.newChat(mode: m.id);
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ModeAvatar(mode: m, size: 40),
                      const SizedBox(height: 12),
                      Text(m.name,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      Text(m.tagline,
                          style: TextStyle(fontSize: 12, color: m.color)),
                      const SizedBox(height: 6),
                      Expanded(
                        child: Text(
                          L.mode(context, m.id),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12.5, height: 1.35, color: nir.secondaryText),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
