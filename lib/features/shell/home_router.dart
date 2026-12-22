import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/ext.dart';
import '../../core/module_login_gate.dart';
import '../../core/theme.dart';
import '../../services/nir_cloud_service.dart';
import 'shell_scaffold.dart';
import '../chat/chat_screen.dart';
import '../history/history_screen.dart';
import '../modes/modes_screen.dart';
import '../niron/niron_screen.dart';
import '../nirvo/nirvo_screen.dart';
import '../nira/nira_screen.dart';
import '../nirve/nirve_screen.dart';
import '../nirev/nirev_screen.dart';
import '../niras/niras_screen.dart';
import '../nirsim/nirsim_screen.dart';
import '../profile/profile_screen.dart';
import '../settings/settings_screen.dart';

class HomeRouter extends StatelessWidget {
  const HomeRouter({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final s = app.section;
    final requiresGeneralAccount = s == Section.chat ||
        s == Section.history || s == Section.profile || s == Section.settings;
    if (requiresGeneralAccount && NirCloudService.instance.currentUser == null) {
      return SelectionArea(
        child: ShellScaffold(
          title: 'NIR Intelligence',
          body: ModuleLoginGate(
            module: 'NIR Intelligence',
            description: 'Sign in to your NIR Intelligence account to access General AI, chat history, profile and settings.',
            onSignIn: (email, password) => NirCloudService.instance.signIn(email, password),
            onSignUp: (email, password, name) async {
              await NirCloudService.instance.signUp(email, password, displayName: name);
              if (NirCloudService.instance.currentUser == null) {
                throw Exception('Check your email to confirm your NIR Intelligence account, then sign in.');
              }
            },
            onResetPassword: (email) async {
              await NirCloudService.instance.initialize();
              await NirCloudService.instance.client.auth.resetPasswordForEmail(email);
            },
            onAuthenticated: () => app.setSection(app.section),
          ),
        ),
      );
    }

    final Widget screen = switch (s) {
      Section.chat => const ChatScreen(),
      Section.history => const HistoryScreen(),
      Section.modes => const ModesScreen(),
      Section.nirvo => const NirvoScreen(),
      Section.niron => const NironScreen(),
      Section.nira => const NiraScreen(),
      Section.nirve => const NirveScreen(),
      Section.nirev => const NirevScreen(),
      Section.niras => const NirasScreen(),
      Section.nirsim => const NirSimScreen(),
      Section.profile => const ProfileScreen(),
      Section.settings => const SettingsScreen(),
    };
    final module = switch (s) {
      Section.nira => NirModuleId.nira,
      Section.niron => NirModuleId.niron,
      Section.nirvo => NirModuleId.nirvo,
      Section.nirve => NirModuleId.nirve,
      Section.nirev => NirModuleId.nirev,
      Section.niras => NirModuleId.niras,
      _ => null,
    };
    final themedScreen = module == null ? screen : ModuleTheme(module: module, child: screen);

    return SelectionArea(
      child: PopScope(
        canPop: s == Section.chat,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) app.setSection(Section.chat);
        },
        child: KeyedSubtree(key: ValueKey(s), child: themedScreen),
      ),
    );
  }
}
