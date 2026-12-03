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
}
