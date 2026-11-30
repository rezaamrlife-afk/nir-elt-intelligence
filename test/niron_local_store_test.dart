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
    expect(
      DateTime.parse(items.single['dueAt'] as String).isAfter(DateTime.now().add(const Duration(minutes: 9))),
      isTrue,
    );
  });


  test('four-grade SRS schedules Good and Easy with NIRON intervals', () async {
    final store = NironLocalStore();
    await store.addVocabulary({'word': 'sustainable'});
    var item = (await store.getItems()).single;
    final id = item['id'].toString();

    await store.reviewWithGrade(id, grade: 2);
    item = (await store.getItems()).single;
    expect((item['srs'] as Map)['repetitions'], 1);
    expect((item['srs'] as Map)['intervalDays'], 1);

    await store.reviewWithGrade(id, grade: 3);
    item = (await store.getItems()).single;
    expect((item['srs'] as Map)['repetitions'], 2);
    expect((item['srs'] as Map)['intervalDays'], 3);
    expect((item['srs'] as Map)['ease'], 2.65);
    expect(item['reviews'], 2);
  });


  test('records grammar and cloze practice evidence independently', () async {
    final store = NironLocalStore();
    await store.recordPractice(kind: 'grammar', itemId: 'p1', category: 'Passive voice', correct: true, answer: 'is spoken');
    await store.recordPractice(kind: 'cloze', itemId: 'w1', category: 'B2', correct: false, answer: 'wrong');

    expect(await store.getPracticeLog(kind: 'grammar'), hasLength(1));
    expect((await store.getPracticeLog(kind: 'grammar')).single['correct'], isTrue);
    expect((await store.getPracticeLog(kind: 'cloze')).single['correct'], isFalse);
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
