/// Pure assessment rules for the NIREV workspace in NIR Intelligence.
/// This file is intentionally separate from the standalone NIREV application.
class NirevAssessmentLogic {
  NirevAssessmentLogic._();

  static const Map<String, double> cefrMilestones = {
    'A1': 0,
    'A2': 40,
    'B1': 55,
    'B2': 70,
    'C1': 80,
    'C2': 90,
  };

  static const List<String> writingCriteria = [
    'task_achievement',
    'coherence_cohesion',
    'lexical_resource',
    'grammatical_range_accuracy',
  ];

  static String cefrForScore(double score) {
    if (score >= 90) return 'C2';
    if (score >= 80) return 'C1';
    if (score >= 70) return 'B2';
    if (score >= 55) return 'B1';
    if (score >= 40) return 'A2';
    return 'A1';
  }

  static String? nextCefr(String current) {
    const order = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];
    final index = order.indexOf(current);
    return index < 0 || index == order.length - 1 ? null : order[index + 1];
  }

  static double gapToNextLevel(double score) {
    final next = nextCefr(cefrForScore(score));
    if (next == null) return 0;
    return (cefrMilestones[next]! - score).clamp(0, 100).toDouble();
  }

  static String normalizeQuestionType(dynamic value) {
    final type = (value ?? 'short-answer').toString().trim().toLowerCase();
    if (type == 'mcq' || type == 'multiple_choice' || type == 'multiple choice') {
      return 'multiple-choice';
    }
    if (type == 'long-answer' || type == 'long_answer' || type == 'essay') {
      return 'essay';
    }
    return type.isEmpty ? 'short-answer' : type;
  }

  /// Resolves an answer key expressed as an option letter or full option text.
  static String? normalizeCorrectAnswer(Map<String, dynamic> question) {
    final raw = (question['correctAnswer'] ?? question['acceptedAnswer'] ?? '')
        .toString()
        .trim();
    if (raw.isEmpty) return null;

    if (normalizeQuestionType(question['type']) == 'multiple-choice') {
      final options = question['options'];
      if (options is! List || options.length < 2) return null;
      final letter = RegExp(r'^([A-D])(?:[\s).:-]|$)', caseSensitive: false)
          .firstMatch(raw)
          ?.group(1)
          ?.toUpperCase();
      if (letter != null) {
        final index = letter.codeUnitAt(0) - 65;
        if (index < options.length) return options[index].toString().trim();
      }
      for (final option in options) {
        final text = option.toString().trim();
        if (text.toLowerCase() == raw.toLowerCase()) return text;
      }
      return null;
    }
    return raw;
  }

  static bool isCorrectChoice(String response, Map<String, dynamic> question) {
    final key = normalizeCorrectAnswer(question);
    return key != null && response.trim().toLowerCase() == key.toLowerCase();
  }

  static Map<String, double>? writingCriterionScores(dynamic rawCriteria) {
    if (rawCriteria is! Map) return null;
    final scores = <String, double>{};
    for (final name in writingCriteria) {
      final raw = rawCriteria[name];
      final value = raw is Map ? raw['score'] : raw;
      final score = value is num ? value.toDouble() : double.tryParse('$value');
      if (score == null || !score.isFinite || score < 0 || score > 100) {
        return null;
      }
      scores[name] = score;
    }
    return scores;
  }

  static bool writingFeedbackComplete(dynamic rawCriteria) {
    if (rawCriteria is! Map) return false;
    for (final name in writingCriteria) {
      final raw = rawCriteria[name];
      if (raw is! Map || (raw['feedback'] ?? '').toString().trim().isEmpty) {
        return false;
      }
    }
    return true;
  }

  static double? writingScore(dynamic rawCriteria) {
    final scores = writingCriterionScores(rawCriteria);
    if (scores == null) return null;
    return scores.values.reduce((a, b) => a + b) / scores.length;
  }

  /// Returns an indicative half-band average from the four AI-assessed
  /// IELTS-style criterion bands. It is not an official IELTS result.
  static String? writingBandEstimate(dynamic rawCriteria) {
    if (rawCriteria is! Map) return null;
    final bands = <double>[];
    for (final name in writingCriteria) {
      final raw = rawCriteria[name];
      final value = raw is Map ? raw['band'] : null;
      final band = value is num ? value.toDouble() : double.tryParse('$value');
      if (band == null || !band.isFinite || band < 0 || band > 9 || (band * 2) % 1 != 0) return null;
      bands.add(band);
    }
    final average = bands.reduce((a, b) => a + b) / bands.length;
    return ((average * 2).round() / 2).toStringAsFixed(1);
  }
}
