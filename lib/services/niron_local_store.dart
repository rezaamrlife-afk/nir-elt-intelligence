import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Private NIR Intelligence storage. It deliberately uses a new key and never
/// reads or writes NIRON's browser localStorage or Supabase tables.
class NironLocalStore {
  /// AppState installs this callback so every local learning-data write can
  /// schedule a debounced cloud sync without coupling this store to Supabase.
  static void Function()? onChanged;

  bool _suppressChangeNotifications = false;

  void _notifyChanged() {
    if (!_suppressChangeNotifications) onChanged?.call();
  }

  static const String _storageKey = 'nir_intelligence_niron_learning_v1';

  Future<List<Map<String, dynamic>>> getItems() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } on FormatException {
      return [];
    }
  }

  Future<void> _save(List<Map<String, dynamic>> items) =>
      _writeList(_storageKey, items);

  Future<void> addVocabulary(Map<String, dynamic> word, {String cefr = 'B1'}) async {
    final term = (word['word'] ?? '').toString().trim();
    if (term.isEmpty) return;
    final items = await getItems();
    if (items.any((item) => (item['term'] ?? '').toString().toLowerCase() == term.toLowerCase())) {
      return;
    }
    final now = DateTime.now();
    final setName = (word['set'] ?? word['setName'] ?? word['sourceSet'] ?? '').toString().trim();
    items.insert(0, {
      'id': now.microsecondsSinceEpoch.toString(),
      'term': term,
      'meaning': word['meaning']?.toString() ?? '',
      'example': word['example']?.toString() ?? '',
      'pos': word['pos']?.toString() ?? '',
      'cefr': word['cefr']?.toString() ?? cefr,
      'collocations': word['collocations'] ?? '',
      if (setName.isNotEmpty) 'set': setName,
      'stage': 0,
      'reviews': 0,
      'srs': {'ease': 2.5, 'intervalDays': 0, 'repetitions': 0, 'lapses': 0},
      'context': {'correct': 0, 'incorrect': 0},
      'production': {'attempts': 0, 'correct': 0},
      'dueAt': now.toIso8601String(),
      'createdAt': now.toIso8601String(),
    });
    await _save(items);
  }

  /// Compatibility wrapper for earlier NIR Intelligence builds.
  Future<void> review(String id, {required bool knewAnswer}) =>
      reviewWithGrade(id, grade: knewAnswer ? 2 : 0);

  /// NIRON Learning Lab's four-grade SM-2-style scheduling.
  /// 0 = Again, 1 = Hard, 2 = Good, 3 = Easy.
  Future<void> reviewWithGrade(String id, {required int grade}) async {
    if (grade < 0 || grade > 3) {
      throw ArgumentError.value(grade, 'grade', 'Must be between 0 and 3.');
    }
    final items = await getItems();
    final index = items.indexWhere((item) => item['id'] == id);
    if (index < 0) return;

    final item = items[index];
    final srs = item['srs'] is Map
        ? Map<String, dynamic>.from(item['srs'] as Map)
        : <String, dynamic>{};
    final ease = (srs['ease'] as num?)?.toDouble() ?? 2.5;
    final legacyStage = ((item['stage'] as num?)?.toInt() ?? 0).clamp(0, 5);
    const legacyIntervals = [0, 3, 7, 14, 30, 60];
    final repetitions = (srs['repetitions'] as num?)?.toInt() ?? legacyStage;
    final previousInterval = (srs['intervalDays'] as num?)?.toDouble() ??
        legacyIntervals[legacyStage].toDouble();
    final lapses = (srs['lapses'] as num?)?.toInt() ?? 0;

    double intervalDays;
    double nextEase = ease;
    int nextRepetitions;
    int nextLapses = lapses;
    if (grade == 0) {
      intervalDays = 10 / 1440;
      nextEase = repetitions > 0 ? (ease - 0.2).clamp(1.3, 3.0).toDouble() : ease;
      nextRepetitions = 0;
      if (repetitions > 0) nextLapses++;
    } else {
      if (repetitions == 0) {
        intervalDays = grade == 3 ? 3 : 1;
      } else if (repetitions == 1) {
        intervalDays = grade == 1 ? 2 : (grade == 2 ? 3 : 5);
      } else if (grade == 1) {
        intervalDays = (previousInterval + 1).clamp(1, 3650).toDouble();
        intervalDays = (previousInterval * 1.2).roundToDouble() > intervalDays
            ? (previousInterval * 1.2).roundToDouble()
            : intervalDays;
      } else if (grade == 2) {
        intervalDays = (previousInterval * ease).roundToDouble();
      } else {
        intervalDays = (previousInterval * ease * 1.3).roundToDouble();
      }
      intervalDays = intervalDays.clamp(1, 3650).toDouble();
      nextEase = (ease + (grade == 1 ? -0.15 : grade == 3 ? 0.15 : 0))
          .clamp(1.3, 3.0).toDouble();
      nextRepetitions = repetitions + 1;
    }

    final reviewedAt = DateTime.now();
    final dueAt = reviewedAt.add(Duration(
      milliseconds: (intervalDays * Duration.millisecondsPerDay).round(),
    ));
    srs
      ..['ease'] = nextEase
      ..['intervalDays'] = intervalDays
      ..['repetitions'] = nextRepetitions
      ..['lapses'] = nextLapses
      ..['lastReviewedAt'] = reviewedAt.toIso8601String();
    item['srs'] = srs;
    item['reviews'] = ((item['reviews'] as num?)?.toInt() ?? 0) + 1;
    item['stage'] = _learningStage(item);
    item['dueAt'] = dueAt.toIso8601String();
    item['lastReviewedAt'] = reviewedAt.toIso8601String();
    await _save(items);

    // Keep vocabulary-review evidence in the same local learning timeline
    // used by the dashboard; the original NIRON app remains untouched.
    final practice = await _readList(_practiceLogKey);
    practice.insert(0, {
      'id': reviewedAt.microsecondsSinceEpoch.toString(),
      'kind': 'vocabulary-review',
      'itemId': id,
      'category': 'Vocabulary review',
      'correct': grade > 0,
      'grade': grade,
      'answer': const ['Again', 'Hard', 'Good', 'Easy'][grade],
      'createdAt': reviewedAt.toIso8601String(),
    });
    await _writeList(_practiceLogKey, practice.take(1000).toList());
  }

  Future<void> remove(String id) async {
    final items = await getItems();
    items.removeWhere((item) => item['id'] == id);
    await _save(items);
  }

  static const String _grammarKey = 'nir_intelligence_grammar_notes_v1';

  Future<List<Map<String, dynamic>>> getGrammarNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_grammarKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded.whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item)).toList();
    } on FormatException {
      return [];
    }
  }

  Future<void> saveGrammarNote({
    required String title,
    required Map<String, dynamic> analysis,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) return;
    final notes = await getGrammarNotes();
    final now = DateTime.now();
    notes.removeWhere((note) => (note['title'] ?? '').toString().toLowerCase() == cleanTitle.toLowerCase());
    notes.insert(0, {
      'id': now.microsecondsSinceEpoch.toString(),
      'title': cleanTitle,
      'analysis': analysis,
      'createdAt': now.toIso8601String(),
    });
    await _writeList(_grammarKey, notes);
  }

  Future<void> removeGrammarNote(String id) async {
    final notes = await getGrammarNotes();
    notes.removeWhere((note) => note['id'] == id);
    await _writeList(_grammarKey, notes);
  }

  static const String _historyKey = 'nir_intelligence_history_v1';
  static const String _savedKey = 'nir_intelligence_saved_outputs_v1';
  static const String _dictionaryKey = 'nir_intelligence_dictionary_plus_v1';

  Future<List<Map<String, dynamic>>> _readList(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return decoded.whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item)).toList();
    } on FormatException {
      return [];
    }
  }

  Future<void> _writeList(String key, List<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(key, jsonEncode(items));
    _notifyChanged();
  }

  Future<void> addHistory({
    required String type,
    required String title,
    required Map<String, dynamic> data,
  }) async {
    final items = await _readList(_historyKey);
    items.insert(0, {
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'type': type,
      'title': title,
      'data': data,
      'createdAt': DateTime.now().toIso8601String(),
    });
    await _writeList(_historyKey, items.take(200).toList());
  }

  Future<List<Map<String, dynamic>>> getHistory() => _readList(_historyKey);

  Future<void> clearHistory() => _writeList(_historyKey, []);

  Future<void> saveOutput({
    required String type,
    required String title,
    required Map<String, dynamic> data,
  }) async {
    final items = await _readList(_savedKey);
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    items.insert(0, {
      'id': id,
      'type': type,
      'title': title,
      'data': data,
      'createdAt': DateTime.now().toIso8601String(),
    });
    await _writeList(_savedKey, items);
  }

  Future<List<Map<String, dynamic>>> getSavedOutputs() => _readList(_savedKey);

  Future<void> removeSavedOutput(String id) async {
    final items = await _readList(_savedKey);
    items.removeWhere((item) => item['id'] == id);
    await _writeList(_savedKey, items);
  }

  Future<void> saveDictionaryEntry(Map<String, dynamic> entry, {String note = ''}) async {
    final headword = (entry['headword'] ?? '').toString().trim();
    if (headword.isEmpty) return;
    final items = await _readList(_dictionaryKey);
    final existing = items.indexWhere((item) =>
        (item['headword'] ?? '').toString().toLowerCase() == headword.toLowerCase());
    final record = {
      'id': existing >= 0 ? items[existing]['id'] : DateTime.now().microsecondsSinceEpoch.toString(),
      'headword': headword,
      'entry': entry,
      'note': note,
      'savedAt': DateTime.now().toIso8601String(),
    };
    if (existing >= 0) {
      items[existing] = record;
    } else {
      items.insert(0, record);
    }
    await _writeList(_dictionaryKey, items);
  }

  Future<List<Map<String, dynamic>>> getDictionaryEntries() => _readList(_dictionaryKey);

  Future<void> removeDictionaryEntry(String id) async {
    final items = await _readList(_dictionaryKey);
    items.removeWhere((item) => item['id'] == id);
    await _writeList(_dictionaryKey, items);
  }


  static const String _practiceLogKey = 'nir_intelligence_niron_practice_log_v1';

  int _learningStage(Map<String, dynamic> item) {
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

  Future<void> recordPractice({
    required String kind,
    required String itemId,
    required String category,
    required bool correct,
    String answer = '',
    String? confusedWithId,
    int? adaptiveLevelAfter,
    int? adaptiveRunAfter,
  }) async {
    final previousSuppression = _suppressChangeNotifications;
    _suppressChangeNotifications = true;
    try {
      if (kind == 'cloze' || kind == 'production') {
        final items = await getItems();
        final index = items.indexWhere((item) => item['id']?.toString() == itemId);
        if (index >= 0) {
          final item = items[index];
          if (kind == 'cloze') {
            final context = item['context'] is Map
                ? Map<String, dynamic>.from(item['context'] as Map)
                : <String, dynamic>{'correct': 0, 'incorrect': 0};
            final key = correct ? 'correct' : 'incorrect';
            context[key] = ((context[key] as num?)?.toInt() ?? 0) + 1;
            item['context'] = context;
            // A missed word returns to the due queue without destroying its SRS history.
            if (!correct) item['dueAt'] = DateTime.now().toIso8601String();
          } else {
            final production = item['production'] is Map
                ? Map<String, dynamic>.from(item['production'] as Map)
                : <String, dynamic>{'attempts': 0, 'correct': 0};
            production['attempts'] = ((production['attempts'] as num?)?.toInt() ?? 0) + 1;
            if (correct) {
              production['correct'] = ((production['correct'] as num?)?.toInt() ?? 0) + 1;
            }
            item['production'] = production;
          }
          item['stage'] = _learningStage(item);
          await _save(items);
        }
      }

      final logs = await _readList(_practiceLogKey);
      logs.insert(0, {
        'id': DateTime.now().microsecondsSinceEpoch.toString(),
        'kind': kind,
        'itemId': itemId,
        'category': category,
        'correct': correct,
        'answer': answer,
        if (confusedWithId != null && confusedWithId.isNotEmpty)
          'confusedWithId': confusedWithId,
        if (adaptiveLevelAfter != null) 'adaptiveLevelAfter': adaptiveLevelAfter.clamp(1, 5),
        if (adaptiveRunAfter != null) 'adaptiveRunAfter': adaptiveRunAfter.clamp(0, 1),
        'createdAt': DateTime.now().toIso8601String(),
      });
      await _writeList(_practiceLogKey, logs.take(1000).toList());
    } finally {
      _suppressChangeNotifications = previousSuppression;
    }
    _notifyChanged();
  }

  Future<List<Map<String, dynamic>>> getPracticeLog({String? kind}) async {
    final logs = await _readList(_practiceLogKey);
    return kind == null ? logs : logs.where((e) => e['kind'] == kind).toList();
  }

  /// Exports only NIR Intelligence-owned local collections.
  Future<String> exportBackup() async {
    final payload = {
      'product': 'NIR Intelligence',
      'kind': 'nir-intelligence-local-backup',
      'version': 1,
      'createdAt': DateTime.now().toIso8601String(),
      'collections': {
        'vocabulary': await getItems(),
        'grammarNotes': await getGrammarNotes(),
        'history': await getHistory(),
        'savedOutputs': await getSavedOutputs(),
        'dictionaryPlus': await getDictionaryEntries(),
        'practiceLog': await getPracticeLog(),
      },
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  DateTime _recordTimestamp(Map<String, dynamic> item) {
    for (final key in ['updatedAt', 'lastReviewedAt', 'savedAt', 'createdAt', 'ts']) {
      final value = item[key];
      if (value is num) {
        return DateTime.fromMillisecondsSinceEpoch(value.toInt());
      }
      if (value is String) {
        final parsed = DateTime.tryParse(value);
        if (parsed != null) return parsed;
      }
    }
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  /// Restores additively by stable ID. Existing records are never deleted;
  /// a newer incoming cloud version updates the matching local record.
  Future<int> importBackup(String raw, {bool notifyCloud = true}) async {
    final decoded = jsonDecode(raw);
    if (decoded is! Map ||
        decoded['kind'] != 'nir-intelligence-local-backup' ||
        decoded['product'] != 'NIR Intelligence' ||
        decoded['version'] != 1 ||
        decoded['collections'] is! Map) {
      throw const FormatException('This is not a supported NIR Intelligence backup.');
    }
    final collections = Map<String, dynamic>.from(decoded['collections'] as Map);
    final targets = <String, String>{
      'vocabulary': _storageKey,
      'grammarNotes': _grammarKey,
      'history': _historyKey,
      'savedOutputs': _savedKey,
      'dictionaryPlus': _dictionaryKey,
      'practiceLog': _practiceLogKey,
    };
    var imported = 0;
    final previousSuppression = _suppressChangeNotifications;
    _suppressChangeNotifications = true;
    try {
      for (final entry in targets.entries) {
        final incoming = collections[entry.key];
        if (incoming is! List) continue;
        final current = await _readList(entry.value);
        final indexById = <String, int>{
          for (var i = 0; i < current.length; i++)
            if ((current[i]['id'] ?? '').toString().isNotEmpty)
              current[i]['id'].toString(): i,
        };
        for (final rawItem in incoming.whereType<Map>()) {
          final item = Map<String, dynamic>.from(rawItem);
          final id = item['id']?.toString();
          if (id == null || id.isEmpty) continue;
          final existingIndex = indexById[id];
          if (existingIndex == null) {
            indexById[id] = current.length;
            current.add(item);
            imported++;
            continue;
          }
          final existing = current[existingIndex];
          if (_recordTimestamp(item).isAfter(_recordTimestamp(existing))) {
            current[existingIndex] = item;
            imported++;
          }
        }
        await _writeList(entry.value, current);
      }
    } finally {
      _suppressChangeNotifications = previousSuppression;
    }
    if (notifyCloud && imported > 0) _notifyChanged();
    return imported;
  }

  Future<Map<String, int>> getSummary() async {
    final items = await getItems();
    final now = DateTime.now();
    return {
      'total': items.length,
      'due': items.where((item) {
        final due = DateTime.tryParse((item['dueAt'] ?? '').toString());
        return due == null || !due.isAfter(now);
      }).length,
      'mastered': items.where((item) => ((item['stage'] as num?)?.toInt() ?? 0) >= 4).length,
    };
  }
}
