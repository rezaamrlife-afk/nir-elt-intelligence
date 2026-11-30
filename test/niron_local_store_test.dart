import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../lib/services/niron_local_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('saves vocabulary independently and prevents duplicate terms', () async {
    final store = NironLocalStore();
    final word = {
      'word': 'sustainable',
      'meaning': 'able to continue over time',
      'example': 'A sustainable approach',
      'cefr': 'B2',
    };

    await store.addVocabulary(word, cefr: 'B1');
    await store.addVocabulary(word, cefr: 'B1');

    final items = await store.getItems();
    expect(items, hasLength(1));
    expect(items.single['term'], 'sustainable');
    expect(items.single['cefr'], 'B2');
  });

  test('review advances the stage and Again resets it to due now', () async {
    final store = NironLocalStore();
    await store.addVocabulary({'word': 'resilient', 'meaning': 'able to recover'});

    var items = await store.getItems();
    final id = items.single['id'].toString();

    await store.review(id, knewAnswer: true);
    items = await store.getItems();
    expect(items.single['stage'], 1);
    expect(items.single['reviews'], 1);

    await store.review(id, knewAnswer: false);
    items = await store.getItems();
    expect(items.single['stage'], 0);
    expect(items.single['reviews'], 2);
    expect(DateTime.parse(items.single['dueAt'] as String).isBefore(DateTime.now().add(const Duration(seconds: 2))), isTrue);
  });

  test('removes only the selected local learning item', () async {
    final store = NironLocalStore();
    await store.addVocabulary({'word': 'adapt'});
    await store.addVocabulary({'word': 'evolve'});
    final items = await store.getItems();

    await store.remove(items.first['id'].toString());

    expect(await store.getItems(), hasLength(1));
  });
}
