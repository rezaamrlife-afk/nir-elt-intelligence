import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Isolated NIRVE identity and API client. It deliberately does not read or
/// write NIR Intelligence's Supabase session.
class NirveService {
  NirveService._();
  static final NirveService instance = NirveService._();

  static const _supabase = 'https://jfsypzizwfxxsxvvjicf.supabase.co';
  static const _anonKey = 'sb_publishable_KIROxSkPNHRr-r6DDCRaaQ_QLiXi-kU';
  static const _api = 'https://nirve-nir-academy-ai.vercel.app/api/analyze';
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
