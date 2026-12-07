import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'services/nir_cloud_service.dart';

import 'core/app_state.dart';
import 'core/recovery_url.dart';
import 'services/niras_service.dart';
import 'core/l10n.dart';
import 'core/sync_banner.dart';
import 'core/theme.dart';
import 'features/shell/home_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await NirCloudService.instance.initialize();
  } catch (_) {
    // Cloud auth is optional: the app must remain usable with local storage.
  }
  final passwordRecovery = await NirasService.instance.initializePasswordRecovery(Uri.base);
  if (passwordRecovery) clearRecoveryFragment();
  final state = await AppState.load();
  if (passwordRecovery) state.setSection(Section.niras);
  state.initWebSync();
  runApp(AppScope(notifier: state, child: const NirApp()));
}

class NirApp extends StatelessWidget {
  const NirApp({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'NIR Intelligence',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: app.themeMode,
      locale: app.locale,
      supportedLocales: L.supported,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: app.textScale == 1.0 ? mq.textScaler : TextScaler.linear(app.textScale),
            boldText: app.boldText || mq.boldText,
          ),
          child: Column(
            children: [
              const SyncBanner(),
              Expanded(child: SelectionArea(child: child!)),
            ],
          ),
        );
      },
      home: const HomeRouter(),
    );
  }
}
