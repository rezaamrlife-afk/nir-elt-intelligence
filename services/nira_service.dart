import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Native client for the original NIRA AI service.
///
/// Authentication and generation remain on NIRA's existing Supabase/Vercel
/// infrastructure. No NIRA secrets or service-role keys are shipped here.
class NiraService {
  NiraService._();
  static final NiraService instance = NiraService._();

  static const String _supabaseUrl = 'https://ailaesudrrqpprmgotgf.supabase.co';
  static const String _supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImFpbGFlc3VkcnJxcHBybWdvdGdmIiwicm9sZSI6ImFub24iLCJpYXQiOjE3Nzg5MjkzMzEsImV4cCI6MjA5NDUwNTMzMX0.mSPq_j_l9ph_AVEy15QdItgCNQtrj27j-z2PY5OBQSA';
  static const String _apiUrl = 'https://nir-academy-ai.vercel.app/api/generate';

  final http.Client _http = http.Client();
  String? _accessToken;
  String? _email;
  String? _userId;
  String? _refreshToken;
  DateTime? _expiresAt;
  String _plan = 'free';

  bool get isSignedIn => _accessToken != null;
  String? get email => _email;
  String? get userId => _userId;
  String get plan => _plan;


  Future<void> _persistSession() async {
    final prefs = await SharedPreferences.getInstance();
    final refresh = _refreshToken;
    if (refresh == null || refresh.isEmpty) return;
    await prefs.setString('nira_refresh_token', refresh);
    if (_expiresAt != null) {
      await prefs.setInt('nira_expires_at', _expiresAt!.millisecondsSinceEpoch);
    }
  }

  Future<void> restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final refresh = prefs.getString('nira_refresh_token');
    if (refresh == null || refresh.isEmpty) return;
    _refreshToken = refresh;
    final expiry = prefs.getInt('nira_expires_at');
    _expiresAt = expiry == null ? null : DateTime.fromMillisecondsSinceEpoch(expiry);
    try {
      await refreshSession();
    } catch (_) {
      await signOut();
    }
  }

  Future<void> refreshSession() async {
    final refresh = _refreshToken;
    if (refresh == null || refresh.isEmpty) {
      throw const NiraException('Your NIRA session expired. Please sign in again.');
    }
    final response = await _http.post(
      Uri.parse('$_supabaseUrl/auth/v1/token?grant_type=refresh_token'),
      headers: {'apikey': _supabaseAnonKey, 'Content-Type': 'application/json'},
      body: jsonEncode({'refresh_token': refresh}),
    ).timeout(const Duration(seconds: 20));
    final data = _decode(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NiraException(_errorMessage(data, 'Your NIRA session expired. Please sign in again.'));
    }
    final token = data['access_token']?.toString();
    final nextRefresh = data['refresh_token']?.toString();
    if (token == null || token.isEmpty || nextRefresh == null || nextRefresh.isEmpty) {
      throw const NiraException('NIRA session refresh returned incomplete credentials.');
    }
    _accessToken = token;
    _refreshToken = nextRefresh;
    final expiresIn = data['expires_in'];
    _expiresAt = DateTime.now().add(Duration(seconds: expiresIn is num ? expiresIn.toInt() : 3600));
    final user = data['user'];
    _email = user is Map ? user['email']?.toString() : _email;
    _userId = user is Map ? user['id']?.toString() : _userId;
    final metadata = user is Map && user['app_metadata'] is Map ? user['app_metadata'] as Map : const {};
    _plan = metadata['plan'] == 'pro' ? 'pro' : 'free';
    await _persistSession();
  }

  Future<void> _ensureFreshSession() async {
    if (_accessToken == null) {
      throw const NiraException('Sign in to NIRA first.');
    }
    final expiry = _expiresAt;
    if (expiry == null || expiry.isBefore(DateTime.now().add(const Duration(minutes: 2)))) {
      await refreshSession();
    }
  }

  Future<bool> signUp({required String email, required String password}) async {
    final response = await _http.post(
      Uri.parse('$_supabaseUrl/auth/v1/signup'),
      headers: {'apikey': _supabaseAnonKey, 'Content-Type': 'application/json'},
      body: jsonEncode({
        'email': email.trim(),
        'password': password,
        'options': {'emailRedirectTo': 'https://nir-academy-ai.vercel.app'},
      }),
    ).timeout(const Duration(seconds: 20));
    final data = _decode(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NiraException(_errorMessage(data, 'Could not create your NIRA account.'));
    }
    final token = data['access_token']?.toString();
    final refresh = data['refresh_token']?.toString();
    if (token == null || token.isEmpty || refresh == null || refresh.isEmpty) return false;
    _accessToken = token;
    _refreshToken = refresh;
    final expiresIn = data['expires_in'];
    _expiresAt = DateTime.now().add(Duration(seconds: expiresIn is num ? expiresIn.toInt() : 3600));
    final user = data['user'];
    _email = user is Map ? user['email']?.toString() : email.trim();
    _userId = user is Map ? user['id']?.toString() : null;
    final metadata = user is Map && user['app_metadata'] is Map ? user['app_metadata'] as Map : const {};
    _plan = metadata['plan'] == 'pro' ? 'pro' : 'free';
    await _persistSession();
    return true;
  }

  Future<void> sendPasswordReset(String email) async {
    if (email.trim().isEmpty) throw const NiraException('Enter your NIRA account email first.');
    final response = await _http.post(
      Uri.parse('$_supabaseUrl/auth/v1/recover').replace(
        queryParameters: {'redirect_to': 'https://nir-academy-ai.vercel.app'},
      ),
      headers: {'apikey': _supabaseAnonKey, 'Content-Type': 'application/json'},
      body: jsonEncode({'email': email.trim()}),
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NiraException(_errorMessage(_decode(response), 'Could not send the password reset email.'));
    }
  }

  Future<void> signIn({required String email, required String password}) async {
    final uri = Uri.parse('$_supabaseUrl/auth/v1/token?grant_type=password');
    final response = await _http
        .post(
          uri,
          headers: {
            'apikey': _supabaseAnonKey,
            'Content-Type': 'application/json',
          },
          body: jsonEncode({'email': email.trim(), 'password': password}),
        )
        .timeout(const Duration(seconds: 20));

    final data = _decode(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NiraException(_errorMessage(data, 'Sign-in failed.'));
    }
    final token = data['access_token']?.toString();
    if (token == null || token.isEmpty) {
      throw const NiraException('NIRA did not return a valid session.');
    }
    _accessToken = token;
    _refreshToken = data['refresh_token']?.toString();
    final expiresIn = data['expires_in'];
    _expiresAt = DateTime.now().add(Duration(seconds: expiresIn is num ? expiresIn.toInt() : 3600));
    final user = data['user'];
    _email = user is Map ? user['email']?.toString() : email.trim();
    _userId = user is Map ? user['id']?.toString() : null;
    final metadata = user is Map && user['app_metadata'] is Map ? user['app_metadata'] as Map : const {};
    _plan = metadata['plan'] == 'pro' ? 'pro' : 'free';
    await _persistSession();
  }

  Future<void> signOut() async {
    final token = _accessToken;
    if (token != null) {
      try {
        await _http.post(
          Uri.parse('$_supabaseUrl/auth/v1/logout'),
          headers: {'apikey': _supabaseAnonKey, 'Authorization': 'Bearer $token'},
        ).timeout(const Duration(seconds: 10));
      } catch (_) {
        // Local credentials are cleared even if the remote revoke is unavailable.
      }
    }
    _accessToken = null;
    _email = null;
    _userId = null;
    _plan = 'free';
    _refreshToken = null;
    _expiresAt = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('nira_refresh_token');
    await prefs.remove('nira_expires_at');
  }

  Future<String> generate(String prompt) => generateMessages([
        {'role': 'user', 'content': prompt},
      ]);

  Future<String> generateMessages(List<Map<String, String>> messages) async {
    await _ensureFreshSession();
    final token = _accessToken!;
    if (messages.isEmpty) throw const NiraException('Enter a prompt first.');

    final response = await _http
        .post(
          Uri.parse(_apiUrl),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'model': 'claude-sonnet-4-20250514',
            'max_tokens': 2500,
            'messages': messages,
          }),
        )
        .timeout(const Duration(seconds: 35));

    final data = _decode(response);
    if (response.statusCode == 401) {
      await signOut();
      throw const NiraException('Your NIRA session expired. Please sign in again.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NiraException(_errorMessage(data, 'NIRA generation failed (${response.statusCode}).'));
    }

    final blocks = data['content'];
    if (blocks is List) {
      final text = blocks
          .whereType<Map>()
          .map((block) => block['text']?.toString() ?? '')
          .join()
          .trim();
      if (text.isNotEmpty) return text;
    }
    throw const NiraException('NIRA returned an empty response.');
  }


  Future<Map<String, String>?> searchVocabularyImage(String word) async {
    final query = word.trim();
    if (query.isEmpty || query.length > 80) return null;
    final uri = Uri.parse('https://nir-academy-ai.vercel.app/api/images')
        .replace(queryParameters: {'q': query});
    try {
      final response = await _http.get(uri).timeout(const Duration(seconds: 9));
      if (response.statusCode < 200 || response.statusCode >= 300) return null;
      final data = _decode(response);
      final imageUrl = data['url']?.toString();
      final pageUrl = data['pageURL']?.toString();
      if (imageUrl == null || pageUrl == null || data['error'] != null) return null;
      return {'word': query, 'url': imageUrl, 'pageURL': pageUrl};
    } catch (_) {
      return null;
    }
  }

  Future<int> loadTodayUsage() async {
    await _ensureFreshSession();
    final token = _accessToken!;
    final uid = _userId;
    if (uid == null) throw const NiraException('Sign in to NIRA first.');
    final today = DateTime.now().toUtc().toIso8601String().substring(0, 10);
    final uri = Uri.parse('$_supabaseUrl/rest/v1/usage_daily').replace(queryParameters: {
      'select': 'usage_count',
      'user_id': 'eq.$uid',
      'date': 'eq.$today',
      'tool': 'eq.general',
      'limit': '1',
    });
    final response = await _http.get(uri, headers: _restHeaders(token)).timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NiraException(_errorMessage(_decode(response), 'Could not load NIRA usage.'));
    }
    final data = jsonDecode(response.body);
    if (data is List && data.isNotEmpty && data.first is Map) {
      final count = (data.first as Map)['usage_count'];
      return count is num ? count.toInt() : 0;
    }
    return 0;
  }

  Future<Map<String, dynamic>> loadProfile() async {
    await _ensureFreshSession();
    final token = _accessToken!;
    final response = await _http.get(
      Uri.parse('$_supabaseUrl/auth/v1/user'),
      headers: _restHeaders(token),
    ).timeout(const Duration(seconds: 20));
    final data = _decode(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NiraException(_errorMessage(data, 'Could not load NIRA profile.'));
    }
    return data;
  }

  Future<Map<String, dynamic>> loadAnalytics() async {
    await _ensureFreshSession();
    final token = _accessToken!;
    final uid = _userId;
    if (uid == null) throw const NiraException('Sign in to NIRA first.');
    final uri = Uri.parse('$_supabaseUrl/rest/v1/nira_requests').replace(queryParameters: {
      'select': 'tool,success',
      'user_id': 'eq.$uid',
      'order': 'created_at.desc',
    });
    final response = await _http.get(
      uri,
      headers: {..._restHeaders(token), 'Prefer': 'count=exact', 'Range': '0-999'},
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NiraException(_errorMessage(_decode(response), 'Could not load NIRA analytics.'));
    }
    final rows = jsonDecode(response.body);
    final tools = <String, int>{};
    var successful = 0;
    var failed = 0;
    if (rows is List) {
      for (final row in rows.whereType<Map>()) {
        final tool = row['tool']?.toString() ?? 'general';
        tools[tool] = (tools[tool] ?? 0) + 1;
        if (row['success'] == true) {
          successful++;
        } else {
          failed++;
        }
      }
    }
    final range = response.headers['content-range'] ?? '';
    final totalText = range.contains('/') ? range.split('/').last : '';
    final total = int.tryParse(totalText) ?? (rows is List ? rows.length : 0);
    return {
      'total': total,
      'sampled': rows is List ? rows.length : 0,
      'successful': successful,
      'failed': failed,
      'tools': tools,
    };
  }

  Future<List<Map<String, dynamic>>> loadSavedWork() async {
    await _ensureFreshSession();
    final token = _accessToken;
    final uid = _userId;
    if (token == null || uid == null) throw const NiraException('Sign in to NIRA first.');
    final uri = Uri.parse('$_supabaseUrl/rest/v1/saved_prompts').replace(queryParameters: {
      'select': 'id,user_id,content,tool,created_at,title,output,starred,folder',
      'user_id': 'eq.$uid',
      'order': 'created_at.desc',
      'limit': '100',
    });
    final response = await _http.get(uri, headers: _restHeaders(token)).timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NiraException(_errorMessage(_decode(response), 'Could not load saved NIRA work.'));
    }
    final data = jsonDecode(response.body);
    if (data is! List) return [];
    return data.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList();
  }


  Future<List<Map<String, dynamic>>> loadActivityHistory() async {
    await _ensureFreshSession();
    final token = _accessToken;
    final uid = _userId;
    if (token == null || uid == null) throw const NiraException('Sign in to NIRA first.');
    final uri = Uri.parse('$_supabaseUrl/rest/v1/nira_requests').replace(queryParameters: {
      'select': 'tool,created_at,duration_ms,success,error_msg',
      'user_id': 'eq.$uid',
      'order': 'created_at.desc',
      'limit': '50',
    });
    final response = await _http.get(uri, headers: _restHeaders(token)).timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NiraException(_errorMessage(_decode(response), 'Could not load NIRA activity history.'));
    }
    final data = jsonDecode(response.body);
    if (data is! List) return [];
    return data.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> saveOutput({required String title, required String content, required String output, required String tool}) async {
    await _ensureFreshSession();
    final token = _accessToken;
    final uid = _userId;
    if (token == null || uid == null) throw const NiraException('Sign in to NIRA first.');
    final now = DateTime.now().toUtc().toIso8601String();
    final response = await _http.post(
      Uri.parse('$_supabaseUrl/rest/v1/saved_prompts'),
      headers: {..._restHeaders(token), 'Prefer': 'return=minimal'},
      body: jsonEncode({
        'user_id': uid,
        'title': title.trim().isEmpty ? output.substring(0, output.length > 80 ? 80 : output.length) : title.trim(),
        'content': content,
        'output': output,
        'tool': tool,
        'folder': tool,
        'starred': false,
        'created_at': now,
      }),
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NiraException(_errorMessage(_decode(response), 'Could not save to NIRA Workspace.'));
    }
  }

  Future<void> setSavedStar(String id, bool starred) async {
    await _ensureFreshSession();
    final token = _accessToken;
    final uid = _userId;
    if (token == null || uid == null) throw const NiraException('Sign in to NIRA first.');
    final uri = Uri.parse('$_supabaseUrl/rest/v1/saved_prompts').replace(queryParameters: {
      'id': 'eq.$id',
      'user_id': 'eq.$uid',
    });
    final response = await _http.patch(
      uri,
      headers: {..._restHeaders(token), 'Prefer': 'return=minimal'},
      body: jsonEncode({'starred': starred}),
    ).timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NiraException(_errorMessage(_decode(response), 'Could not update saved item.'));
    }
  }

  Future<void> deleteSavedWork(String id) async {
    await _ensureFreshSession();
    final token = _accessToken;
    final uid = _userId;
    if (token == null || uid == null) throw const NiraException('Sign in to NIRA first.');
    final uri = Uri.parse('$_supabaseUrl/rest/v1/saved_prompts').replace(queryParameters: {
      'id': 'eq.$id',
      'user_id': 'eq.$uid',
    });
    final response = await _http.delete(uri, headers: _restHeaders(token)).timeout(const Duration(seconds: 20));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NiraException(_errorMessage(_decode(response), 'Could not delete saved item.'));
    }
  }

  Map<String, String> _restHeaders(String token) => {
        'apikey': _supabaseAnonKey,
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      };

  Future<void> logRequest({required String tool, required bool success, int? durationMs, String? error}) async {
    await _ensureFreshSession();
    final token = _accessToken;
    final uid = _userId;
    if (token == null || uid == null) return;
    final response = await _http.post(
      Uri.parse('$_supabaseUrl/rest/v1/nira_requests'),
      headers: {..._restHeaders(token), 'Prefer': 'return=minimal'},
      body: jsonEncode({
        'user_id': uid,
        'tool': tool,
        'created_at': DateTime.now().toUtc().toIso8601String(),
        'duration_ms': durationMs,
        'success': success,
        'error_msg': error,
      }),
    ).timeout(const Duration(seconds: 15));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NiraException(_errorMessage(_decode(response), 'Could not update NIRA activity history.'));
    }
  }

  Map<String, dynamic> _decode(http.Response response) {
    try {
      final value = jsonDecode(response.body);
      if (value is Map) return Map<String, dynamic>.from(value);
    } catch (_) {
      // A non-JSON error body is handled by the caller's fallback message.
    }
    return {};
  }

  String _errorMessage(Map<String, dynamic> data, String fallback) {
    final message = data['msg'] ?? data['message'] ?? data['error_description'] ?? data['error'];
    return message is String && message.trim().isNotEmpty ? message : fallback;
  }
}

class NiraException implements Exception {
  const NiraException(this.message);
  final String message;
  @override
  String toString() => message;
}
