import 'dart:convert';

import 'package:http/http.dart' as http;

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

  bool get isSignedIn => _accessToken != null;
  String? get email => _email;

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
    _email = data['user'] is Map
        ? (data['user'] as Map)['email']?.toString()
        : email.trim();
  }

  void signOut() {
    _accessToken = null;
    _email = null;
  }

  Future<String> generate(String prompt) async {
    final token = _accessToken;
    if (token == null) throw const NiraException('Sign in to NIRA first.');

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
            'messages': [
              {'role': 'user', 'content': prompt}
            ],
          }),
        )
        .timeout(const Duration(seconds: 35));

    final data = _decode(response);
    if (response.statusCode == 401) {
      signOut();
      throw const NiraException('Your NIRA session expired. Please sign in again.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NiraException(_errorMessage(data, 'NIRA generation failed (' + response.statusCode.toString() + ').'));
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
