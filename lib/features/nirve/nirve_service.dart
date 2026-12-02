import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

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
    final response = await http.post(Uri.parse(_api), headers: {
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
    ].join('\\n');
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
    ].join('\\n');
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
    ].join('\\n');
    return _followup('training_evaluate', prompt, runId);
  }

  Future<Map<String,dynamic>> proofread({required String essay, required String runId}) {
    final sentences = essay.split(RegExp(r'(?<=[.!?])\\s+')).where((s)=>s.trim().isNotEmpty).toList();
    final numbered = [for(var i=0;i<sentences.length;i++) '[${i+1}] ${sentences[i]}'].join('\\n');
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
    ].join('\\n');
    return _followup('proofread', prompt, runId);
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
      Uri.parse(_api),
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
