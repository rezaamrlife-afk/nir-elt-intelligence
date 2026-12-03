import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../lib/services/niron_local_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NironLocalStore.onChanged = null;
  });

  tearDown(() {
    NironLocalStore.onChanged = null;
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
    expect((item['srs'] as Map)['intervalDays'], 5);
    expect((item['srs'] as Map)['ease'], 2.65);
    expect(item['reviews'], 2);
  });


  test('rejects invalid SRS grades without changing saved vocabulary', () async {
    final store = NironLocalStore();
    await store.addVocabulary({'word': 'resilient'});
    final before = (await store.getItems()).single;

    await expectLater(
      store.reviewWithGrade(before['id'].toString(), grade: 4),
      throwsA(isA<ArgumentError>()),
    );

    final after = (await store.getItems()).single;
    expect(after['reviews'], before['reviews']);
    expect(after['stage'], before['stage']);
    expect(after['dueAt'], before['dueAt']);
    expect(await store.getPracticeLog(kind: 'vocabulary-review'), isEmpty);
  });

  test('SRS review records the selected grade in the local practice timeline', () async {
    final store = NironLocalStore();
    await store.addVocabulary({'word': 'resilient'});
    final item = (await store.getItems()).single;

    await store.reviewWithGrade(item['id'].toString(), grade: 3);

    final logs = await store.getPracticeLog(kind: 'vocabulary-review');
    expect(logs, hasLength(1));
    expect(logs.single['grade'], 3);
    expect(logs.single['answer'], 'Easy');
    expect(logs.single['correct'], isTrue);
  });

  test('records grammar and cloze practice evidence independently', () async {
    final store = NironLocalStore();
    await store.recordPractice(kind: 'grammar', itemId: 'p1', category: 'Passive voice', correct: true, answer: 'is spoken');
    await store.recordPractice(kind: 'cloze', itemId: 'w1', category: 'B2', correct: false, answer: 'wrong');

    expect(await store.getPracticeLog(kind: 'grammar'), hasLength(1));
    expect((await store.getPracticeLog(kind: 'grammar')).single['correct'], isTrue);
    expect((await store.getPracticeLog(kind: 'cloze')).single['correct'], isFalse);
  });

  test('cloze and production practice update per-word mastery evidence', () async {
    final store = NironLocalStore();
    await store.addVocabulary({
      'word': 'sustainable',
      'example': 'A sustainable approach protects resources.',
    });
    final item = (await store.getItems()).single;
    final id = item['id'].toString();

    await store.recordPractice(
      kind: 'cloze',
      itemId: id,
      category: 'B2',
      correct: true,
      answer: 'sustainable',
    );
    await store.recordPractice(
      kind: 'cloze',
      itemId: id,
      category: 'B2',
      correct: false,
      answer: 'sustainability',
    );
    await store.recordPractice(
      kind: 'production',
      itemId: id,
      category: 'Sentence production',
      correct: true,
      answer: 'A sustainable approach is essential.',
    );

    final updated = (await store.getItems()).single;
    expect((updated['context'] as Map)['correct'], 1);
    expect((updated['context'] as Map)['incorrect'], 1);
    expect((updated['production'] as Map)['attempts'], 1);
    expect((updated['production'] as Map)['correct'], 1);
    expect(updated['stage'], 3);
    expect(DateTime.parse(updated['dueAt'] as String).isBefore(DateTime.now().add(const Duration(seconds: 1))), isTrue);
    expect(await store.getPracticeLog(), hasLength(3));
  });

  test('removes only the selected local learning item', () async {
    final store = NironLocalStore();
    await store.addVocabulary({'word': 'adapt'});
    await store.addVocabulary({'word': 'evolve'});
    final items = await store.getItems();

    await store.remove(items.first['id'].toString());

    expect(await store.getItems(), hasLength(1));
  });

  test('Dictionary+ saves entries, updates learner notes, and removes one entry', () async {
    final store = NironLocalStore();
    final entry = {'headword': 'resilient', 'meaning': 'able to recover'};

    await store.saveDictionaryEntry(entry, note: 'Review this word');
    var entries = await store.getDictionaryEntries();
    expect(entries, hasLength(1));
    final id = entries.single['id'];

    await store.saveDictionaryEntry(entry, note: 'Use it in an essay');
    entries = await store.getDictionaryEntries();
    expect(entries, hasLength(1));
    expect(entries.single['id'], id);
    expect(entries.single['note'], 'Use it in an essay');

    await store.removeDictionaryEntry(id.toString());
    expect(await store.getDictionaryEntries(), isEmpty);
  });

  test('history and saved outputs remain separate and can be retrieved', () async {
    final store = NironLocalStore();
    await store.addHistory(
      type: 'AI Grammar Explanation',
      title: 'Present perfect',
      data: {'explanation': 'Use have/has + past participle.'},
    );
    await store.saveOutput(
      type: 'Core',
      title: 'Sustainable',
      data: {'meaning': 'able to continue over time'},
    );

    final history = await store.getHistory();
    final saved = await store.getSavedOutputs();
    expect(history, hasLength(1));
    expect(history.single['type'], 'AI Grammar Explanation');
    expect(saved, hasLength(1));
    expect(saved.single['title'], 'Sustainable');

    await store.removeSavedOutput(saved.single['id'].toString());
    expect(await store.getSavedOutputs(), isEmpty);
    expect(await store.getHistory(), hasLength(1));
  });

  test('backup restore merges records without replacing existing local data', () async {
    final store = NironLocalStore();
    await store.addVocabulary({'word': 'local-only'});
    final backup = '''
{
  "product": "NIR Intelligence",
  "kind": "nir-intelligence-local-backup",
  "version": 1,
  "collections": {
    "vocabulary": [
      {"id": "backup-1", "term": "imported", "stage": 0}
    ],
    "dictionaryPlus": [
      {"id": "dictionary-1", "headword": "resilient", "entry": {"headword": "resilient"}, "note": ""}
    ],
    "history": [
      {"id": "history-1", "type": "Core", "title": "Imported", "data": {}}
    ]
  }
}
''';

    final imported = await store.importBackup(backup);
    expect(imported, 3);
    final vocabulary = await store.getItems();
    expect(vocabulary.map((item) => item['term']), containsAll(['local-only', 'imported']));
    expect(await store.getDictionaryEntries(), hasLength(1));
    expect(await store.getHistory(), hasLength(1));
  });


  test('notifies AppState for writes across all learning collections', () async {
    final store = NironLocalStore();
    var notifications = 0;
    NironLocalStore.onChanged = () => notifications++;

    await store.addVocabulary({'word': 'durable'});
    await store.saveGrammarNote(title: 'Conditionals', analysis: {'rule': 'if + past'});
    await store.addHistory(type: 'Core', title: 'durable', data: {'ok': true});
    await store.saveOutput(type: 'Writing', title: 'Essay', data: {'text': 'draft'});
    await store.saveDictionaryEntry({'headword': 'durable'});
    await store.recordPractice(
      kind: 'grammar',
      itemId: 'g-1',
      category: 'Conditionals',
      correct: true,
    );

    expect(notifications, 6);
  });

  test('cloud restore suppresses recursive sync notification and updates a newer same-ID record', () async {
    SharedPreferences.setMockInitialValues({
      'nir_intelligence_niron_learning_v1': '''
        [{"id":"shared-1","term":"older local value","createdAt":"2026-01-01T00:00:00.000Z"}]
      ''',
    });
    final store = NironLocalStore();
    var notifications = 0;
    NironLocalStore.onChanged = () => notifications++;
    final backup = '''
    {
      "product":"NIR Intelligence",
      "kind":"nir-intelligence-local-backup",
      "version":1,
      "collections":{
        "vocabulary":[
          {"id":"shared-1","term":"newer cloud value","createdAt":"2026-02-01T00:00:00.000Z"}
        ]
      }
    }
    ''';

    await store.importBackup(backup, notifyCloud: false);

    expect((await store.getItems()).single['term'], 'newer cloud value');
    expect(notifications, 0);
  });

  test('backup restore rejects unrelated or unsupported backup files', () async {
    final store = NironLocalStore();
    await expectLater(
      store.importBackup('{"product":"Other","kind":"other","version":1,"collections":{}}'),
      throwsA(isA<FormatException>()),
    );
  });

  test('preserves vocabulary set metadata and adaptive difficulty in existing local records', () async {
    final store = NironLocalStore();
    await store.addVocabulary({
      'word': 'allocate',
      'meaning': 'distribute resources',
      'set': 'Academic Resource Management',
    }, cefr: 'B2');
    await store.recordPractice(
      kind: 'meaning-drill',
      itemId: (await store.getItems()).single['id'].toString(),
      category: 'Meaning recall',
      correct: true,
      adaptiveLevelAfter: 3,
      adaptiveRunAfter: 1,
    );

    final item = (await store.getItems()).single;
    final log = await store.getPracticeLog(kind: 'meaning-drill');
    expect(item['set'], 'Academic Resource Management');
    expect(log.single['adaptiveLevelAfter'], 3);
    expect(log.single['adaptiveRunAfter'], 1);
  });

  test('stores selected wrong vocabulary distractor IDs for future confusable-word insights', () async {
    final store = NironLocalStore();
    await store.recordPractice(
      kind: 'meaning-drill',
      itemId: 'affect-id',
      category: 'Meaning recall',
      correct: false,
      answer: 'a result',
      confusedWithId: 'effect-id',
    );

    final log = await store.getPracticeLog(kind: 'meaning-drill');
    expect(log.single['itemId'], 'affect-id');
    expect(log.single['confusedWithId'], 'effect-id');
    expect(log.single['correct'], isFalse);
  });


}
