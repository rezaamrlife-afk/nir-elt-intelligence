import 'dart:math' as math;

/// Local learning intelligence adapted from the original NIRON Learning Lab
/// and Adaptive Coach. It uses only NIR Intelligence-owned learning records;
/// it does not call a provider API or modify the standalone NIRON app.
class NironLearningEngine {
  NironLearningEngine._();


  static const List<String> _adaptivePrepositions = [
    'in', 'on', 'at', 'for', 'to', 'of', 'with', 'by',
    'from', 'about', 'into', 'over',
  ];

  static List<String> _adaptiveCollocations(Map<String, dynamic> item) {
    final raw = item['collocations'];
    if (raw is List) {
      return raw.map((value) => value.toString().trim())
          .where((value) => value.isNotEmpty).toList();
    }
    if (raw is String) {
      return raw.split(RegExp(r'[,;|\n]'))
          .map((value) => value.trim())
          .where((value) => value.isNotEmpty).toList();
    }
    return [];
  }

  /// Reads the last persisted difficulty state for one drill type.
  /// The state lives in the existing practice log, so no parallel store or
  /// migration is required and existing records remain untouched.
  static Map<String, int> adaptiveState(
    List<Map<String, dynamic>> practiceLog,
    String kind,
  ) {
    for (final row in practiceLog) {
      if (row['kind'] != kind || row['adaptiveLevelAfter'] == null) continue;
      return {
        'level': ((row['adaptiveLevelAfter'] as num?)?.toInt() ?? 2).clamp(1, 5).toInt(),
        'run': ((row['adaptiveRunAfter'] as num?)?.toInt() ?? 0).clamp(0, 1).toInt(),
      };
    }
    return {'level': 2, 'run': 0};
  }

  /// Applies NIRON's two-correct-to-raise / one-miss-to-lower rule.
  static Map<String, int> nextAdaptiveState({
    required List<Map<String, dynamic>> practiceLog,
    required String kind,
    required bool correct,
  }) {
    final current = adaptiveState(practiceLog, kind);
    var level = current['level'] ?? 2;
    var run = current['run'] ?? 0;
    if (correct) {
      run++;
      if (run >= 2) {
        level = math.min(5, level + 1).toInt();
        run = 0;
      }
    } else {
      level = math.max(1, level - 1).toInt();
      run = 0;
    }
    return {'level': level, 'run': run};
  }

  /// Builds an original-style adaptive meaning or collocation question.
  /// The returned question is pure data; callers decide when to persist an
  /// answer. Random can be seeded in tests and to keep a rendered question
  /// stable while a learner selects an option.
  static Map<String, dynamic>? nextAdaptiveQuestion({
    required List<Map<String, dynamic>> vocabulary,
    required List<Map<String, dynamic>> practiceLog,
    String mode = 'mixed',
    Set<String> recentItemIds = const {},
    math.Random? random,
    DateTime? at,
  }) {
    final rng = random ?? math.Random();
    final now = at ?? DateTime.now();
    final words = vocabulary.where((item) =>
      (item['id'] ?? '').toString().isNotEmpty &&
      (item['term'] ?? '').toString().trim().isNotEmpty &&
      (item['meaning'] ?? '').toString().trim().isNotEmpty).toList();
    if (words.length < 4) return null;

    final recent = practiceLog.take(30).toList();
    final meaningHistory = recent.where((row) => row['kind'] == 'meaning-drill').toList();
    final collocationHistory = recent.where((row) => row['kind'] == 'collocation-drill').toList();
    final accuracy = (List<Map<String, dynamic>> rows) => rows.isEmpty
        ? 0.0
        : rows.where((row) => row['correct'] == true).length / rows.length;

    var kind = mode == 'collocation' ? 'collocation-drill' : 'meaning-drill';
    if (mode == 'mixed') {
      final collocationsAreWeaker = meaningHistory.length >= 4 &&
          collocationHistory.length >= 4 &&
          accuracy(collocationHistory) < accuracy(meaningHistory);
      final collocationProbability = collocationsAreWeaker ? 0.6 : 0.35;
      if (rng.nextDouble() < collocationProbability &&
          words.any((item) => _adaptiveCollocations(item).isNotEmpty)) {
        kind = 'collocation-drill';
      }
    }

    List<Map<String, dynamic>> pool = kind == 'collocation-drill'
        ? words.where((item) => _adaptiveCollocations(item).isNotEmpty).toList()
        : words;
    if (pool.isEmpty && kind == 'collocation-drill') {
      kind = 'meaning-drill';
      pool = words;
    }
    if (pool.isEmpty) return null;

    final eligible = pool.where((item) => !recentItemIds.contains(item['id'].toString())).toList();
    if (eligible.isNotEmpty) pool = eligible;

    var level = adaptiveState(practiceLog, kind)['level'] ?? 2;
    var optionCount = const [2, 3, 3, 4, 4][level - 1];
    void fallbackToMeaning() {
      kind = 'meaning-drill';
      level = adaptiveState(practiceLog, kind)['level'] ?? 2;
      optionCount = const [2, 3, 3, 4, 4][level - 1];
    }

    int evidenceCount(Map<String, dynamic> item) {
      final id = item['id'].toString();
      final itemRows = practiceLog.where((row) => row['itemId']?.toString() == id).toList();
      final srs = item['srs'] is Map
          ? Map<String, dynamic>.from(item['srs'] as Map)
          : <String, dynamic>{};
      final context = item['context'] is Map
          ? Map<String, dynamic>.from(item['context'] as Map)
          : <String, dynamic>{};
      final production = item['production'] is Map
          ? Map<String, dynamic>.from(item['production'] as Map)
          : <String, dynamic>{};
      final repetitions = (srs['repetitions'] as num?)?.toInt() ?? 0;
      final lapses = (srs['lapses'] as num?)?.toInt() ?? 0;
      final contextCorrect = (context['correct'] as num?)?.toInt() ?? 0;
      final productionCorrect = (production['correct'] as num?)?.toInt() ?? 0;
      final meaningCorrect = itemRows.where((row) =>
        row['kind'] == 'meaning-drill' && row['correct'] == true).length;
      return (repetitions >= 3 && lapses <= repetitions ~/ 3 ? 1 : 0) +
          (contextCorrect >= 2 ? 1 : 0) +
          (meaningCorrect >= 2 ? 1 : 0) +
          (productionCorrect >= 1 ? 1 : 0);
    }

    final weighted = pool.map((item) {
      final retention = retentionEstimate(item, at: now);
      final weight = 0.2 + (retention == null ? 0.5 : 1 - retention) +
          (1 - evidenceCount(item) / 4) * 0.5;
      return {'item': item, 'weight': weight};
    }).toList();
    final totalWeight = weighted.fold<double>(
      0, (sum, row) => sum + (row['weight'] as double));
    var pick = rng.nextDouble() * totalWeight;
    Map<String, dynamic> target = weighted.last['item'] as Map<String, dynamic>;
    for (final row in weighted) {
      pick -= row['weight'] as double;
      if (pick <= 0) {
        target = row['item'] as Map<String, dynamic>;
        break;
      }
    }
    final targetId = target['id'].toString();
    final options = <Map<String, dynamic>>[];
    String prompt;
    String hint = '';
    String correctLabel;
    String? full;

    if (kind == 'collocation-drill') {
      final collocations = _adaptiveCollocations(target)
          .where((phrase) => phrase.trim().split(RegExp(r'\s+')).length >= 2)
          .toList();
      if (collocations.isEmpty) {
        fallbackToMeaning();
      } else {
        final phrase = collocations[rng.nextInt(collocations.length)];
        final parts = phrase.trim().split(RegExp(r'\s+'));
        var blankIndex = -1;
        for (var index = 0; index < parts.length; index++) {
          if (_adaptivePrepositions.contains(parts[index]
              .replaceAll(RegExp(r'[.,;]'), '').toLowerCase())) {
            blankIndex = index;
            break;
          }
        }
        final isPreposition = blankIndex >= 0;
        if (!isPreposition) blankIndex = parts.length - 1;
        final answer = parts[blankIndex]
            .replaceAll(RegExp(r'[.,;]'), '').toLowerCase();
        final distractors = <Map<String, dynamic>>[];
        if (isPreposition) {
          for (final value in _adaptivePrepositions) {
            if (value == answer) continue;
            distractors.add({'id': 'option:$value', 'label': value});
          }
        } else {
          final seen = <String>{};
          for (final item in words) {
            if (item['id'].toString() == targetId) continue;
            for (final otherPhrase in _adaptiveCollocations(item)) {
              final tokens = otherPhrase.trim().split(RegExp(r'\s+'));
              if (tokens.length < 2) continue;
              final value = tokens.last.replaceAll(RegExp(r'[.,;]'), '').toLowerCase();
              if (value.isEmpty || value == answer || !seen.add(value)) continue;
              distractors.add({'id': item['id'].toString(), 'label': value});
            }
          }
        }
        if (distractors.isNotEmpty) {
          final shown = parts.asMap().entries.map((entry) =>
            entry.key == blankIndex ? '_____' : entry.value).join(' ');
          final selectedDistractors = distractors.toList()..shuffle(rng);
          options.add({'id': targetId, 'label': answer});
          options.addAll(selectedDistractors.take(optionCount - 1));
          options.shuffle(rng);
          prompt = 'Complete the collocation: $shown';
          hint = level <= 2 ? (target['meaning'] ?? '').toString() : '';
          correctLabel = phrase;
          full = phrase;
          return {
            'kind': 'collocation-drill',
            'level': level,
            'target': target,
            'targetId': targetId,
            'correctId': targetId,
            'correctLabel': correctLabel,
            'prompt': prompt,
            'hint': hint,
            'full': full,
            'options': options,
          };
        }
        fallbackToMeaning();
      }
    }

    final targetMeaning = (target['meaning'] ?? '').toString().trim();
    final targetPos = (target['pos'] ?? '').toString().toLowerCase().split(RegExp(r'\W+')).first;
    final targetCefr = (target['cefr'] ?? '').toString();
    final others = words.where((item) {
      final meaning = (item['meaning'] ?? '').toString().trim();
      return item['id'].toString() != targetId && meaning.isNotEmpty &&
          meaning.toLowerCase() != targetMeaning.toLowerCase();
    }).toList();
    bool samePos(Map<String, dynamic> item) {
      final pos = (item['pos'] ?? '').toString().toLowerCase().split(RegExp(r'\W+')).first;
      return targetPos.isNotEmpty && pos.isNotEmpty && targetPos == pos;
    }
    final preferred = others.where((item) {
      final sameLevel = (item['cefr'] ?? '').toString() == targetCefr &&
          targetCefr.isNotEmpty;
      if (level >= 4) return samePos(item) && sameLevel;
      if (level == 3) return samePos(item);
      return !samePos(item);
    }).toList()..shuffle(rng);
    final fallback = others.where((item) => !preferred.contains(item)).toList()
      ..shuffle(rng);
    final distractors = [...preferred, ...fallback].take(optionCount - 1);
    if (distractors.isEmpty) return null;
    final clippedMeaning = targetMeaning.length > 150
        ? targetMeaning.substring(0, 149) + '…'
        : targetMeaning;
    options
      ..add({'id': targetId, 'label': clippedMeaning})
      ..addAll(distractors.map((item) => {
        'id': item['id'].toString(),
        'label': (item['meaning'] ?? '').toString().trim().length > 150
            ? (item['meaning'] as String).trim().substring(0, 149) + '…'
            : (item['meaning'] ?? '').toString().trim(),
      }))
      ..shuffle(rng);
    prompt = 'What does ' + (target['term'] ?? '').toString() + ' mean?';
    hint = level <= 2 ? (target['example'] ?? '').toString() : '';
    correctLabel = clippedMeaning;
    return {
      'kind': 'meaning-drill',
      'level': level,
      'target': target,
      'targetId': targetId,
      'correctId': targetId,
      'correctLabel': correctLabel,
      'prompt': prompt,
      'hint': hint,
      'full': null,
      'options': options,
    };
  }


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

  /// Estimates current recall using NIRON's original forgetting-curve model.
  /// This is a model-based estimate, not a measured test score.
  static double? retentionEstimate(
    Map<String, dynamic> item, {
    DateTime? at,
  }) {
    final srs = item['srs'] is Map
        ? Map<String, dynamic>.from(item['srs'] as Map)
        : <String, dynamic>{};
    final repetitions = (srs['repetitions'] as num?)?.toInt() ?? 0;
    final rootLast = DateTime.tryParse((item['lastReviewedAt'] ?? '').toString());
    final srsLast = DateTime.tryParse((srs['lastReviewedAt'] ?? '').toString());
    final created = DateTime.tryParse((item['createdAt'] ?? '').toString());
    final last = rootLast ?? srsLast ?? created;
    if (repetitions <= 0 && rootLast == null && srsLast == null) return null;
    if (last == null) return null;

    final interval = math.max(1.0, (srs['intervalDays'] as num?)?.toDouble() ?? 1.0);
    final elapsedDays = math.max(0.0, (at ?? DateTime.now()).difference(last).inMilliseconds /
        Duration.millisecondsPerDay);
    var estimate = math.pow(0.9, elapsedDays / interval).toDouble();
    final lapses = (srs['lapses'] as num?)?.toInt() ?? 0;
    if (repetitions == 0 && lapses > 0) estimate = math.min(estimate, 0.6);
    return estimate.clamp(0.0, 1.0).toDouble();
  }

  /// Returns a risk-ranked, read-only review forecast without changing due dates.
  static List<Map<String, dynamic>> retentionForecast(
    List<Map<String, dynamic>> vocabulary, {
    DateTime? at,
  }) {
    final now = at ?? DateTime.now();
    final queue = <Map<String, dynamic>>[];
    for (final item in vocabulary) {
      final retention = retentionEstimate(item, at: now);
      if (retention == null) continue;
      final srs = item['srs'] is Map
          ? Map<String, dynamic>.from(item['srs'] as Map)
          : <String, dynamic>{};
      final context = item['context'] is Map
          ? Map<String, dynamic>.from(item['context'] as Map)
          : <String, dynamic>{};
      final dueAt = DateTime.tryParse((item['dueAt'] ?? '').toString());
      final due = dueAt == null || !dueAt.isAfter(now);
      final lapses = (srs['lapses'] as num?)?.toInt() ?? 0;
      final contextMisses = (context['incorrect'] as num?)?.toInt() ?? 0;
      final contextSuccesses = (context['correct'] as num?)?.toInt() ?? 0;
      final overdueDays = dueAt == null || !dueAt.isBefore(now)
          ? 0
          : now.difference(dueAt).inHours / 24;
      final score = (1 - retention) +
          0.15 * math.min(lapses, 4) +
          (contextMisses > contextSuccesses ? 0.1 : 0) +
          (due ? 0.15 : 0);
      final reasons = <String>[];
      if (due) reasons.add(overdueDays >= 1 ? 'overdue ${overdueDays.round()} d' : 'due now');
      if (lapses >= 2) reasons.add('forgotten ${lapses}×');
      if (contextMisses > contextSuccesses) reasons.add('misses in context');
      if (reasons.isEmpty) reasons.add('retention falling');
      queue.add({
        'id': item['id']?.toString() ?? '',
        'term': (item['term'] ?? 'Saved word').toString(),
        'meaning': (item['meaning'] ?? '').toString(),
        'retention': retention,
        'due': due,
        'riskScore': score,
        'reason': reasons.join(' · '),
        'dueAt': dueAt?.toIso8601String(),
      });
    }
    queue.sort((a, b) => (b['riskScore'] as double).compareTo(a['riskScore'] as double));
    return queue;
  }

  /// Finds repeated wrong choices in Native meaning/collocation drills.
  /// Older records without a selected distractor ID remain valid and are skipped.
  static List<Map<String, dynamic>> confusableWordPairs({
    required List<Map<String, dynamic>> vocabulary,
    required List<Map<String, dynamic>> practiceLog,
    int limit = 5,
  }) {
    final byId = <String, Map<String, dynamic>>{
      for (final item in vocabulary)
        if ((item['id'] ?? '').toString().isNotEmpty) item['id'].toString(): item,
    };
    final counts = <String, int>{};
    final idsByPair = <String, (String, String)>{};
    for (final row in practiceLog) {
      if (row['correct'] != false) continue;
      final kind = row['kind']?.toString();
      if (kind != 'meaning-drill' && kind != 'collocation-drill') continue;
      final target = row['itemId']?.toString() ?? '';
      final selected = row['confusedWithId']?.toString() ?? '';
      if (target.isEmpty || selected.isEmpty || target == selected ||
          !byId.containsKey(target) || !byId.containsKey(selected)) continue;
      final ordered = [target, selected]..sort();
      final key = '${ordered[0]}|${ordered[1]}';
      counts[key] = (counts[key] ?? 0) + 1;
      idsByPair[key] = (ordered[0], ordered[1]);
    }
    final pairs = <Map<String, dynamic>>[];
    for (final entry in counts.entries.where((entry) => entry.value >= 2)) {
      final ids = idsByPair[entry.key]!;
      final first = byId[ids.$1]!;
      final second = byId[ids.$2]!;
      pairs.add({
        'first': (first['term'] ?? '').toString(),
        'firstMeaning': (first['meaning'] ?? '').toString(),
        'second': (second['term'] ?? '').toString(),
        'secondMeaning': (second['meaning'] ?? '').toString(),
        'count': entry.value,
      });
    }
    pairs.sort((a, b) => (b['count'] as int).compareTo(a['count'] as int));
    return pairs.take(limit).toList();
  }

  /// Ports NIRON's evidence-gated weak-point trend checks to Native practice logs.
  /// It returns no diagnosis when the minimum evidence thresholds are not met.
  static List<Map<String, dynamic>> weakPointTrends({
    required List<Map<String, dynamic>> vocabulary,
    required List<Map<String, dynamic>> practiceLog,
    DateTime? at,
  }) {
    final now = at ?? DateTime.now();
    final kinds = <String, String>{
      'vocabulary-review': 'Recall',
      'meaning-drill': 'Recall',
      'cloze': 'Context',
      'collocation-drill': 'Context',
      'production': 'Production',
      'grammar': 'Grammar',
    };
    final rows = <Map<String, dynamic>>[];
    for (final row in practiceLog) {
      final kind = row['kind']?.toString() ?? '';
      final timestamp = DateTime.tryParse((row['createdAt'] ?? '').toString());
      if (!kinds.containsKey(kind) || timestamp == null || row['correct'] is! bool) continue;
      rows.add({
        'kind': kind,
        'skill': kinds[kind]!,
        'createdAt': timestamp,
        'correct': row['correct'] == true,
      });
    }
    int accuracy(List<Map<String, dynamic>> values) {
      if (values.isEmpty) return 0;
      return (values.where((row) => row['correct'] == true).length * 100 / values.length).round();
    }

    final findings = <Map<String, dynamic>>[];
    for (final skill in ['Recall', 'Context', 'Production', 'Grammar']) {
      final current = rows.where((row) =>
        row['skill'] == skill &&
        (row['createdAt'] as DateTime).isAfter(now.subtract(const Duration(days: 14)))).toList();
      final previous = rows.where((row) {
        final timestamp = row['createdAt'] as DateTime;
        return row['skill'] == skill &&
            !timestamp.isAfter(now.subtract(const Duration(days: 14))) &&
            timestamp.isAfter(now.subtract(const Duration(days: 28)));
      }).toList();
      if (current.length < 6 || previous.length < 6) continue;
      final currentAccuracy = accuracy(current);
      final previousAccuracy = accuracy(previous);
      if (previousAccuracy - currentAccuracy >= 10) {
        findings.add({
          'score': previousAccuracy - currentAccuracy + 20,
          'title': skill + ' accuracy is slipping',
          'detail': 'Last 14 days: ' + currentAccuracy.toString() + '% (' +
              current.length.toString() + ' answers) vs ' +
              previousAccuracy.toString() + '% in the previous 14 days.',
          'module': skill == 'Recall' ? 'learningLab' :
              skill == 'Context' || skill == 'Production' ? 'contextPractice' : 'grammarLab',
        });
      }
    }

    final byDay = <String, List<Map<String, dynamic>>>{};
    for (final row in rows) {
      final timestamp = row['createdAt'] as DateTime;
      final key = DateTime(timestamp.year, timestamp.month, timestamp.day).toIso8601String();
      byDay.putIfAbsent(key, () => []).add(row);
    }
    final early = <Map<String, dynamic>>[];
    final late = <Map<String, dynamic>>[];
    for (final values in byDay.values) {
      values.sort((a, b) =>
        (a['createdAt'] as DateTime).compareTo(b['createdAt'] as DateTime));
      for (var index = 0; index < values.length; index++) {
        (index < 15 ? early : late).add(values[index]);
      }
    }
    if (early.length >= 30 && late.length >= 30 &&
        accuracy(early) - accuracy(late) >= 10) {
      findings.add({
        'score': accuracy(early) - accuracy(late) + 10,
        'title': 'Accuracy drops in long sessions',
        'detail': 'First 15 answers: ' + accuracy(early).toString() +
            '%; later answers: ' + accuracy(late).toString() +
            '%. Shorter sessions may help.',
        'module': 'vocabularyDrills',
      });
    }

    final byPeriod = <String, List<Map<String, dynamic>>>{};
    for (final row in rows) {
      final hour = (row['createdAt'] as DateTime).hour;
      final period = hour >= 5 && hour < 11 ? 'morning' :
          hour >= 11 && hour < 17 ? 'afternoon' :
          hour >= 17 && hour < 22 ? 'evening' : 'night';
      byPeriod.putIfAbsent(period, () => []).add(row);
    }
    final periods = byPeriod.entries.where((entry) => entry.value.length >= 12).toList()
      ..sort((a, b) => accuracy(b.value).compareTo(accuracy(a.value)));
    if (periods.length >= 2) {
      final best = periods.first;
      final weakest = periods.last;
      if (accuracy(best.value) - accuracy(weakest.value) >= 12) {
        findings.add({
          'score': 3,
          'title': 'You answer best in the ' + best.key,
          'detail': best.key + ': ' + accuracy(best.value).toString() +
              '% (' + best.value.length.toString() + ' answers) vs ' +
              weakest.key + ': ' + accuracy(weakest.value).toString() +
              '% (' + weakest.value.length.toString() + ').',
          'module': null,
        });
      }
    }

    final overall = vocabulary.isEmpty ? 0.0 :
        vocabulary.fold<int>(0, (sum, item) => sum + vocabularyMastery(item)) /
            vocabulary.length;
    for (final level in ['A1', 'A2', 'B1', 'B2', 'C1', 'C2']) {
      final group = vocabulary.where((item) => item['cefr'] == level).toList();
      if (group.length < 3) continue;
      final average = (group.fold<int>(0, (sum, item) =>
        sum + vocabularyMastery(item)) / group.length).round();
      if (average <= overall - 15) {
        findings.add({
          'score': overall - average,
          'title': level + ' vocabulary lags behind',
          'detail': 'Average mastery ' + average.toString() + '% across ' +
              group.length.toString() + ' words, against ' + overall.round().toString() + '% overall.',
          'module': 'learningLab',
        });
      }
    }
    final byPartOfSpeech = <String, List<Map<String, dynamic>>>{};
    for (final item in vocabulary) {
      final match = RegExp(r'[a-z]+', caseSensitive: false)
          .firstMatch((item['pos'] ?? '').toString().toLowerCase());
      if (match == null) continue;
      byPartOfSpeech.putIfAbsent(match.group(0)!, () => []).add(item);
    }
    for (final entry in byPartOfSpeech.entries) {
      if (entry.value.length < 4) continue;
      final average = (entry.value.fold<int>(0, (sum, item) =>
        sum + vocabularyMastery(item)) / entry.value.length).round();
      if (average <= overall - 15) {
        findings.add({
          'score': overall - average,
          'title': 'Your ' + entry.key + 's are weaker',
          'detail': 'Average mastery ' + average.toString() + '% across ' +
              entry.value.length.toString() + ' ' + entry.key +
              's, against ' + overall.round().toString() + '% overall.',
          'module': 'contextPractice',
        });
      }
    }
    findings.sort((a, b) => (b['score'] as num).compareTo(a['score'] as num));
    return findings.take(4).toList();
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
