import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'nir_cloud_service.dart';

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

  DateTime _time(Map<String, dynamic>? value) {
    final raw = value?['updatedAt'] ?? value?['createdAt'] ?? value?['lastPractice'];
    return DateTime.tryParse(raw?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0);
  }

  /// Additive bidirectional sync for the signed-in NIR Intelligence account.
  /// All NIRVO data is namespaced; other module collections are never touched.
  Future<bool> syncCloud() async {
    final cloud = NirCloudService.instance;
    final user = cloud.currentUser;
    if (user == null) return false;

    final rows = await cloud.client.from('nir_intelligence_records')
        .select('collection,record_key,payload')
        .eq('user_id', user.id)
        .inFilter('collection', ['nirvo_sessions', 'nirvo_memory', 'nirvo_learning_path']);

    final remoteSessions = <String, Map<String, dynamic>>{};
    Map<String, dynamic>? remoteMemory;
    Map<String, dynamic>? remotePath;
    for (final row in rows) {
      final collection = row['collection']?.toString();
      final key = row['record_key']?.toString() ?? '';
      if (row['payload'] is! Map) continue;
      final payload = Map<String, dynamic>.from(row['payload'] as Map);
      if (collection == 'nirvo_sessions') remoteSessions[key] = payload;
      if (collection == 'nirvo_memory') remoteMemory = payload;
      if (collection == 'nirvo_learning_path') remotePath = payload;
    }

    final merged = <String, Map<String, dynamic>>{...remoteSessions};
    for (final local in await sessions()) {
      final id = local['id']?.toString() ?? '';
      if (id.isEmpty) continue;
      final old = merged[id];
      if (old == null || !_time(old).isAfter(_time(local))) merged[id] = local;
    }
    final p = await SharedPreferences.getInstance();
    await p.setString(_sessionsKey, jsonEncode(
      merged.values.toList()..sort((a, b) => _time(b).compareTo(_time(a)))
    ));

    final localMemory = await memory();
    final localPath = await learningPath();
    final mergedMemory = remoteMemory == null || !_time(remoteMemory).isAfter(_time(localMemory))
        ? localMemory : remoteMemory;
    final mergedPath = remotePath == null || !_time(remotePath).isAfter(_time(localPath))
        ? localPath : remotePath;
    await saveMemory(mergedMemory);
    await saveLearningPath(mergedPath);

    final writes = <Map<String, dynamic>>[
      for (final entry in merged.entries)
        {'user_id': user.id, 'collection': 'nirvo_sessions', 'record_key': entry.key,
         'payload': entry.value, 'updated_at': DateTime.now().toUtc().toIso8601String()},
      if (mergedMemory.isNotEmpty)
        {'user_id': user.id, 'collection': 'nirvo_memory', 'record_key': 'current',
         'payload': mergedMemory, 'updated_at': DateTime.now().toUtc().toIso8601String()},
      if (mergedPath.isNotEmpty)
        {'user_id': user.id, 'collection': 'nirvo_learning_path', 'record_key': 'current',
         'payload': mergedPath, 'updated_at': DateTime.now().toUtc().toIso8601String()},
    ];
    if (writes.isNotEmpty) {
      await cloud.client.from('nir_intelligence_records').upsert(
        writes, onConflict: 'user_id,collection,record_key');
    }
    return true;
  }
}
