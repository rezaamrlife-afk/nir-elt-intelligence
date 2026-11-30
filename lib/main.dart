import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/app_state.dart';
import 'core/l10n.dart';
import 'core/theme.dart';
import 'features/shell/home_router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = await AppState.load();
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
          child: child!,
        );
      },
      home: const HomeRouter(),
    );
  }
}
