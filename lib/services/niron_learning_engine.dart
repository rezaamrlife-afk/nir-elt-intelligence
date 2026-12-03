import 'dart:math' as math;

/// Local learning intelligence adapted from the original NIRON Learning Lab
/// and Adaptive Coach. It uses only NIR Intelligence-owned learning records;
/// it does not call a provider API or modify the standalone NIRON app.
class NironLearningEngine {
  NironLearningEngine._();

  /// Mirrors NIRON Learning Lab's evidence-based mastery calculation.
  /// This is a local learning indicator, not an official CEFR or IELTS score.
  static int vocabularyMastery(Map<String, dynamic> item) {
    final srs = item['srs'] is Map
        ? Map<String, dynamic>.from(item['srs'] as Map)
        : <String, dynamic>{};
    final context = item['context'] is Map
        ? Map<String, dynamic>.from(item['context'] as Map)
        : <String, dynamic>{};
    final production = item['production'] is Map
        ? Map<String, dynamic>.from(item['production'] as Map)
        : <String, dynamic>{};
    final interval = (srs['intervalDays'] as num?)?.toDouble() ?? 0;
    final contextCorrect = (context['correct'] as num?)?.toInt() ?? 0;
    final contextIncorrect = (context['incorrect'] as num?)?.toInt() ?? 0;
    final productionCorrect = (production['correct'] as num?)?.toInt() ?? 0;
    final recall = math.min(1.0, math.log(1 + interval) / math.log(31)) * 60;
    final contextual = math.max(0, math.min(20, contextCorrect * 10 - contextIncorrect * 3));
    final productive = math.min(20, productionCorrect * 10);
    return (recall + contextual + productive).round();
  }

  /// NIRON's five-stage pathway: recognition through consolidated use.
  static int vocabularyStage(Map<String, dynamic> item) {
    final srs = item['srs'] is Map
        ? Map<String, dynamic>.from(item['srs'] as Map)
        : <String, dynamic>{};
    final context = item['context'] is Map
        ? Map<String, dynamic>.from(item['context'] as Map)
        : <String, dynamic>{};
    final production = item['production'] is Map
        ? Map<String, dynamic>.from(item['production'] as Map)
        : <String, dynamic>{};
    final interval = (srs['intervalDays'] as num?)?.toDouble() ?? 0;
    final repetitions = (srs['repetitions'] as num?)?.toInt() ?? 0;
    final contextCorrect = (context['correct'] as num?)?.toInt() ?? 0;
    final productionCorrect = (production['correct'] as num?)?.toInt() ?? 0;
    if (productionCorrect > 0 && interval >= 21) return 4;
    if (productionCorrect > 0) return 3;
    if (repetitions >= 3 && contextCorrect >= 1) return 2;
    if (repetitions >= 1 || contextCorrect >= 1) return 1;
    return 0;
  }

  static String contextFeedback({
    required String sentence,
    required String cefrLevel,
    required List<Map<String, dynamic>> vocabulary,
  }) {
    final text = sentence.trim();
    final words = RegExp(r"[A-Za-z]+(?:['’][A-Za-z]+)?")
        .allMatches(text)
        .map((match) => match.group(0)!)
        .toList();
    final findings = <String>[];

    if (RegExp(r'^[a-z]').hasMatch(text)) {
      findings.add('Capitalisation: begin the sentence with a capital letter.');
    }
    if (text.isNotEmpty && !RegExp(r'[.!?]["’”]?$').hasMatch(text)) {
      findings.add('Punctuation: add an appropriate final punctuation mark.');
    }
    if (words.length < 5) {
      findings.add('Development: this is a very short sample; add detail so grammar and vocabulary can be reviewed in context.');
    }

    final patterns = <({RegExp pattern, String note})>[
      (pattern: RegExp(r'\bI\s+am\s+agree\b', caseSensitive: false), note: 'Use “I agree”, not “I am agree”.'),
      (pattern: RegExp(r'\bmore\s+better\b', caseSensitive: false), note: 'Avoid double comparison: use “better”.'),
      (pattern: RegExp(r'\bdiscuss\s+about\b', caseSensitive: false), note: '“Discuss” takes a direct object: remove “about”.'),
      (pattern: RegExp(r'\bdepend\s+of\b', caseSensitive: false), note: 'The usual collocation is “depend on”.'),
      (pattern: RegExp(r'\binformations\b', caseSensitive: false), note: '“Information” is uncountable; do not add -s.'),
      (pattern: RegExp(r'\badvices\b', caseSensitive: false), note: '“Advice” is uncountable; use “some advice” or “pieces of advice”.'),
      (pattern: RegExp(r'\bpeople\s+is\b', caseSensitive: false), note: '“People” is plural and normally takes “are”.'),
      (pattern: RegExp(r'\bthere\s+is\s+(?:many|several|a\s+lot\s+of)\b', caseSensitive: false), note: 'Check subject–verb agreement; a plural subject normally takes “there are”.'),
      (pattern: RegExp(r'\bdid\s+not\s+[A-Za-z]+ed\b', caseSensitive: false), note: 'After “did not”, use the base form of the verb.'),
      (pattern: RegExp(r'\bsince\s+\d+\s+(?:days?|weeks?|months?|years?)\b', caseSensitive: false), note: 'For a duration, use “for”; use “since” with a starting point.'),
    ];
    for (final item in patterns) {
      final match = item.pattern.firstMatch(text);
      if (match != null) {
        findings.add('“${match.group(0)}”: ${item.note}');
      }
    }

    final connectors = RegExp(
      r'\b(because|although|however|therefore|while|whereas|moreover|nevertheless|as a result)\b',
      caseSensitive: false,
    ).allMatches(text).map((match) => match.group(0)!.toLowerCase()).toSet();
    final usedWords = <String>[];
    for (final item in vocabulary) {
      final term = (item['term'] ?? '').toString().trim();
      if (term.isEmpty) continue;
      final escaped = RegExp.escape(term).replaceAll(r'\ ', r'\s+');
      if (RegExp('\\b$escaped(?:s|es|ed|d|ing)?\\b', caseSensitive: false).hasMatch(text)) {
        usedWords.add(term);
      }
    }

    final out = StringBuffer()
      ..writeln('Context Practice feedback')
      ..writeln('Target level: $cefrLevel · Sample length: ${words.length} words')
      ..writeln();
    if (findings.isEmpty) {
      out.writeln('No issue from the built-in pattern checks was detected. This is not a complete grammar assessment.');
    } else {
      out.writeln('Review points');
      for (final finding in findings) {
        out.writeln('• $finding');
      }
    }
    out.writeln();
    out.writeln('Context and vocabulary');
    if (usedWords.isEmpty) {
      out.writeln('No saved Learning Lab word was detected in this sample. Try using one saved word in a new sentence.');
    } else {
      out.writeln('Saved vocabulary used: ${usedWords.join(', ')}.');
    }
    out.writeln(connectors.isEmpty
        ? 'No clear linking expression was detected. Where appropriate, connect ideas with a linker such as “although”, “because” or “therefore”.'
        : 'Linking expressions detected: ${connectors.join(', ')}.');
    out.writeln();
    out.writeln('Next practice');
    out.writeln(findings.isEmpty
        ? 'Write a second sentence using one saved vocabulary item and a linking expression.'
        : 'Rewrite the sentence, applying the review points above, then compare the two versions.');
    out.writeln();
    out.write('Method note: local rule and vocabulary-pattern checks only; no AI model, CEFR score or IELTS score was generated.');
    return out.toString();
  }

  static String adaptiveCoachAdvice({
    required List<Map<String, dynamic>> vocabulary,
    required List<Map<String, dynamic>> practiceLog,
    required String cefrTarget,
    required String ieltsTarget,
  }) {
    final now = DateTime.now();
    final due = vocabulary.where((item) {
      final dueAt = DateTime.tryParse((item['dueAt'] ?? '').toString());
      return dueAt == null || !dueAt.isAfter(now);
    }).toList()
      ..sort((a, b) {
        final da = DateTime.tryParse((a['dueAt'] ?? '').toString()) ?? DateTime.fromMillisecondsSinceEpoch(0);
        final db = DateTime.tryParse((b['dueAt'] ?? '').toString()) ?? DateTime.fromMillisecondsSinceEpoch(0);
        return da.compareTo(db);
      });
    final mastered = vocabulary.where((item) => ((item['stage'] as num?)?.toInt() ?? 0) >= 4).length;

    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final row in practiceLog) {
      final category = (row['category'] ?? row['kind'] ?? 'Other').toString();
      grouped.putIfAbsent(category, () => []).add(row);
    }
    final weakAreas = <({String category, int attempts, int correct, int accuracy})>[];
    for (final entry in grouped.entries) {
      final scored = entry.value.where((row) => row['correct'] is bool && row['kind'] != 'production').toList();
      if (scored.length < 3) continue;
      final correct = scored.where((row) => row['correct'] == true).length;
      final accuracy = (correct * 100 / scored.length).round();
      if (accuracy < 70) {
        weakAreas.add((category: entry.key, attempts: scored.length, correct: correct, accuracy: accuracy));
      }
    }
    weakAreas.sort((a, b) => a.accuracy.compareTo(b.accuracy));

    final out = StringBuffer()
      ..writeln('NIRON Adaptive Coach · Local learning plan')
      ..writeln('Targets: CEFR $cefrTarget · IELTS $ieltsTarget')
      ..writeln('Evidence: ${vocabulary.length} saved words · ${due.length} due · $mastered mastered · ${practiceLog.length} practice records')
      ..writeln();
    if (vocabulary.isEmpty && practiceLog.isEmpty) {
      out.writeln('There is not enough learning evidence yet.');
      out.writeln('Immediate task: generate a small vocabulary set, save useful words to Learning Lab, and complete a few practice items.');
      out.writeln('Why: the coach needs your own review and practice records before it can identify priorities.');
    } else {
      out.writeln('Priority 1 · Immediate task');
      if (due.isNotEmpty) {
        final names = due.take(5).map((item) => (item['term'] ?? 'saved word').toString()).join(', ');
        out.writeln('Review ${due.length} due word(s), starting with: $names.');
      } else if (weakAreas.isNotEmpty) {
        final area = weakAreas.first;
        out.writeln('Practise “${area.category}” with a short focused session. Current evidence: ${area.correct}/${area.attempts} correct (${area.accuracy}%).');
      } else {
        out.writeln('Complete a short Context Practice or Grammar Lab session to build more evidence.');
      }

      out.writeln();
      out.writeln('Priority 2 · Review recommendation');
      if (due.isNotEmpty) {
        out.writeln('Clear the due queue before adding a large number of new words. The due dates come from your local NIRON-style spaced-repetition schedule.');
      } else if (vocabulary.isNotEmpty) {
        final leastReviewed = vocabulary.toList()
          ..sort((a, b) => ((a['reviews'] as num?)?.toInt() ?? 0).compareTo((b['reviews'] as num?)?.toInt() ?? 0));
        out.writeln('Use “${leastReviewed.first['term'] ?? 'a saved word'}” in an original sentence to strengthen productive recall.');
      } else {
        out.writeln('Save and review vocabulary so a spaced-repetition queue can be built.');
      }

      out.writeln();
      out.writeln('Priority 3 · Evidence-based focus');
      if (weakAreas.isNotEmpty) {
        for (final area in weakAreas.take(3)) {
          out.writeln('• ${area.category}: ${area.accuracy}% accuracy from ${area.attempts} scored attempts. Treat this as an early signal, not a level diagnosis.');
        }
      } else {
        out.writeln('No category currently meets the minimum of 3 scored attempts with accuracy below 70%. Continue practising to collect reliable evidence.');
      }
      out.writeln();
      out.writeln('Mastery evidence');
      out.writeln('$mastered of ${vocabulary.length} saved words have reached the local consolidated stage. Mastery here describes this Learning Lab schedule only; it is not an official CEFR or IELTS result.');
    }
    out.writeln();
    out.write('Method note: recommendations are calculated locally from NIR Intelligence learning records. No AI model or external service was called.');
    return out.toString();
  }
}
