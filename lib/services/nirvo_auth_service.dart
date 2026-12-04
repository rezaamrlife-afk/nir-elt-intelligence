import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Authentication adapter for the original NIRVO Supabase project.
/// Its auth identity and existing sessions table stay separate from NIR Intelligence.
class NirvoAuthService {
  NirvoAuthService._();
  static final NirvoAuthService instance = NirvoAuthService._();

  static const String projectUrl = 'https://liixgxwpcxusocpixadt.supabase.co';
  static const String publishableKey =
      'sb_publishable_XCepI_R9piNQUZSlIcyDiw_ZFaxqzvd';
  static const String _refreshKey = 'nirvo_original_refresh_token_v1';

  final SupabaseClient client = SupabaseClient(projectUrl, publishableKey);
  bool _initialized = false;
  bool _initializing = false;

  User? get currentUser => _initialized ? client.auth.currentUser : null;

  Future<void> initialize() async {
    if (_initialized || _initializing) return;
    _initializing = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final refreshToken = prefs.getString(_refreshKey);
      if (refreshToken != null && refreshToken.isNotEmpty) {
        try {
          final restored = await client.auth.setSession(refreshToken);
          final nextToken = restored.session?.refreshToken;
          if (nextToken != null) await prefs.setString(_refreshKey, nextToken);
        } catch (_) {
          await prefs.remove(_refreshKey);
        }
      }
      client.auth.onAuthStateChange.listen((state) async {
        final token = state.session?.refreshToken;
        final storage = await SharedPreferences.getInstance();
        if (token != null && token.isNotEmpty) {
          await storage.setString(_refreshKey, token);
        } else if (state.event == AuthChangeEvent.signedOut) {
          await storage.remove(_refreshKey);
        }
      });
      _initialized = true;
    } finally {
      _initializing = false;
    }
  }

  Future<void> signIn(String email, String password) async {
    await initialize();
    final response = await client.auth.signInWithPassword(
      email: email.trim(), password: password);
    final token = response.session?.refreshToken;
    if (token != null) {
      await (await SharedPreferences.getInstance()).setString(_refreshKey, token);
    }
  }

  Future<void> signUp(String email, String password, {String firstName = ''}) async {
    await initialize();
    final response = await client.auth.signUp(
      email: email.trim(),
      password: password,
      data: {'first_name': firstName.trim()},
    );
    final token = response.session?.refreshToken;
    if (token != null) {
      await (await SharedPreferences.getInstance()).setString(_refreshKey, token);
    }
  }

  Future<void> resetPassword(String email) async {
    await initialize();
    await client.auth.resetPasswordForEmail(email.trim());
  }

  Future<void> updateProfile(Map<String, dynamic> data) async {
    await initialize();
    await client.auth.updateUser(UserAttributes(data: data));
  }

  Future<void> signOut() async {
    await initialize();
    await client.auth.signOut();
    await (await SharedPreferences.getInstance()).remove(_refreshKey);
  }
}
