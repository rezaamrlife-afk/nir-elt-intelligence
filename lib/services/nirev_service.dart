import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Separate NIREV Supabase identity and storage.
class NirevService {
  NirevService._() {
    // Listen before initialization so a recovery callback is not missed.
    client.auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.passwordRecovery) {
        _passwordRecoveryPending = true;
      }
    });
  }

  static final instance = NirevService._();
  static const primaryEmail = 'rez.amrlife@gmail.com';
  static const url = 'https://odzuzbazeysyxlwczjax.supabase.co';
  static const key = 'sb_publishable_CKMZ3EEdqPjgDMKO6gQuUQ_jIQtD2qO';
  static const tokenKey = 'nirev_original_refresh_token_v1';

  final client = SupabaseClient(url, key);
  bool ready = false;
  bool _passwordRecoveryPending = false;
  Future<void>? _initializing;

  User? get user => ready ? client.auth.currentUser : null;
  bool get passwordRecoveryPending =>
      _passwordRecoveryPending || _hasRecoveryCallback;

  bool get _hasRecoveryCallback {
    if (!kIsWeb) return false;
    try {
      final fragment = Uri.splitQueryString(Uri.base.fragment);
      final query = Uri.base.queryParameters;
      return fragment['type'] == 'recovery' || query['type'] == 'recovery';
    } catch (_) {
      return false;
    }
  }

  Future<void> initialize() {
    if (ready) return Future<void>.value();
    return _initializing ??= _initialize();
  }

  Future<void> _initialize() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(tokenKey);

      // Never overwrite the one-time recovery session with an older saved session.
      if (!_hasRecoveryCallback &&
          !_passwordRecoveryPending &&
          token != null &&
          token.isNotEmpty) {
        try {
          await client.auth.setSession(token);
        } catch (_) {
          await prefs.remove(tokenKey);
        }
      }

      client.auth.onAuthStateChange.listen((state) async {
        final refreshToken = state.session?.refreshToken;
        if (refreshToken != null && refreshToken.isNotEmpty) {
          await prefs.setString(tokenKey, refreshToken);
        } else if (state.event == AuthChangeEvent.signedOut) {
          await prefs.remove(tokenKey);
        }
        if (state.event == AuthChangeEvent.passwordRecovery) {
          _passwordRecoveryPending = true;
        }
      });
      ready = true;
    } finally {
      _initializing = null;
    }
  }

  Future<void> signIn(String email, String password) async {
    await initialize();
    final result = await client.auth.signInWithPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );
    final refreshToken = result.session?.refreshToken;
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await (await SharedPreferences.getInstance())
          .setString(tokenKey, refreshToken);
    }
    _passwordRecoveryPending = false;
  }

  /// Returns true when Supabase created an authenticated session immediately.
  /// Returns false when email confirmation is required; account creation still succeeded.
  Future<bool> signUp(
    String email,
    String password,
    String name,
    String role,
  ) async {
    await initialize();
    final result = await client.auth.signUp(
      email: email.trim().toLowerCase(),
      password: password,
      data: {'full_name': name.trim(), 'role': role},
    );
    final refreshToken = result.session?.refreshToken;
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await (await SharedPreferences.getInstance())
          .setString(tokenKey, refreshToken);
      return true;
    }
    return false;
  }

  Future<void> sendPasswordReset(String email) async {
    await initialize();
    await client.auth.resetPasswordForEmail(email.trim().toLowerCase());
  }

  Future<void> updatePassword(String password) async {
    await initialize();
    final result = await client.auth.updateUser(
      UserAttributes(password: password),
    );
    final refreshToken = result.session?.refreshToken ??
        client.auth.currentSession?.refreshToken;
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await (await SharedPreferences.getInstance())
          .setString(tokenKey, refreshToken);
    }
    _passwordRecoveryPending = false;
  }

  Future<void> signOut() async {
    await initialize();
    await client.auth.signOut();
    await (await SharedPreferences.getInstance()).remove(tokenKey);
    _passwordRecoveryPending = false;
  }

  Uri get _apiUri => kIsWeb
      ? Uri.base.resolve('/nirev-api/groq')
      : Uri.parse('https://nirev-nir-academy-ai.vercel.app/api/groq');

  Future<String> ask(String system, String prompt) async {
    final response = await http
        .post(
          _apiUri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'model': 'openai/gpt-oss-120b',
            'temperature': 0.35,
            'max_tokens': 3000,
            'messages': [
              {'role': 'system', 'content': system},
              {'role': 'user', 'content': prompt},
            ],
          }),
        )
        .timeout(const Duration(seconds: 75));
    final data = jsonDecode(response.body);
    if (data is! Map) throw const FormatException('Invalid NIREV response');
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(data['error'] ?? 'NIREV AI error');
    }
    final choices = data['choices'];
    if (choices is List && choices.isNotEmpty && choices.first is Map) {
      final message = (choices.first as Map)['message'];
      if (message is Map) return message['content']?.toString() ?? '';
    }
    throw const FormatException('Empty NIREV response');
  }

  Future<List<Map<String, dynamic>>> rows(String table) async {
    final currentUser = user;
    if (currentUser == null) return [];
    final response = await client
        .from(table)
        .select('*')
        .eq('user_id', currentUser.id)
        .order('created_at', ascending: false)
        .limit(100);
    return response.map((row) => Map<String, dynamic>.from(row)).toList();
  }
}
