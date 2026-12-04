import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/ext.dart';
import '../chat/chat_screen.dart';
import '../history/history_screen.dart';
import '../modes/modes_screen.dart';
import '../niron/niron_screen.dart';
import '../nirvo/nirvo_screen.dart';
import '../nira/nira_screen.dart';
import '../nirve/nirve_screen.dart';
import '../nirev/nirev_screen.dart';
import '../profile/profile_screen.dart';
import '../settings/settings_screen.dart';

class HomeRouter extends StatelessWidget {
  const HomeRouter({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.section;
    final Widget screen = switch (s) {
      Section.chat => const ChatScreen(),
      Section.history => const HistoryScreen(),
      Section.modes => const ModesScreen(),
      Section.nirvo => const NirvoScreen(),
      Section.niron => const NironScreen(),
      Section.nira => const NiraScreen(),
      Section.nirve => const NirveScreen(),
      Section.nirev => const NirevScreen(),
      Section.profile => const ProfileScreen(),
      Section.settings => const SettingsScreen(),
    };
    return PopScope(
      canPop: s == Section.chat,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) app.setSection(Section.chat);
      },
      child: KeyedSubtree(key: ValueKey(s), child: screen),
    );
  }
}
