import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/ext.dart';
import '../../core/l10n.dart';
import '../../core/widgets.dart';
import '../../data/modes.dart';
import '../../core/design_system/colors/module_palette.dart';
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
            final active = switch (m.id) {
              'nira' => app.section == Section.nira,
              'niron' => app.section == Section.niron,
              'nirvo' => app.section == Section.nirvo,
              'nirve' => app.section == Section.nirve,
              'nirev' => app.section == Section.nirev,
              'niras' => app.section == Section.niras,
              'sim' => app.section == Section.nirsim,
              _ => app.current.modeId == m.id,
            };
            final modeAccent = NirModulePalettes.accentForModeId(m.id, Theme.of(context).brightness, m.color);
            return DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: modeAccent.withAlpha(active ? 46 : 18),
                    blurRadius: active ? 22 : 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Material(
              color: nir.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(
                  color: active ? modeAccent : nir.border,
                  width: active ? 1.6 : 1,
                ),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                hoverColor: modeAccent.withAlpha(16),
                onTap: () {
                  switch (m.id) {
                    case 'nira':
                      app.setSection(Section.nira);
                      break;
                    case 'niron':
                      app.setSection(Section.niron);
                      break;
                    case 'nirvo':
                      app.setSection(Section.nirvo);
                      break;
                    case 'nirve':
                      app.setSection(Section.nirve);
                      break;
                    case 'nirev':
                      app.setSection(Section.nirev);
                      break;
                    case 'niras':
                      app.setSection(Section.niras);
                      break;
                    case 'sim':
                      app.setSection(Section.nirsim);
                      break;
                    default:
                      app.newChat(mode: m.id);
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ModeAvatar(mode: m, size: 44),
                      const SizedBox(height: 14),
                      Text(m.name,
                          style: const TextStyle(
                              fontSize: 16.5, fontWeight: FontWeight.w800, letterSpacing: -0.2)),
                      const SizedBox(height: 2),
                      Text(m.tagline,
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: modeAccent)),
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
              ),
            );
          },
        ),
      ),
    );
  }
}
