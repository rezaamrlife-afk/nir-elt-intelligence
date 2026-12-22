import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:nir_academy_ai/core/app_state.dart';
import 'package:nir_academy_ai/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('NIR Intelligence app boots to the account gate', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = await AppState.load();
    addTearDown(state.dispose);

    await tester.pumpWidget(
      AppScope(notifier: state, child: const NirApp()),
    );
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('NIR Intelligence'), findsWidgets);
    expect(find.text('Sign in'), findsOneWidget);
  });
}
