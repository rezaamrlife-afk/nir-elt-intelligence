import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../../services/nir_cloud_service.dart';

/// Isolated NIRVE identity and API client. It deliberately does not read or
/// write NIR Intelligence's Supabase session.
class NirveService {
  NirveService._();
  static final NirveService instance = NirveService._();

  static const _supabase = 'https://jfsypzizwfxxsxvvjicf.supabase.co';
  static const _anonKey = 'sb_publishable_KIROxSkPNHRr-r6DDCRaaQ_QLiXi-kU';
  static String get _api => kIsWeb ? '/nirve-api/analyze' : 'https://nirve-nir-academy-ai.vercel.app/api/analyze';
  static Uri get _apiUri => kIsWeb ? Uri.base.resolve(_api) : Uri.parse(_api);
  static const _sessionKey = 'nirve_native_session_v1';

  Map<String, dynamic>? _session;
  Map<String, dynamic>? get user => _session?['user'] as Map<String, dynamic>?;
  bool get isSignedIn => (_session?['access_token'] as String?)?.isNotEmpty == true;
  String? get email => user?['email'] as String?;

  Future<void> restore() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_sessionKey);
    if (raw == null) return;
    try {
      _session = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      await _refreshIfNeeded();
    } catch (_) {
      _session = null;
    }
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    if (_session == null) {
      await prefs.remove(_sessionKey);
    } else {
      await prefs.setString(_sessionKey, jsonEncode(_session));
    }
  }

  Future<void> signIn(String email, String password) async {
    final response = await http.post(
      Uri.parse('$_supabase/auth/v1/token?grant_type=password'),
      headers: {'apikey': _anonKey, 'Content-Type': 'application/json'},
      body: jsonEncode({'email': email.trim(), 'password': password}),
    );
    final data = _decode(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NirveException(_message(data, 'Sign-in failed.'));
    }
    _session = data;
    await _persist();
  }

  Future<void> signUp(String email, String password) async {
    final response = await http.post(
      Uri.parse('$_supabase/auth/v1/signup'),
      headers: {'apikey': _anonKey, 'Content-Type': 'application/json'},
      body: jsonEncode({'email': email.trim(), 'password': password}),
    );
    final data = _decode(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NirveException(_message(data, 'Sign-up failed.'));
    }
    if (data['access_token'] != null) {
      _session = data;
      await _persist();
    } else {
      throw NirveException('Check your email to confirm your account, then sign in.');
    }
  }

  Future<void> sendPasswordReset(String email) async {
    final response = await http.post(
      Uri.parse('$_supabase/auth/v1/recover'),
      headers: {'apikey': _anonKey, 'Content-Type': 'application/json'},
      body: jsonEncode({'email': email.trim()}),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NirveException(_message(_decode(response), 'Password reset could not be sent.'));
    }
  }

  Future<void> signOut() async {
    final token = _session?['access_token'];
    if (token is String && token.isNotEmpty) {
      try {
        await http.post(Uri.parse('$_supabase/auth/v1/logout'),
            headers: {'apikey': _anonKey, 'Authorization': 'Bearer $token'});
      } catch (_) {}
    }
    _session = null;
    await _persist();
  }

  Future<void> _refreshIfNeeded() async {
    if (_session == null) return;
    final expiresAt = (_session!['expires_at'] as num?)?.toInt() ??
        ((DateTime.now().millisecondsSinceEpoch ~/ 1000) +
            ((_session!['expires_in'] as num?)?.toInt() ?? 0));
    if (expiresAt - (DateTime.now().millisecondsSinceEpoch ~/ 1000) > 90) return;
    final refresh = _session!['refresh_token'];
    if (refresh is! String || refresh.isEmpty) {
      _session = null;
      await _persist();
      return;
    }
    final response = await http.post(
      Uri.parse('$_supabase/auth/v1/token?grant_type=refresh_token'),
      headers: {'apikey': _anonKey, 'Content-Type': 'application/json'},
      body: jsonEncode({'refresh_token': refresh}),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _session = null;
      await _persist();
      throw NirveException('Your NIRVE session expired. Please sign in again.');
    }
    _session = _decode(response);
    await _persist();
  }

  Future<Map<String, dynamic>> _followup(String kind, String prompt, String runId) async {
    if (!isSignedIn) throw NirveException('Please sign in to use NIRVE learning tools.');
    if (runId.isEmpty) throw NirveException('Run a writing analysis first.');
    await _refreshIfNeeded();
    final response = await http.post(_apiUri, headers: {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer ${_session!['access_token']}',
      'x-nirve-run': runId,
    }, body: jsonEncode({
      'model': 'openai/gpt-oss-120b',
      'messages': [{'role':'user','content':prompt}],
      'temperature': 0.3,
      'max_tokens': kind == 'training_evaluate' ? 400 : kind == 'training_generate' ? 1400 : kind == 'evolution' ? 1200 : 1500,
      'response_format': {'type':'json_object'},
    }));
    final data = _decode(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = data['error'];
      final message = error is Map ? error['message']?.toString() : null;
      throw NirveException(message ?? 'NIRVE follow-up failed (${response.statusCode}).');
    }
    final choices = data['choices'];
    if (choices is! List || choices.isEmpty) throw NirveException('NIRVE returned an incomplete response.');
    final content = (choices.first as Map)['message'] is Map
        ? ((choices.first as Map)['message'] as Map)['content'] : null;
    if (content is! String) throw NirveException('NIRVE returned unreadable follow-up data.');
    try { return Map<String,dynamic>.from(jsonDecode(content) as Map); }
    catch (_) { throw NirveException('NIRVE returned invalid follow-up data.'); }
  }

  Future<Map<String,dynamic>> evolution({required String context, required String brief, required String essay, required String runId}) {
    final prompt = [
      'You are a writing coach for $context. Take the weakest paragraph from this response and show its evolution across three quality levels (keys band6, band7, band8 mean developing, proficient, advanced for non-IELTS tasks).',
      '',
      'Task context: $context — $brief',
      'Full essay:',
      '---',
      essay,
      '---',
      'Identify the weakest paragraph. Then rewrite it at Band 6, Band 7, and Band 8 level.',
      'For each level, add a one-sentence explanation of what changed.',
      '',
      'Return ONLY valid JSON:',
      '{',
      '  "weakest_paragraph": "<original text of the weakest paragraph>",',
      '  "weakness_reason": "<why this paragraph is the weakest>",',
      '  "band6": {"text": "<rewritten at band 6>", "change": "<what improved vs original>"},',
      '  "band7": {"text": "<rewritten at band 7>", "change": "<what improved vs band 6>"},',
      '  "band8": {"text": "<rewritten at band 8>", "change": "<what improved vs band 7>"}',
      '}',
      '',
      'Identify the weakest paragraph.'
    ].join('\n');
    return _followup('evolution', prompt, runId);
  }

  Future<List<Map<String,dynamic>>> generateThinkingExercises({required String essay, required List<String> gaps, required String runId}) async {
    final prompt = [
      'You are a Critical Thinking Coach for academic writing.',
      'A student wrote this essay:',
      '---',
      essay,
      '---',
      'Detected thinking gaps: ${gaps.isEmpty ? 'general critical thinking weaknesses' : gaps.join('; ')}',
      '',
      'Create exactly 3 targeted exercises to train the student on these specific gaps.',
      'Each exercise must use content from THEIR essay as context.',
      '',
      'Return ONLY valid JSON:',
      '{',
      '  "exercises": [',
      '    {"type":"<EVIDENCE_CHALLENGE | COUNTERARGUMENT | LOGIC_CHECK | DEPTH_PROBE | EXAMPLE_BUILD>","gap_addressed":"<which gap this targets>","context":"<quote the specific weak sentence or claim from their essay>","question":"<a direct challenging question the student must answer>","hint":"<a one-sentence hint to guide their thinking>","model_answer":"<what a strong answer looks like>"}',
      '  ]',
      '}',
      ''
    ].join('\n');
    final data = await _followup('training_generate', prompt, runId);
    final exercises = data['exercises'];
    if (exercises is! List) throw NirveException('No thinking exercises were returned.');
    return exercises.whereType<Map>().map((e)=>Map<String,dynamic>.from(e)).toList();
  }

  Future<Map<String,dynamic>> evaluateThinkingAnswer({required Map<String,dynamic> exercise, required String answer, required String runId}) {
    final prompt = [
      'You are evaluating a student response to a Critical Thinking exercise.',
      '',
      'Exercise type: ${exercise['type'] ?? 'reasoning'}',
      'Gap being addressed: ${exercise['gap_addressed'] ?? ''}',
      'Question asked: ${exercise['question'] ?? ''}',
      'Context from essay: ${exercise['context'] ?? ''}',
      '',
      'Student answer:',
      answer,
      '',
      'Evaluate the quality of critical thinking in this answer.',
      'IMPORTANT: Reference the student exact words in your feedback. Do not give generic praise or criticism. Point to specific phrases they wrote and explain exactly what is missing or strong. If they wrote vaguely, quote their vague phrase and show what specific thinking is absent.',
      'Return ONLY valid JSON:',
      '{',
      '  "score": <integer 1-10>,',
      '  "verdict": "<one sentence overall judgment>",',
      '  "points": ["<specific observation 1>", "<specific observation 2>", "<specific observation 3>"]',
      '}',
      '',
      'Evaluate the quality of critical thinking in this answer.'
    ].join('\n');
    return _followup('training_evaluate', prompt, runId);
  }

  Future<Map<String,dynamic>> proofread({required String essay, required String runId}) {
    final sentences = essay.split(RegExp(r'(?<=[.!?])\s+')).where((s)=>s.trim().isNotEmpty).toList();
    final numbered = [for(var i=0;i<sentences.length;i++) '[${i+1}] ${sentences[i]}'].join('\n');
    final prompt = [
      'You are a careful English proofreader for second-language writers.',
      'Identify grammar and spelling errors only when they are genuine. Preserve the writer’s intended meaning.',
      '',
      'SENTENCES:',
      numbered,
      '',
      'Return ONLY valid JSON, compact, in exactly this shape:',
      '{"errors":[{"sentence":1,"text":"<exact original phrase>","correction":"<corrected phrase>","type":"grammar|spelling","explanation":"<brief explanation>"}]}',
      '',
      'Return ONLY valid JSON, compact, in exactly this shape:'
    ].join('\n');
    return _followup('proofread', prompt, runId);
  }


  String _normaliseWeakness(String label) {
    final normalised = label.toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9 ]'), '')
        .replaceAll(RegExp(r'\s+'), '_');
    return normalised.substring(0, normalised.length.clamp(0, 60).toInt());
  }

  double _profileNum(dynamic value, [double fallback = 5]) =>
      value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '') ?? fallback;

  Map<String, int> _buildWritingDna(Map<String, dynamic> result) {
    final cognitive = result['cognitive'] is Map ? Map<String,dynamic>.from(result['cognitive']) : <String,dynamic>{};
    final scores = result['scores'] is Map ? Map<String,dynamic>.from(result['scores']) : <String,dynamic>{};
    final thinking = _profileNum(result['thinking_score'], 5);
    final writing = _profileNum(result['writing_score'], 5);
    final band = _profileNum(result['band'], 5);
    final gaps = result['thinking_gaps'] is List ? result['thinking_gaps'] as List : const [];
    final register = _profileNum(scores['Register'] ?? scores['LR'] ?? scores['GA'], 6);
    final argument = _profileNum(scores['TR'] ?? scores['TA'] ?? scores['Argument'] ?? scores['Task Response'], band);
    final structure = _profileNum(scores['CC'] ?? scores['Structure'] ?? scores['Organisation'], band);
    final vocabulary = _profileNum(scores['LR'] ?? scores['Lexical Resource'] ?? scores['Vocabulary'], band);
    int pct(double value) => value.clamp(0, 100).round();
    return {
      'analytical': pct(thinking * 6 + _profileNum(cognitive['reasoning']) * 4),
      'academic': pct(writing * 5 + register / 9 * 50),
      'persuasive': pct(argument / 9 * 60 + _profileNum(cognitive['reasoning']) * 4),
      'structural': pct(structure / 9 * 55 + _profileNum(cognitive['structure']) * 4.5),
      'evidence': pct((_profileNum(cognitive['idea_quality']) * 8 + 20 - (gaps.length.clamp(0, 3) * 8)).clamp(10, 100).toDouble()),
      'vocabulary': pct(vocabulary / 9 * 100),
    };
  }

  Future<Map<String, dynamic>> loadLearningProfile() async {
    final prefs = await SharedPreferences.getInstance();
    Map<String, dynamic> dna = {};
    List<Map<String, dynamic>> weaknesses = [];
    final rawDna = prefs.getString('nirve_native_dna_v1');
    final rawWeak = prefs.getString('nirve_native_weaknesses_v1');
    if (rawDna != null) { try { dna = Map<String,dynamic>.from(jsonDecode(rawDna) as Map); } catch (_) {} }
    if (rawWeak != null) { try { weaknesses = (jsonDecode(rawWeak) as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList(); } catch (_) {} }
    if (!isSignedIn) return {'dna':dna,'weaknesses':weaknesses};
    await _refreshIfNeeded();
    final headers = {'apikey':_anonKey,'Authorization':'Bearer ' + _session!['access_token'].toString()};
    try {
      final uri = Uri.parse(_supabase + '/rest/v1/dna_profiles').replace(queryParameters:{
        'select':'analytical,academic,persuasive,structural,evidence,vocabulary,updated_at',
        'user_id':'eq.' + user!['id'].toString(),'limit':'1',
      });
      final response = await http.get(uri,headers:headers);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final rows = jsonDecode(response.body);
        if (rows is List && rows.isNotEmpty) {
          dna = Map<String,dynamic>.from(rows.first as Map);
          await prefs.setString('nirve_native_dna_v1',jsonEncode(dna));
        }
      }
    } catch (_) {}
    try {
      final uri = Uri.parse(_supabase + '/rest/v1/weaknesses').replace(queryParameters:{
        'select':'id,key_hash,label,count,last_seen',
        'user_id':'eq.' + user!['id'].toString(),'order':'count.desc,last_seen.desc','limit':'50',
      });
      final response = await http.get(uri,headers:headers);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final rows = jsonDecode(response.body);
        if (rows is List) {
          weaknesses = rows.map((e)=>Map<String,dynamic>.from(e as Map)).toList();
          await prefs.setString('nirve_native_weaknesses_v1',jsonEncode(weaknesses));
        }
      }
    } catch (_) {}
    return {'dna':dna,'weaknesses':weaknesses};
  }

  Future<void> saveLearningProfile(Map<String, dynamic> result) async {
    final prefs = await SharedPreferences.getInstance();
    final incoming = _buildWritingDna(result);
    Map<String,dynamic> old = {};
    final raw = prefs.getString('nirve_native_dna_v1');
    if (raw != null) { try { old = Map<String,dynamic>.from(jsonDecode(raw) as Map); } catch (_) {} }
    final dna = <String,int>{};
    for (final key in incoming.keys) {
      final previous = old[key];
      dna[key] = previous is num ? (previous * .7 + incoming[key]! * .3).round() : incoming[key]!;
    }
    await prefs.setString('nirve_native_dna_v1',jsonEncode(dna));
    final gaps = result['thinking_gaps'] is List ? (result['thinking_gaps'] as List).map((e)=>e.toString()).toList() : <String>[];
    final examiner = result['examiner'];
    final weak = examiner is Map ? examiner['weakness']?.toString() : null;
    if (weak != null && weak.trim().isNotEmpty) gaps.add(weak.trim());
    List<Map<String,dynamic>> local = [];
    final rawWeak = prefs.getString('nirve_native_weaknesses_v1');
    if (rawWeak != null) { try { local = (jsonDecode(rawWeak) as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList(); } catch (_) {} }
    for (final label in gaps) {
      final key = _normaliseWeakness(label);
      if (key.isEmpty) continue;
      final index = local.indexWhere((e)=>e['key_hash']==key);
      if (index >= 0) {
        local[index]['count'] = ((local[index]['count'] as num?)?.toInt() ?? 0) + 1;
        local[index]['last_seen'] = DateTime.now().toUtc().toIso8601String();
      } else {
        local.add({'key_hash':key,'label':label,'count':1,'last_seen':DateTime.now().toUtc().toIso8601String()});
      }
    }
    await prefs.setString('nirve_native_weaknesses_v1',jsonEncode(local));
    if (!isSignedIn) return;
    await _refreshIfNeeded();
    final headers = {
      'apikey':_anonKey,'Authorization':'Bearer ' + _session!['access_token'].toString(),
      'Content-Type':'application/json','Prefer':'resolution=merge-duplicates,return=minimal',
    };
    try {
      await http.post(Uri.parse(_supabase + '/rest/v1/dna_profiles?on_conflict=user_id'),
        headers:headers,
        body:jsonEncode({'user_id':user!['id'],...dna,'updated_at':DateTime.now().toUtc().toIso8601String()}));
    } catch (_) {}
    for (final label in gaps) {
      final key = _normaliseWeakness(label);
      if (key.isEmpty) continue;
      try {
        final query = Uri.parse(_supabase + '/rest/v1/weaknesses').replace(queryParameters:{
          'select':'id,count','user_id':'eq.' + user!['id'].toString(),'key_hash':'eq.' + key,'limit':'1',
        });
        final found = await http.get(query,headers:headers);
        final rows = found.statusCode >= 200 && found.statusCode < 300 ? jsonDecode(found.body) : null;
        if (rows is List && rows.isNotEmpty) {
          final row = Map<String,dynamic>.from(rows.first as Map);
          await http.patch(Uri.parse(_supabase + '/rest/v1/weaknesses?id=eq.' + row['id'].toString()),
            headers:headers,
            body:jsonEncode({'count':((row['count'] as num?)?.toInt() ?? 0)+1,'last_seen':DateTime.now().toUtc().toIso8601String()}));
        } else {
          await http.post(Uri.parse(_supabase + '/rest/v1/weaknesses'),headers:headers,
            body:jsonEncode({'user_id':user!['id'],'key_hash':key,'label':label,'count':1}));
        }
      } catch (_) {}
    }
  }


  static const _archiveKey = 'nirve_native_essay_archive_v1';

  Future<void> saveEssayArchive({
    required String essay,
    required String context,
    required int wordCount,
    required NirveAnalysis analysis,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    List<Map<String,dynamic>> items = [];
    final raw = prefs.getString(_archiveKey);
    if (raw != null) {
      try { items = (jsonDecode(raw) as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList(); } catch (_) {}
    }
    items.insert(0, {
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'created_at': DateTime.now().toUtc().toIso8601String(),
      'ctx': context,
      'word_count': wordCount,
      'essay': essay,
      'band': analysis.result['band'],
      'writing_score': analysis.result['writing_score'],
      'thinking_score': analysis.result['thinking_score'],
      'run_id': analysis.runId,
      'plan': analysis.plan,
      'used': analysis.used,
      'limit': analysis.limit,
      'scores': analysis.result['scores'],
      'thinking_gaps': analysis.result['thinking_gaps'],
      'result': analysis.result,
    });
    if (items.length > 100) items = items.take(100).toList();
    await prefs.setString(_archiveKey,jsonEncode(items));
  }

  Future<List<Map<String,dynamic>>> loadEssayArchive() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_archiveKey);
    if (raw == null) return [];
    try { return (jsonDecode(raw) as List).map((e)=>Map<String,dynamic>.from(e as Map)).toList(); }
    catch (_) { return []; }
  }

  /// Sync full essay reports only to the signed-in NIR Intelligence account.
  /// The standalone NIRVE Supabase identity and backend are never used here.
  Future<List<Map<String, dynamic>>> syncEssayArchive() async {
    final cloud = NirCloudService.instance;
    if (!cloud.isInitialized) await cloud.initialize();
    final intelligenceUser = cloud.currentUser;
    if (intelligenceUser == null) return await loadEssayArchive();

    final local = await loadEssayArchive();
    final remoteRows = await cloud.client
        .from('nirve_writing_archive')
        .select('record_key,payload')
        .eq('user_id', intelligenceUser.id);
    final merged = <String, Map<String, dynamic>>{};
    for (final row in remoteRows) {
      final key = row['record_key']?.toString() ?? '';
      final payload = row['payload'];
      if (key.isNotEmpty && payload is Map) {
        merged[key] = Map<String, dynamic>.from(payload);
      }
    }
    for (final item in local) {
      final key = item['id']?.toString() ?? '';
      if (key.isEmpty) continue;
      // A local item is the recovery source; preserve it on same-ID conflicts.
      merged[key] = item;
    }
    final records = merged.values.toList()
      ..sort((a, b) => (DateTime.tryParse(b['created_at']?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0))
          .compareTo(DateTime.tryParse(a['created_at']?.toString() ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0)));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_archiveKey, jsonEncode(records.take(100).toList()));

    final writes = records.take(100).map((item) => {
      'user_id': intelligenceUser.id,
      'record_key': item['id'].toString(),
      'payload': item,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).toList();
    if (writes.isNotEmpty) {
      await cloud.client.from('nirve_writing_archive').upsert(
        writes,
        onConflict: 'user_id,record_key',
      );
    }
    return records.take(100).toList();
  }

  Future<void> saveSession({required Map<String, dynamic> result, required int wordCount, required String context, required String essay}) async {
    if (!isSignedIn) return;
    await _refreshIfNeeded();
    final response = await http.post(
      Uri.parse('$_supabase/rest/v1/sessions'),
      headers: {
        'apikey': _anonKey,
        'Authorization': 'Bearer ${_session!['access_token']}',
        'Content-Type': 'application/json',
        'Prefer': 'return=minimal',
      },
      body: jsonEncode({
        'user_id': user?['id'],
        'ctx': context,
        'band': result['band'],
        'writing_score': result['writing_score'],
        'thinking_score': result['thinking_score'],
        'word_count': wordCount,
        'essay_preview': essay.substring(0, essay.length > 200 ? 200 : essay.length),
      }),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NirveException('Analysis completed, but cloud history could not be saved.');
    }
  }

  Future<List<Map<String, dynamic>>> loadHistory() async {
    if (!isSignedIn) return [];
    await _refreshIfNeeded();
    final uri = Uri.parse('$_supabase/rest/v1/sessions').replace(queryParameters: {
      'select': 'id,ctx,band,writing_score,thinking_score,word_count,essay_preview,created_at',
      'user_id': 'eq.${user?['id']}',
      'order': 'created_at.desc',
      'limit': '50',
    });
    final response = await http.get(uri, headers: {
      'apikey': _anonKey,
      'Authorization': 'Bearer ${_session!['access_token']}',
    });
    if (response.statusCode < 200 || response.statusCode >= 300) return [];
    final data = jsonDecode(response.body);
    return data is List ? data.map((e) => Map<String, dynamic>.from(e as Map)).toList() : [];
  }

  Future<NirveAnalysis> analyze({
    required String prompt,
    required String idempotencyKey,
  }) async {
    if (!isSignedIn) throw NirveException('Please sign in to analyze your writing.');
    await _refreshIfNeeded();
    final response = await http.post(
      _apiUri,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer ${_session!['access_token']}',
        'x-idempotency-key': idempotencyKey,
      },
      body: jsonEncode({
        'model': 'openai/gpt-oss-120b',
        'messages': [{'role': 'user', 'content': prompt}],
        'temperature': 0.3,
        'max_tokens': 1500,
        'response_format': {'type': 'json_object'},
      }),
    );
    final data = _decode(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = data['error'];
      final message = error is Map ? error['message']?.toString() : null;
      throw NirveException(message ?? 'NIRVE analysis failed (${response.statusCode}).');
    }
    final choices = data['choices'];
    if (choices is! List || choices.isEmpty) {
      throw NirveException('NIRVE returned an incomplete analysis.');
    }
    final message = (choices.first as Map)['message'];
    final content = message is Map ? message['content'] : null;
    if (content is! String) throw NirveException('NIRVE returned an unreadable result.');
    try {
      return NirveAnalysis(
        result: Map<String, dynamic>.from(jsonDecode(content) as Map),
        runId: response.headers['x-nirve-run'],
        plan: response.headers['x-nirve-plan'] ?? 'free',
        used: int.tryParse(response.headers['x-nirve-used'] ?? ''),
        limit: int.tryParse(response.headers['x-nirve-limit'] ?? ''),
      );
    } catch (_) {
      throw NirveException('NIRVE returned invalid analysis data.');
    }
  }

  Map<String, dynamic> _decode(http.Response response) {
    try { return Map<String, dynamic>.from(jsonDecode(response.body) as Map); }
    catch (_) { return {}; }
  }

  String _message(Map<String, dynamic> data, String fallback) {
    final value = data['msg'] ?? data['message'] ?? data['error_description'];
    if (value is String && value.isNotEmpty) return value;
    if (data['error'] is String) return data['error'] as String;
    return fallback;
  }
}

class NirveAnalysis {
  const NirveAnalysis({required this.result, this.runId, this.plan, this.used, this.limit});
  final Map<String, dynamic> result;
  final String? runId;
  final String? plan;
  final int? used;
  final int? limit;
}

class NirveException implements Exception {
  const NirveException(this.message);
  final String message;
  @override
  String toString() => message;
}
