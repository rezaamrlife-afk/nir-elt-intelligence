import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'niron_local_store.dart';

/// Result of a bidirectional cloud sync.
class CloudSyncResult {
  const CloudSyncResult({
    required this.recordCount,
    required this.chats,
    required this.profile,
  });
  final int recordCount;
  final List<Map<String, dynamic>> chats;
  final Map<String, dynamic> profile;
}

/// Cloud layer for NIR Intelligence only. Local storage remains the recovery copy.
class NirCloudService {
  NirCloudService._();
  static final NirCloudService instance = NirCloudService._();

  static const String projectUrl = 'https://yppvyoolptskdqlperue.supabase.co';
  // Publishable client key only. Never place a secret/service-role key in a client.
  static const String publishableKey = 'sb_publishable_5lrxscPFAkIM5EF85hNT7A_P0spAAyU';

  bool _initialized = false;
  bool get isInitialized => _initialized;
  SupabaseClient get client => Supabase.instance.client;
  User? get currentUser => _initialized ? client.auth.currentUser : null;

  Future<void> initialize() async {
    if (_initialized) return;
    await Supabase.initialize(url: projectUrl, publishableKey: publishableKey);
    _initialized = true;
  }

  Future<void> signIn(String email, String password) async {
    await initialize();
    await client.auth.signInWithPassword(email: email.trim(), password: password);
  }

  Future<void> signUp(String email, String password, {String displayName = ''}) async {
    await initialize();
    await client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'display_name': displayName.trim()},
    );
  }

  Future<void> signOut() async {
    if (_initialized) await client.auth.signOut();
  }

  DateTime _recordTimestamp(Map<String, dynamic>? item) {
    if (item == null) return DateTime.fromMillisecondsSinceEpoch(0);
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

  /// Merge local and cloud records by stable IDs, then write the merged snapshot
  /// back to both stores. Existing local data is never cleared.
  Future<CloudSyncResult> sync({
    required NironLocalStore localStore,
    required List<Map<String, dynamic>> chats,
    required Map<String, dynamic> profile,
  }) async {
    await initialize();
    final user = currentUser;
    if (user == null) throw StateError('Sign in before syncing.');
    final backup = jsonDecode(await localStore.exportBackup()) as Map<String, dynamic>;
    final localCollections = Map<String, dynamic>.from(backup['collections'] as Map);
    final collectionNames = <String, String>{
      'vocabulary': 'vocabulary',
      'grammar_notes': 'grammarNotes',
      'history': 'history',
      'saved_outputs': 'savedOutputs',
      'dictionary_plus': 'dictionaryPlus',
      'practice_log': 'practiceLog',
      'chats': 'chats',
    };
    final allLocal = <String, List<Map<String, dynamic>>>{
      for (final entry in localCollections.entries)
        entry.key: (entry.value as List).whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e)).toList(),
      'chats': chats,
    };

    final remoteRows = await client.from('nir_intelligence_records')
        .select('collection,record_key,payload')
        .eq('user_id', user.id);
    final byCollection = <String, Map<String, Map<String, dynamic>>>{};
    for (final row in remoteRows) {
      final collection = row['collection'] as String;
      final key = row['record_key'] as String;
      final payload = Map<String, dynamic>.from(row['payload'] as Map);
      (byCollection[collection] ??= {})[key] = payload;
    }

    // Load the cloud profile before writing. Blank/default values on a fresh
    // device must not overwrite a profile already saved by another device.
    final remoteProfileRow = await client
        .from('nir_intelligence_profiles')
        .select('display_name,level,goal,role,role_fields,preferences')
        .eq('user_id', user.id)
        .maybeSingle();
    final remoteProfile = remoteProfileRow == null
        ? <String, dynamic>{}
        : Map<String, dynamic>.from(remoteProfileRow);
    String chooseProfileText(String key, String fallback) {
      final localValue = (profile[key] ?? '').toString().trim();
      final cloudValue = (remoteProfile[key] ?? '').toString().trim();
      if (localValue.isEmpty ||
          (localValue == fallback && cloudValue.isNotEmpty && cloudValue != fallback)) {
        return cloudValue.isNotEmpty ? cloudValue : fallback;
      }
      return localValue;
    }
    Map<String, dynamic> mergeProfileMap(String key) {
      final cloudValue = remoteProfile[key];
      final localValue = profile[key];
      return {
        if (cloudValue is Map) ...Map<String, dynamic>.from(cloudValue),
        if (localValue is Map) ...Map<String, dynamic>.from(localValue),
      };
    }
    final mergedProfile = <String, dynamic>{
      'display_name': chooseProfileText('display_name', ''),
      'level': chooseProfileText('level', 'B1'),
      'goal': chooseProfileText('goal', ''),
      'role': chooseProfileText('role', 'general'),
      'role_fields': mergeProfileMap('role_fields'),
      'preferences': mergeProfileMap('preferences'),
    };

    var mergedCount = 0;
    final writes = <Map<String, dynamic>>[];
    for (final entry in collectionNames.entries) {
      final collection = entry.key;
      final keyName = entry.value;
      final merged = byCollection[collection] ?? <String, Map<String, dynamic>>{};
      for (final item in allLocal[keyName] ?? const <Map<String, dynamic>>[]) {
        final id = (item['id'] ?? '').toString();
        if (id.isEmpty) continue;
        // Keep the newest version of a same-ID record across devices.
        final previous = merged[id];
        final oldTime = _recordTimestamp(previous);
        final newTime = _recordTimestamp(item);
        if (previous == null || !oldTime.isAfter(newTime)) merged[id] = item;
      }
      mergedCount += merged.length;
      for (final item in merged.entries) {
        writes.add({
          'user_id': user.id,
          'collection': collection,
          'record_key': item.key,
          'payload': item.value,
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        });
      }
      allLocal[keyName] = merged.values.toList();
    }

    // Restore remote-only learning items additively into the local recovery copy.
    await localStore.importBackup(jsonEncode({
      'product': 'NIR Intelligence',
      'kind': 'nir-intelligence-local-backup',
      'version': 1,
      'createdAt': DateTime.now().toIso8601String(),
      'collections': {
        for (final entry in collectionNames.entries)
          if (entry.key != 'chats') entry.value: allLocal[entry.value] ?? [],
      },
    }), notifyCloud: false);

    if (writes.isNotEmpty) {
      await client.from('nir_intelligence_records').upsert(
        writes,
        onConflict: 'user_id,collection,record_key',
      );
    }
    await client.from('nir_intelligence_profiles').upsert({
      'user_id': user.id,
      ...mergedProfile,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'user_id');

    final mergedChats = (allLocal['chats'] ?? const <Map<String, dynamic>>[]).map((chat) => Map<String, dynamic>.from(chat)).toList()..sort((a, b) => ((b['ts'] as num?)?.toInt() ?? 0).compareTo((a['ts'] as num?)?.toInt() ?? 0));
    return CloudSyncResult(
      recordCount: mergedCount,
      chats: mergedChats,
      profile: mergedProfile,
    );
  }
}

  /// Sync an isolated module collection through the existing NIR Intelligence
  /// records table. Uses the active NIR Intelligence account; no schema changes.
  Future<List<Map<String, dynamic>>> syncModuleRecords({
    required String collection,
    required List<Map<String, dynamic>> localRecords,
  }) async {
    await initialize();
    final user = currentUser;
    if (user == null) return localRecords;
    final rows = await client.from('nir_intelligence_records')
        .select('record_key,payload')
        .eq('user_id', user.id)
        .eq('collection', collection);
    final merged = <String, Map<String, dynamic>>{};
    for (final row in rows) {
      final key = row['record_key']?.toString() ?? '';
      final payload = row['payload'];
      if (key.isNotEmpty && payload is Map) {
        merged[key] = Map<String, dynamic>.from(payload);
      }
    }
    int stamp(Map<String, dynamic> item) {
      for (final key in ['updatedAt', 'createdAt', 'lastPracticeAt']) {
        final value = item[key];
        if (value is num) return value.toInt();
        if (value is String) return DateTime.tryParse(value)?.millisecondsSinceEpoch ?? 0;
      }
      return 0;
    }
    for (final item in localRecords) {
      final key = (item['id'] ?? '').toString();
      if (key.isEmpty) continue;
      final previous = merged[key];
      if (previous == null || stamp(item) >= stamp(previous)) merged[key] = Map<String, dynamic>.from(item);
    }
    final writes = merged.entries.map((entry) => {
      'user_id': user.id,
      'collection': collection,
      'record_key': entry.key,
      'payload': entry.value,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).toList();
    if (writes.isNotEmpty) {
      await client.from('nir_intelligence_records').upsert(writes, onConflict: 'user_id,collection,record_key');
    }
    return merged.values.toList();
  }


