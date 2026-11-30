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
