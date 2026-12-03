import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nir_academy_ai/core/app_state.dart';
import 'package:nir_academy_ai/core/theme.dart';
import 'package:nir_academy_ai/features/niron/niron_screen.dart';
import 'package:nir_academy_ai/services/niron_local_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppState appState;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    NironLocalStore.onChanged = null;
    appState = await AppState.load();
  });

  tearDown(() {
    NironLocalStore.onChanged = null;
    appState.dispose();
  });

  Future<void> pumpNiron(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    await tester.pumpWidget(
      AppScope(
        notifier: appState,
        child: MaterialApp(
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          home: const NironScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('phone layout exposes all Native modules through the full-width selector', (tester) async {
    await pumpNiron(tester, const Size(390, 844));

    expect(find.text('NIRON module'), findsOneWidget);
    expect(find.text('NIRON Journey'), findsOneWidget);

    final selector = find.byWidgetPredicate(
      (widget) => widget is DropdownButtonFormField,
    );
    expect(selector, findsOneWidget);
    await tester.tap(selector);
    await tester.pumpAndSettle();

    expect(find.text('Adaptive Coach'), findsWidgets);
    expect(find.text('Backup'), findsOneWidget);
    await tester.tap(find.text('Adaptive Coach').last);
    await tester.pumpAndSettle();

    expect(find.text('NIRON module'), findsOneWidget);
    expect(find.text('Adaptive Coach'), findsWidgets);
  });

  testWidgets('Vocabulary Network exposes same-set relationships on mobile', (tester) async {
    SharedPreferences.setMockInitialValues({
      'nir_intelligence_niron_learning_v1': '''
        [
          {"id":"set-word-1","term":"allocate","meaning":"to distribute resources","cefr":"B2","collocations":[],"set":"Academic Resource Management"},
          {"id":"set-word-2","term":"abundant","meaning":"existing in large quantities","cefr":"B2","collocations":[],"set":"Academic Resource Management"}
        ]
      ''',
    });
    await pumpNiron(tester, const Size(390, 844));

    final selector = find.byWidgetPredicate((widget) => widget is DropdownButtonFormField);
    await tester.tap(selector);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Word Network').last);
    await tester.pumpAndSettle();

    expect(find.text('Vocabulary sets'), findsOneWidget);
    expect(find.textContaining('Academic Resource Management'), findsOneWidget);

    final setChip = find.textContaining('Academic Resource Management');
    await tester.ensureVisible(setChip);
    await tester.pumpAndSettle();
    await tester.tap(setChip);
    await tester.pumpAndSettle();
    expect(find.textContaining('Same set: Academic Resource Management'), findsOneWidget);
  });

  testWidgets('Focus Mode keeps the selected module usable and can be exited', (tester) async {
    await pumpNiron(tester, const Size(390, 844));

    expect(find.text('Focus Mode'), findsOneWidget);
    await tester.tap(find.text('Focus Mode'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Exit Focus Mode'), findsOneWidget);
    expect(find.text('Focus Mode'), findsNothing);
    expect(find.text('NIRON Journey'), findsOneWidget);

    await tester.tap(find.textContaining('Exit Focus Mode'));
    await tester.pumpAndSettle();

    expect(find.text('Focus Mode'), findsOneWidget);
    expect(find.text('NIRON module'), findsOneWidget);
  });
}
