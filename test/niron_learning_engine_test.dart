import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:nir_academy_ai/services/niron_learning_engine.dart';

void main() {
  group('NironLearningEngine vocabulary mastery', () {
    test('combines spaced recall, context accuracy and productive use', () {
      final item = {
        'srs': {'intervalDays': 21, 'repetitions': 3},
        'context': {'correct': 2, 'incorrect': 1},
        'production': {'attempts': 1, 'correct': 1},
      };

      expect(NironLearningEngine.vocabularyMastery(item), 81);
      expect(NironLearningEngine.vocabularyStage(item), 4);
    });

    test('does not mark a word mastered from recognition alone', () {
      final item = {
        'srs': {'intervalDays': 5, 'repetitions': 2},
        'context': {'correct': 0, 'incorrect': 0},
        'production': {'attempts': 0, 'correct': 0},
      };

      expect(NironLearningEngine.vocabularyStage(item), 1);
      expect(NironLearningEngine.vocabularyMastery(item), lessThan(60));
    });
  });

  group('NironLearningEngine context feedback', () {
    test('detects known learner patterns and saved vocabulary use', () {
      final feedback = NironLearningEngine.contextFeedback(
        sentence: 'I am agree with this sustainable idea because it helps people.',
        cefrLevel: 'B2',
        vocabulary: [
          {'term': 'sustainable'},
        ],
      );

      expect(feedback, contains('I am agree'));
      expect(feedback, contains('Saved vocabulary used: sustainable'));
      expect(feedback, contains('because'));
      expect(feedback, contains('no AI model'));
    });

    test('does not claim a CEFR or IELTS score', () {
      final feedback = NironLearningEngine.contextFeedback(
        sentence: 'This is a clear and complete example sentence.',
        cefrLevel: 'C1',
        vocabulary: const [],
      );

      expect(feedback, isNot(contains('CEFR score:')));
      expect(feedback, isNot(contains('IELTS score:')));
    });
  });

  group('NironLearningEngine adaptive coach', () {
    test('prioritises due vocabulary and does not count production self-ratings as scored evidence', () {
      final now = DateTime.now();
      final advice = NironLearningEngine.adaptiveCoachAdvice(
        vocabulary: [
          {
            'term': 'resilient',
            'stage': 1,
            'reviews': 1,
            'dueAt': now.subtract(const Duration(hours: 1)).toIso8601String(),
          },
        ],
        practiceLog: [
          {'kind': 'production', 'category': 'Sentence production', 'correct': false},
          {'kind': 'production', 'category': 'Sentence production', 'correct': false},
          {'kind': 'production', 'category': 'Sentence production', 'correct': false},
        ],
        cefrTarget: 'B2',
        ieltsTarget: '7',
      );

      expect(advice, contains('Review 1 due word'));
      expect(advice, contains('resilient'));
      expect(advice, contains('No category currently meets the minimum'));
      expect(advice, isNot(contains('Sentence production:')));
    });

    test('asks for evidence when the learner has no saved learning records', () {
      final advice = NironLearningEngine.adaptiveCoachAdvice(
        vocabulary: const [],
        practiceLog: const [],
        cefrTarget: 'B1',
        ieltsTarget: '6.5',
      );

      expect(advice, contains('not enough learning evidence'));
      expect(advice, contains('save useful words'));
    });
  });
  group('NironLearningEngine retention forecast', () {
    test('matches the original NIRON forgetting-curve estimate', () {
      final now = DateTime(2026, 12, 3, 12);
      final item = {
        'term': 'resilient',
        'lastReviewedAt': now.subtract(const Duration(days: 10)).toIso8601String(),
        'srs': {'repetitions': 2, 'intervalDays': 10, 'lapses': 0},
      };

      expect(
        NironLearningEngine.retentionEstimate(item, at: now),
        closeTo(0.9, 0.000001),
      );
    });

    test('ranks due and repeated-lapse vocabulary ahead without changing due dates', () {
      final now = DateTime(2026, 12, 3, 12);
      final dueAt = now.subtract(const Duration(days: 2)).toIso8601String();
      final futureAt = now.add(const Duration(days: 3)).toIso8601String();
      final items = [
        {
          'id': 'low-risk',
          'term': 'steady',
          'createdAt': now.subtract(const Duration(days: 1)).toIso8601String(),
          'lastReviewedAt': now.subtract(const Duration(hours: 1)).toIso8601String(),
          'dueAt': futureAt,
          'srs': {'repetitions': 3, 'intervalDays': 30, 'lapses': 0},
        },
        {
          'id': 'high-risk',
          'term': 'fragile',
          'createdAt': now.subtract(const Duration(days: 30)).toIso8601String(),
          'lastReviewedAt': now.subtract(const Duration(days: 30)).toIso8601String(),
          'dueAt': dueAt,
          'srs': {'repetitions': 0, 'intervalDays': 1, 'lapses': 2},
          'context': {'correct': 0, 'incorrect': 3},
        },
      ];

      final forecast = NironLearningEngine.retentionForecast(items, at: now);

      expect(forecast.first['id'], 'high-risk');
      expect(forecast.first['due'], isTrue);
      expect(forecast.first['reason'], contains('forgotten'));
      expect(items.last['dueAt'], dueAt);
    });

    test('does not invent retention for a word that has never been reviewed', () {
      expect(
        NironLearningEngine.retentionEstimate({
          'createdAt': DateTime(2026, 12, 1).toIso8601String(),
          'srs': {'repetitions': 0, 'intervalDays': 0},
        }, at: DateTime(2026, 12, 3)),
        isNull,
      );
    });
  });

  group('NironLearningEngine confusable words', () {
    test('aggregates repeated incorrect distractor choices in either direction', () {
      final vocabulary = [
        {'id': 'a', 'term': 'affect', 'meaning': 'to influence'},
        {'id': 'b', 'term': 'effect', 'meaning': 'a result'},
        {'id': 'c', 'term': 'efficient', 'meaning': 'working without waste'},
      ];
      final log = [
        {'kind': 'meaning-drill', 'itemId': 'a', 'confusedWithId': 'b', 'correct': false},
        {'kind': 'meaning-drill', 'itemId': 'b', 'confusedWithId': 'a', 'correct': false},
        {'kind': 'meaning-drill', 'itemId': 'a', 'confusedWithId': 'c', 'correct': false},
        {'kind': 'meaning-drill', 'itemId': 'a', 'confusedWithId': 'b', 'correct': true},
      ];

      final pairs = NironLearningEngine.confusableWordPairs(
        vocabulary: vocabulary,
        practiceLog: log,
      );

      expect(pairs, hasLength(1));
      expect(pairs.single['count'], 2);
      expect(pairs.single['firstMeaning'], isNotEmpty);
      expect(pairs.single['secondMeaning'], isNotEmpty);
    });

    test('ignores legacy records without selected distractor IDs', () {
      final pairs = NironLearningEngine.confusableWordPairs(
        vocabulary: const [
          {'id': 'a', 'term': 'affect'},
          {'id': 'b', 'term': 'effect'},
        ],
        practiceLog: const [
          {'kind': 'meaning-drill', 'itemId': 'a', 'correct': false},
          {'kind': 'meaning-drill', 'itemId': 'a', 'correct': false},
        ],
      );

      expect(pairs, isEmpty);
    });
  });

  group('NironLearningEngine weak-point trends', () {
    test('detects a meaningful 14-day accuracy decline only with enough evidence', () {
      final now = DateTime(2026, 12, 3, 12);
      final log = <Map<String, dynamic>>[];
      for (var i = 0; i < 6; i++) {
        log.add({
          'kind': 'vocabulary-review',
          'correct': true,
          'createdAt': now.subtract(Duration(days: 20, hours: i)).toIso8601String(),
        });
        log.add({
          'kind': 'vocabulary-review',
          'correct': false,
          'createdAt': now.subtract(Duration(days: 2, hours: i)).toIso8601String(),
        });
      }

      final findings = NironLearningEngine.weakPointTrends(
        vocabulary: const [],
        practiceLog: log,
        at: now,
      );

      expect(findings, isNotEmpty);
      expect(findings.first['title'], 'Recall accuracy is slipping');
      expect(findings.first['module'], 'learningLab');
    });

    test('does not diagnose a trend below the original six-answer threshold', () {
      final now = DateTime(2026, 12, 3, 12);
      final log = <Map<String, dynamic>>[];
      for (var i = 0; i < 5; i++) {
        log.add({
          'kind': 'grammar',
          'correct': true,
          'createdAt': now.subtract(Duration(days: 20, hours: i)).toIso8601String(),
        });
        log.add({
          'kind': 'grammar',
          'correct': false,
          'createdAt': now.subtract(Duration(days: 2, hours: i)).toIso8601String(),
        });
      }

      expect(
        NironLearningEngine.weakPointTrends(
          vocabulary: const [],
          practiceLog: log,
          at: now,
        ),
        isEmpty,
      );
    });
  });


  group('NIRON adaptive drill parity', () {
    final vocabulary = <Map<String, dynamic>>[
      {'id': 'w1', 'term': 'allocate', 'meaning': 'to distribute resources', 'pos': 'verb', 'cefr': 'B2', 'example': 'They allocate funds.', 'collocations': ['allocate resources', 'allocate funds']},
      {'id': 'w2', 'term': 'assign', 'meaning': 'to give a task to someone', 'pos': 'verb', 'cefr': 'B2', 'collocations': ['assign responsibility', 'assign a task']},
      {'id': 'w3', 'term': 'distribute', 'meaning': 'to share something among people', 'pos': 'verb', 'cefr': 'B2', 'collocations': ['distribute evenly', 'distribute among']},
      {'id': 'w4', 'term': 'scarce', 'meaning': 'not available in sufficient quantity', 'pos': 'adjective', 'cefr': 'B2', 'collocations': ['scarce resources', 'scarce supply']},
      {'id': 'w5', 'term': 'abundant', 'meaning': 'existing in large quantities', 'pos': 'adjective', 'cefr': 'B2', 'collocations': ['abundant evidence', 'abundant in']},
    ];

    test('difficulty rises after two correct answers and falls after one miss', () {
      final first = NironLearningEngine.nextAdaptiveState(
        practiceLog: const [],
        kind: 'meaning-drill',
        correct: true,
      );
      expect(first, {'level': 2, 'run': 1});

      final second = NironLearningEngine.nextAdaptiveState(
        practiceLog: [
          {'kind': 'meaning-drill', 'adaptiveLevelAfter': 2, 'adaptiveRunAfter': 1},
        ],
        kind: 'meaning-drill',
        correct: true,
      );
      expect(second, {'level': 3, 'run': 0});

      final lowered = NironLearningEngine.nextAdaptiveState(
        practiceLog: [
          {'kind': 'meaning-drill', 'adaptiveLevelAfter': 3, 'adaptiveRunAfter': 0},
        ],
        kind: 'meaning-drill',
        correct: false,
      );
      expect(lowered, {'level': 2, 'run': 0});
    });

    test('restores the latest difficulty independently for each drill type', () {
      final log = [
        {'kind': 'collocation-drill', 'adaptiveLevelAfter': 4, 'adaptiveRunAfter': 1},
        {'kind': 'meaning-drill', 'adaptiveLevelAfter': 3, 'adaptiveRunAfter': 0},
      ];

      expect(NironLearningEngine.adaptiveState(log, 'collocation-drill'),
          {'level': 4, 'run': 1});
      expect(NironLearningEngine.adaptiveState(log, 'meaning-drill'),
          {'level': 3, 'run': 0});
    });

    test('meaning questions use level-based distractors and avoid recent words', () {
      final question = NironLearningEngine.nextAdaptiveQuestion(
        vocabulary: vocabulary,
        practiceLog: const [
          {'kind': 'meaning-drill', 'adaptiveLevelAfter': 4, 'adaptiveRunAfter': 0},
        ],
        mode: 'meaning',
        recentItemIds: const {'w1'},
        random: math.Random(7),
      );

      expect(question, isNotNull);
      expect(question!['kind'], 'meaning-drill');
      expect(question['level'], 4);
      expect(question['targetId'], isNot('w1'));
      expect((question['options'] as List), hasLength(4));
      expect(
        (question['options'] as List).map((option) => option['id']).toSet(),
        contains(question['correctId']),
      );
    });

    test('collocation questions blank a real phrase component and provide a key', () {
      final question = NironLearningEngine.nextAdaptiveQuestion(
        vocabulary: vocabulary,
        practiceLog: const [],
        mode: 'collocation',
        random: math.Random(3),
      );

      expect(question, isNotNull);
      expect(question!['kind'], 'collocation-drill');
      expect(question['prompt'], contains('_____'));
      expect(question['correctLabel'], isNotEmpty);
      expect((question['options'] as List).length, greaterThanOrEqualTo(2));
      expect(
        (question['options'] as List).map((option) => option['id']).toSet(),
        contains(question['correctId']),
      );
    });

    test('does not create a question without four meaningful vocabulary records', () {
      expect(
        NironLearningEngine.nextAdaptiveQuestion(
          vocabulary: vocabulary.take(3).toList(),
          practiceLog: const [],
          random: math.Random(1),
        ),
        isNull,
      );
    });
  });


}
