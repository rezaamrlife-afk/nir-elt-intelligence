import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Private NIR Intelligence storage. It deliberately uses a new key and never
/// reads or writes NIRON's browser localStorage or Supabase tables.
class NironLocalStore {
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

  Future<void> _save(List<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(items));
  }

  Future<void> addVocabulary(Map<String, dynamic> word, {String cefr = 'B1'}) async {
    final term = (word['word'] ?? '').toString().trim();
    if (term.isEmpty) return;
    final items = await getItems();
    if (items.any((item) => (item['term'] ?? '').toString().toLowerCase() == term.toLowerCase())) {
      return;
    }
    final now = DateTime.now();
    items.insert(0, {
      'id': now.microsecondsSinceEpoch.toString(),
      'term': term,
      'meaning': word['meaning']?.toString() ?? '',
      'example': word['example']?.toString() ?? '',
      'pos': word['pos']?.toString() ?? '',
      'cefr': word['cefr']?.toString() ?? cefr,
      'collocations': word['collocations'] ?? '',
      'stage': 0,
      'reviews': 0,
      'dueAt': now.toIso8601String(),
      'createdAt': now.toIso8601String(),
    });
    await _save(items);
  }

  Future<void> review(String id, {required bool knewAnswer}) async {
    final items = await getItems();
    final index = items.indexWhere((item) => item['id'] == id);
    if (index < 0) return;
    final item = items[index];
    final stage = (item['stage'] as num?)?.toInt() ?? 0;
    final nextStage = knewAnswer ? (stage + 1).clamp(0, 5).toInt() : 0;
    const intervals = [1, 3, 7, 14, 30, 60];
    final reviewedAt = DateTime.now();
    final due = knewAnswer ? reviewedAt.add(Duration(days: intervals[nextStage])) : reviewedAt;
    item['stage'] = nextStage;
    item['reviews'] = ((item['reviews'] as num?)?.toInt() ?? 0) + 1;
    item['dueAt'] = due.toIso8601String();
    item['lastReviewedAt'] = reviewedAt.toIso8601String();
    await _save(items);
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
    final prefs = await SharedPreferences.getInstance();
    final notes = await getGrammarNotes();
    final now = DateTime.now();
    notes.removeWhere((note) => (note['title'] ?? '').toString().toLowerCase() == cleanTitle.toLowerCase());
    notes.insert(0, {
      'id': now.microsecondsSinceEpoch.toString(),
      'title': cleanTitle,
      'analysis': analysis,
      'createdAt': now.toIso8601String(),
    });
    await prefs.setString(_grammarKey, jsonEncode(notes));
  }

  Future<void> removeGrammarNote(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final notes = await getGrammarNotes();
    notes.removeWhere((note) => note['id'] == id);
    await prefs.setString(_grammarKey, jsonEncode(notes));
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
      },
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// Restores by merging IDs, never clearing existing local collections.
  Future<int> importBackup(String raw) async {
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
    };
    var imported = 0;
    for (final entry in targets.entries) {
      final incoming = collections[entry.key];
      if (incoming is! List) continue;
      final current = await _readList(entry.value);
      final ids = current.map((item) => item['id'].toString()).toSet();
      for (final rawItem in incoming.whereType<Map>()) {
        final item = Map<String, dynamic>.from(rawItem);
        final id = item['id']?.toString();
        if (id == null || id.isEmpty || ids.contains(id)) continue;
        current.add(item);
        ids.add(id);
        imported++;
      }
      await _writeList(entry.value, current);
    }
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
