import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Uses the original standalone NIRON Supabase identity; no new project or schema.
class NironAuthService {
  NironAuthService._();
  static final NironAuthService instance = NironAuthService._();

  static const projectUrl = 'https://kkjnbzfvgfwczipevkye.supabase.co';
  static const publishableKey = 'sb_publishable_aO2mufRNG0RJLXFzV-ox8w_oyL1K0Kh';
  static const _refreshKey = 'niron_original_refresh_token_v1';

  final SupabaseClient client = SupabaseClient(projectUrl, publishableKey);
  bool _ready = false;
  bool _loading = false;
  User? get currentUser => _ready ? client.auth.currentUser : null;

  Future<void> initialize() async {
    if (_ready || _loading) return;
    _loading = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(_refreshKey);
      if (token != null && token.isNotEmpty) {
        try {
          final restored = await client.auth.setSession(token);
          final next = restored.session?.refreshToken;
          if (next != null) await prefs.setString(_refreshKey, next);
        } catch (_) {
          await prefs.remove(_refreshKey);
        }
      }
      client.auth.onAuthStateChange.listen((state) async {
        final next = state.session?.refreshToken;
        final storage = await SharedPreferences.getInstance();
        if (next != null && next.isNotEmpty) {
          await storage.setString(_refreshKey, next);
        } else if (state.event == AuthChangeEvent.signedOut) {
          await storage.remove(_refreshKey);
        }
      });
      _ready = true;
    } finally {
      _loading = false;
    }
  }

  Future<void> signIn(String email, String password) async {
    await initialize();
    await client.auth.signInWithPassword(email: email.trim(), password: password);
  }

  Future<void> signUp(String email, String password, String name) async {
    await initialize();
    final result = await client.auth.signUp(email: email.trim(), password: password,
      data: {'full_name': name.trim()});
    if (result.session == null) {
      throw const AuthException('Check your email to confirm your NIRON account, then sign in.');
    }
  }

  Future<void> resetPassword(String email) async {
    await initialize();
    await client.auth.resetPasswordForEmail(email.trim());
  }

  Future<void> signOut() async {
    await initialize();
    await client.auth.signOut();
    await (await SharedPreferences.getInstance()).remove(_refreshKey);
  }
}
