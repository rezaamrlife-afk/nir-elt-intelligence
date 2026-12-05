import 'package:flutter_test/flutter_test.dart';
import 'package:nir_academy_ai/features/nirev/nirev_assessment_logic.dart';

void main() {
  group('NirevAssessmentLogic', () {
    test('CEFR boundaries match Progress milestones', () {
      expect(NirevAssessmentLogic.cefrForScore(39.99), 'A1');
      expect(NirevAssessmentLogic.cefrForScore(40), 'A2');
      expect(NirevAssessmentLogic.cefrForScore(55), 'B1');
      expect(NirevAssessmentLogic.cefrForScore(70), 'B2');
      expect(NirevAssessmentLogic.cefrForScore(80), 'C1');
      expect(NirevAssessmentLogic.cefrForScore(90), 'C2');
      expect(NirevAssessmentLogic.gapToNextLevel(55), 15);
      expect(NirevAssessmentLogic.gapToNextLevel(95), 0);
    });

    test('multiple-choice keys accept letters and exact option text', () {
      final byLetter = {
        'type': 'multiple-choice',
        'options': ['A) Incorrect', 'B) Correct', 'C) Also incorrect'],
        'correctAnswer': 'B',
      };
      expect(NirevAssessmentLogic.normalizeCorrectAnswer(byLetter), 'B) Correct');
      expect(NirevAssessmentLogic.isCorrectChoice('B) Correct', byLetter), isTrue);
      expect(NirevAssessmentLogic.isCorrectChoice('A) Incorrect', byLetter), isFalse);

      final byText = {
        'type': 'multiple_choice',
        'options': ['Option one', 'Option two'],
        'correctAnswer': 'Option two',
      };
      expect(NirevAssessmentLogic.normalizeCorrectAnswer(byText), 'Option two');
    });

    test('invalid or missing objective answer keys are rejected', () {
      expect(
        NirevAssessmentLogic.normalizeCorrectAnswer({
          'type': 'multiple-choice',
          'options': ['A', 'B'],
          'correctAnswer': 'C',
        }),
        isNull,
      );
      expect(
        NirevAssessmentLogic.normalizeCorrectAnswer({
          'type': 'short-answer',
          'correctAnswer': '  ',
        }),
        isNull,
      );
    });

    test('Writing score requires all four valid criterion scores', () {
      final criteria = {
        'task_achievement': {'score': 80, 'band': 7.0, 'feedback': 'Good task response.'},
        'coherence_cohesion': {'score': 70, 'band': 6.5, 'feedback': 'Ideas are linked.'},
        'lexical_resource': {'score': 75, 'band': 7.0, 'feedback': 'Good range.'},
        'grammatical_range_accuracy': {'score': 65, 'band': 6.0, 'feedback': 'Review complex forms.'},
      };
      expect(NirevAssessmentLogic.writingScore(criteria), 72.5);
      expect(NirevAssessmentLogic.writingBandEstimate(criteria), '6.5');
      expect(NirevAssessmentLogic.writingFeedbackComplete(criteria), isTrue);
      expect(NirevAssessmentLogic.writingBandEstimate({
        'task_achievement': {'band': 6.2},
        'coherence_cohesion': {'band': 6.5},
        'lexical_resource': {'band': 7.0},
        'grammatical_range_accuracy': {'band': 6.0},
      }), isNull);
      expect(NirevAssessmentLogic.writingFeedbackComplete({'task_achievement': {'feedback': 'Only one'}}), isFalse);
      expect(
        NirevAssessmentLogic.writingScore({
          'task_achievement': {'score': 80},
        }),
        isNull,
      );
    });

    test('question types are normalized safely', () {
      expect(NirevAssessmentLogic.normalizeQuestionType('mcq'), 'multiple-choice');
      expect(NirevAssessmentLogic.normalizeQuestionType('multiple_choice'), 'multiple-choice');
      expect(NirevAssessmentLogic.normalizeQuestionType('long-answer'), 'essay');
    });
  });
}
