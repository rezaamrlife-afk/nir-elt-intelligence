import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'nirvo_auth_service.dart';

/// Isolated NIRVO archive. Cloud rows use separate collection names in the
/// existing NIR Intelligence records table; no schema or SQL change is needed.
class NirvoStore {
  static const _sessionsKey = 'nirvo_native_sessions_v1';
  static const _memoryKey = 'nirvo_native_memory_v1';
  static const _pathKey = 'nirvo_native_learning_path_v1';

  Future<List<Map<String, dynamic>>> sessions() async {
    final p = await SharedPreferences.getInstance();
    try {
      final v = jsonDecode(p.getString(_sessionsKey) ?? '[]');
      return v is List ? v.whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e)).toList() : [];
    } catch (_) { return []; }
  }

  Future<void> saveSession(Map<String, dynamic> session) async {
    final p = await SharedPreferences.getInstance();
    final items = await sessions();
    final index = items.indexWhere((e) => e['id'] == session['id']);
    if (index >= 0) {
      items[index] = session;
    } else {
      items.insert(0, session);
    }
    await p.setString(_sessionsKey, jsonEncode(items.take(200).toList()));
  }

  Future<Map<String, dynamic>> _map(String key) async {
    final p = await SharedPreferences.getInstance();
    try {
      final v = jsonDecode(p.getString(key) ?? '{}');
      return v is Map ? Map<String, dynamic>.from(v) : {};
    } catch (_) { return {}; }
  }

  Future<Map<String, dynamic>> memory() => _map(_memoryKey);
  Future<Map<String, dynamic>> learningPath() => _map(_pathKey);

  Future<void> saveMemory(Map<String, dynamic> value) async {
    await (await SharedPreferences.getInstance()).setString(_memoryKey, jsonEncode(value));
  }

  Future<void> saveLearningPath(Map<String, dynamic> value) async {
    await (await SharedPreferences.getInstance()).setString(_pathKey, jsonEncode(value));
  }

  /// Save into the original NIRVO sessions table when an original NIRVO
  /// account is signed in. The schema is unchanged and only known columns are used.
  Future<dynamic> saveOriginalSession({
    required String source,
    required String topic,
    required String transcript,
    required String insight,
    Map<String, dynamic>? scores,
    Map<String, dynamic>? memory,
  }) async {
    final auth = NirvoAuthService.instance;
    final user = auth.currentUser;
    if (user == null) return null;
    final cleanTranscript = transcript.trim();
    final row = await auth.client.from('sessions').insert({
      'user_id': user.id,
      'source': source,
      'topic': topic,
      'duration_sec': 0,
      'transcript': cleanTranscript.length > 2000
          ? cleanTranscript.substring(0, 2000) : cleanTranscript,
      'insight': insight.trim().isEmpty ? null : insight.trim(),
      if (scores != null) 'overall_score': scores['overall'],
      if (scores != null) 'pronunciation_score': scores['pronunciation'],
      if (scores != null) 'fluency_score': scores['fluency'],
      if (scores != null) 'grammar_score': scores['grammar'],
      if (scores != null) 'vocabulary_score': scores['vocabulary'],
      if (memory != null && memory.isNotEmpty) 'memory': memory,
    }).select('id').single();
    return row['id'];
  }

  /// Combine local native records with the learner's pre-existing NIRVO history.
  Future<List<Map<String, dynamic>>> sessionsForDashboard() async {
    final local = await sessions();
    final user = NirvoAuthService.instance.currentUser;
    if (user == null) return local;
    try {
      final rows = await NirvoAuthService.instance.client.from('sessions')
          .select('id,source,created_at,topic,duration_sec,transcript,insight,pronunciation_score,fluency_score,grammar_score,vocabulary_score,overall_score,memory')
          .eq('user_id', user.id)
          .order('created_at', ascending: false)
          .limit(200);
      final localRemoteIds = local.map((e) => e['originalSessionId']?.toString())
          .whereType<String>().toSet();
      final remote = <Map<String, dynamic>>[];
      for (final row in rows) {
        final id = row['id']?.toString() ?? '';
        if (id.isEmpty || localRemoteIds.contains(id)) continue;
        final transcript = (row['transcript'] ?? '').toString();
        remote.add({
          'id': 'nirvo-original-$id',
          'originalSessionId': id,
          'type': row['source'] == 'chat' ? 'Speaking Chat'
              : 'Speaking Practice',
          'topic': row['topic'] ?? '',
          'createdAt': row['created_at'] ?? '',
          'summary': row['insight'] ?? '',
          'transcript': transcript.isEmpty ? [] : [
            {'role': 'saved transcript', 'content': transcript}
          ],
          'scores': {
            'overall': row['overall_score'],
            'fluency': row['fluency_score'],
            'grammar': row['grammar_score'],
            'vocabulary': row['vocabulary_score'],
            'pronunciation': row['pronunciation_score'],
          },
          'memory': row['memory'],
        });
      }
      return [...local, ...remote]..sort((a, b) =>
        _time(b).compareTo(_time(a)));
    } catch (_) {
      return local;
    }
  }

  DateTime _time(Map<String, dynamic>? value) {
    final raw = value?['updatedAt'] ?? value?['createdAt'] ?? value?['lastPractice'];
    return DateTime.tryParse(raw?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
  }


}
