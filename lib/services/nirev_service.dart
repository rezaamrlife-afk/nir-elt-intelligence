import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Separate NIREV Supabase identity and storage.
class NirevService {
  NirevService._();
  static final instance=NirevService._();
  static const url='https://odzuzbazeysyxlwczjax.supabase.co';
  static const key='sb_publishable_CKMZ3EEdqPjgDMKO6gQuUQ_jIQtD2qO';
  static const tokenKey='nirev_original_refresh_token_v1';
  final client=SupabaseClient(url,key);
  bool ready=false;
  Future<void>? _initializing;
  User? get user=>ready?client.auth.currentUser:null;
  Future<void> initialize() {
    if(ready)return Future<void>.value();
    return _initializing ??= _initialize();
  }
  Future<void> _initialize() async {
    try {
      final p=await SharedPreferences.getInstance(), t=p.getString(tokenKey);
      if(t!=null&&t.isNotEmpty){try{await client.auth.setSession(t);}catch(_){await p.remove(tokenKey);}}
      client.auth.onAuthStateChange.listen((s) async {
        final prefs=await SharedPreferences.getInstance(), token=s.session?.refreshToken;
        if(token!=null&&token.isNotEmpty){await prefs.setString(tokenKey,token);}
        else if(s.event==AuthChangeEvent.signedOut){await prefs.remove(tokenKey);}
      });
      ready=true;
    } finally {_initializing=null;}
  }
  Future<void> signIn(String e,String p) async {
    await initialize(); final r=await client.auth.signInWithPassword(email:e.trim(),password:p);
    final t=r.session?.refreshToken; if(t!=null)await (await SharedPreferences.getInstance()).setString(tokenKey,t);
  }
  /// Returns true when Supabase created an authenticated session immediately.
  /// Returns false when email confirmation is required; account creation still succeeded.
  Future<bool> signUp(String e,String p,String n,String role) async {
    await initialize();
    final r=await client.auth.signUp(
      email:e.trim(),
      password:p,
      data:{'full_name':n.trim(),'role':role},
    );
    final t=r.session?.refreshToken;
    if(t!=null&&t.isNotEmpty){
      await (await SharedPreferences.getInstance()).setString(tokenKey,t);
      return true;
    }
    return false;
  }
  Future<void> sendPasswordReset(String email) async {
    await initialize();
    await client.auth.resetPasswordForEmail(email.trim());
  }
  Future<void> signOut() async {
    await initialize(); await client.auth.signOut(); await (await SharedPreferences.getInstance()).remove(tokenKey);
  }
  Uri get _apiUri => kIsWeb ? Uri.base.resolve('/nirev-api/groq') : Uri.parse('https://nirev-nir-academy-ai.vercel.app/api/groq');
  Future<String> ask(String system,String prompt) async {
    final r=await http.post(_apiUri,headers:const {'Content-Type':'application/json'},
      body:jsonEncode({'model':'openai/gpt-oss-120b','temperature':0.35,'max_tokens':3000,'messages':[{'role':'system','content':system},{'role':'user','content':prompt}]})).timeout(const Duration(seconds:75));
    final d=jsonDecode(r.body); if(d is! Map)throw const FormatException('Invalid NIREV response');
    if(r.statusCode<200||r.statusCode>=300)throw Exception(d['error']??'NIREV AI error');
    final c=d['choices']; if(c is List&&c.isNotEmpty&&c.first is Map){final m=(c.first as Map)['message'];if(m is Map)return m['content']?.toString()??'';}
    throw const FormatException('Empty NIREV response');
  }
  Future<List<Map<String,dynamic>>> rows(String table) async {
    final u=user;if(u==null)return [];
    final r=await client.from(table).select('*').eq('user_id',u.id).order('created_at',ascending:false).limit(100);
    return r.map((e)=>Map<String,dynamic>.from(e)).toList();
  }
}