import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../features/niras/niras_models.dart';

class NirasService {
  NirasService._();
  static final instance = NirasService._();
  static const supabaseUrl = 'https://bvwudwvikijmzbutpdtw.supabase.co';
  static const anonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImJ2d3Vkd3Zpa2lqbXpidXRwZHR3Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODA2NDQ5MDgsImV4cCI6MjA5NjIyMDkwOH0.fv_hLbC10KB635C0mZi_lmjwniOtALAwgeK-nwaDtF0';
  static const model = 'openai/gpt-oss-120b';
  static const _sessionKey = 'niras_native_session_v1';
  static const _avatarPrefix = 'niras_avatar_';
  static const _recoveryPendingKey = 'niras_password_recovery_pending_v1';
  final http.Client _http = http.Client();
  Map<String, dynamic>? _session;
  bool _ready = false;
  Future<void>? _initializing;
  bool _passwordRecoveryPending = false;
  String? _passwordRecoveryError;

  bool get isPasswordRecoveryPending => _passwordRecoveryPending;
  String? get passwordRecoveryError => _passwordRecoveryError;

  Map<String, dynamic>? get user => _session?['user'] is Map
      ? Map<String, dynamic>.from(_session!['user'] as Map)
      : null;
  String? get accessToken => _session?['token']?.toString();
  String? get userId => user?['id']?.toString();
  String? get email => user?['email']?.toString();
  bool get isSignedIn => accessToken != null && userId != null;

  Future<void> initialize() {
    if (_ready) return Future<void>.value();
    return _initializing ??= _restore();
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _passwordRecoveryPending = prefs.getBool(_recoveryPendingKey) ?? false;
      final raw = prefs.getString(_sessionKey);
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          _session = Map<String, dynamic>.from(decoded);
          final expiry = int.tryParse((_session?['expires_at'] ?? 0).toString()) ?? 0;
          if (expiry < DateTime.now().millisecondsSinceEpoch + 60000) {
            if (!await refreshSession()) await _clearSession();
          }
        }
      }
    } catch (_) {
      await _clearSession();
    } finally {
      _ready = true;
      _initializing = null;
    }
  }

  Map<String, String> _headers({bool authenticated = true, Map<String, String>? extra}) => {
        'Content-Type': 'application/json',
        'apikey': anonKey,
        'Authorization': 'Bearer ${authenticated ? (accessToken ?? anonKey) : anonKey}',
        ...?extra,
      };

  Future<http.Response> _authCall(Future<http.Response> Function() request) async {
    try {
      return await request().timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw Exception('NIRAS authentication timed out. Please try again.');
    } on http.ClientException {
      throw Exception('Could not connect to NIRAS authentication. Check your connection and try again.');
    }
  }

  static Map<String, String> parseRecoveryFragment(String fragment) {
    if (fragment.isEmpty) return {};
    try { return Uri.splitQueryString(fragment); } catch (_) { return {}; }
  }

  Future<bool> initializePasswordRecovery(Uri uri) async {
    final params = parseRecoveryFragment(uri.fragment);
    final requested = params['type'] == 'recovery' || uri.queryParameters['niras_recovery'] == '1';
    if (!requested) {
      final prefs = await SharedPreferences.getInstance();
      _passwordRecoveryPending = prefs.getBool(_recoveryPendingKey) ?? false;
      if (!_passwordRecoveryPending) return false;
      await initialize();
      if (!isSignedIn) _passwordRecoveryError = 'This password reset session has expired. Request a new link.';
      return true;
    }
    await initialize();
    _passwordRecoveryPending = true;
    _passwordRecoveryError = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_recoveryPendingKey, true);
    final providerError = params['error_description'] ?? params['error'];
    if (providerError != null && providerError.isNotEmpty) {
      _passwordRecoveryError = providerError;
      return true;
    }
    final accessToken = params['access_token'];
    if (accessToken == null || accessToken.isEmpty) {
      _passwordRecoveryError = 'This password reset link is invalid or expired. Request a new link.';
      return true;
    }
    try {
      final response = await _authCall(() => _http.get(
        Uri.parse(supabaseUrl + '/auth/v1/user'),
        headers: {'apikey': anonKey, 'Authorization': 'Bearer ' + accessToken, 'Content-Type': 'application/json'},
      ));
      final userData = _decodeResponse(response);
      if (response.statusCode < 200 || response.statusCode >= 300 || userData['id'] == null) {
        throw Exception(_authMessage(userData, response.statusCode));
      }
      await _saveSession({
        'access_token': accessToken,
        'refresh_token': params['refresh_token'] ?? '',
        'expires_in': params['expires_in'] ?? '3600',
        'user': userData,
      });
    } catch (error) {
      _passwordRecoveryError = error.toString().replaceFirst('Exception: ', '');
    }
    return true;
  }

  Future<void> completePasswordRecovery(String password) async {
    if (!_passwordRecoveryPending || _passwordRecoveryError != null || !isSignedIn) {
      throw Exception('This password reset link is no longer valid. Request a new one.');
    }
    await updatePassword(password);
    await _clearSession();
    _passwordRecoveryPending = false;
    _passwordRecoveryError = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_recoveryPendingKey);
  }

  Future<void> cancelPasswordRecovery() async {
    _passwordRecoveryPending = false;
    _passwordRecoveryError = null;
    await _clearSession();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_recoveryPendingKey);
  }

  Future<Map<String, dynamic>> signIn(String email, String password) async {
    await initialize();
    final response = await _authCall(() => _http.post(
      Uri.parse(supabaseUrl + '/auth/v1/token?grant_type=password'),
      headers: _headers(authenticated: false),
      body: jsonEncode({'email': email.trim(), 'password': password}),
    ));
    final data = _decodeResponse(response);
    if (response.statusCode < 200 || response.statusCode >= 300 || data['access_token'] == null) {
      throw Exception(_authMessage(data, response.statusCode));
    }
    await _saveSession(data);
    return data;
  }

  Future<Map<String, dynamic>> signUp(String email, String password, String name) async {
    await initialize();
    final response = await _authCall(() => _http.post(
      Uri.parse(supabaseUrl + '/auth/v1/signup'),
      headers: _headers(authenticated: false),
      body: jsonEncode({'email': email.trim(), 'password': password, 'data': {'full_name': name.trim()}}),
    ));
    final data = _decodeResponse(response);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_authMessage(data, response.statusCode));
    }
    if (data['access_token'] != null) await _saveSession(data);
    return data;
  }

  Future<void> sendPasswordReset(String email) async {
    const redirect = 'https://nir-elt-intelligence.vercel.app/?niras_recovery=1';
    final response = await _authCall(() => _http.post(
      Uri.parse(supabaseUrl + '/auth/v1/recover?redirect_to=' + Uri.encodeComponent(redirect)),
      headers: _headers(authenticated: false),
      body: jsonEncode({'email': email.trim()}),
    ));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_authMessage(_decodeResponse(response), response.statusCode));
    }
  }

  Future<void> updatePassword(String password) async {
    final response = await _authCall(() => _http.put(
      Uri.parse(supabaseUrl + '/auth/v1/user'),
      headers: _headers(),
      body: jsonEncode({'password': password}),
    ));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_authMessage(_decodeResponse(response), response.statusCode));
    }
  }

  Future<void> signOut() async {
    try {
      if (isSignedIn) {
        await _http.post(Uri.parse('$supabaseUrl/auth/v1/logout'), headers: _headers())
            .timeout(const Duration(seconds: 12));
      }
    } finally {
      await _clearSession();
    }
  }

  Future<bool> refreshSession() async {
    final refreshToken = _session?['refresh_token']?.toString();
    if (refreshToken == null || refreshToken.isEmpty) return false;
    try {
      final response = await _http.post(
        Uri.parse('$supabaseUrl/auth/v1/token?grant_type=refresh_token'),
        headers: _headers(authenticated: false),
        body: jsonEncode({'refresh_token': refreshToken}),
      ).timeout(const Duration(seconds: 20));
      final data = _decodeResponse(response);
      if (response.statusCode >= 200 && response.statusCode < 300 && data['access_token'] != null) {
        await _saveSession(data);
        return true;
      }
    } catch (_) {}
    return false;
  }

  Future<void> _saveSession(Map<String, dynamic> data) async {
    final userData = data['user'] is Map ? Map<String, dynamic>.from(data['user'] as Map) : user;
    if (data['access_token'] == null || userData == null) {
      throw Exception('Supabase did not return a complete NIRAS session.');
    }
    final expiresIn = int.tryParse((data['expires_in'] ?? 3600).toString()) ?? 3600;
    _session = {
      'token': data['access_token'],
      'refresh_token': data['refresh_token'] ?? _session?['refresh_token'],
      'user': userData,
      'expires_at': DateTime.now().millisecondsSinceEpoch + expiresIn * 1000,
    };
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, jsonEncode(_session));
    _ready = true;
  }

  Future<void> _clearSession() async {
    _session = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
  }

  Future<http.Response> _authRequest(String path, {
    String method = 'GET',
    Map<String, dynamic>? body,
    Map<String, String>? headers,
  }) async {
    await initialize();
    if (!isSignedIn) throw Exception('Sign in to your NIRAS account to continue.');
    final uri = Uri.parse('$supabaseUrl$path');
    Future<http.Response> send() {
      final merged = _headers(extra: headers);
      switch (method) {
        case 'POST': return _http.post(uri, headers: merged, body: jsonEncode(body));
        case 'PATCH': return _http.patch(uri, headers: merged, body: jsonEncode(body));
        case 'DELETE': return _http.delete(uri, headers: merged);
        default: return _http.get(uri, headers: merged);
      }
    }
    var response = await send().timeout(const Duration(seconds: 25));
    if (response.statusCode == 401) {
      if (await refreshSession()) {
        response = await send().timeout(const Duration(seconds: 25));
      } else {
        await _clearSession();
        throw Exception('Your NIRAS session has expired. Please sign in again.');
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(_authMessage(_decodeResponse(response), response.statusCode));
    }
    return response;
  }

  Future<List<Map<String, dynamic>>> getExams() async {
    final response = await _authRequest('/rest/v1/exams?select=id,title,subject,level,export_count,created_at,updated_at,content&order=updated_at.desc');
    final data = jsonDecode(response.body);
    if (data is! List) throw const FormatException('NIRAS exam library returned an invalid response.');
    return data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
  }

  Future<Map<String, dynamic>> getExam(String id) async {
    final response = await _authRequest('/rest/v1/exams?id=eq.${Uri.encodeQueryComponent(id)}&select=*');
    final data = jsonDecode(response.body);
    if (data is! List || data.isEmpty) throw Exception('The selected NIRAS exam could not be found.');
    return Map<String, dynamic>.from(data.first as Map);
  }

  Future<Map<String, dynamic>> createExam(NirasExam exam) async {
    final response = await _authRequest('/rest/v1/exams', method: 'POST',
      headers: {'Prefer': 'return=representation'}, body: exam.toDatabaseRow(userId!));
    final data = jsonDecode(response.body);
    if (data is! List || data.isEmpty) throw Exception('NIRAS did not save the new exam.');
    return Map<String, dynamic>.from(data.first as Map);
  }

  Future<void> updateExam(NirasExam exam) async {
    if (exam.id == null) throw Exception('This NIRAS exam has no database ID.');
    final payload = exam.toDatabaseRow(userId!)..remove('user_id');
    await _authRequest('/rest/v1/exams?id=eq.${Uri.encodeQueryComponent(exam.id!)}',
      method: 'PATCH', headers: {'Prefer': 'return=minimal'}, body: payload);
  }

  Future<void> deleteExam(String id) async {
    await _authRequest('/rest/v1/exams?id=eq.${Uri.encodeQueryComponent(id)}', method: 'DELETE');
  }

  Future<void> incrementExportCount(String id, int currentCount) async {
    await _authRequest('/rest/v1/exams?id=eq.${Uri.encodeQueryComponent(id)}',
      method: 'PATCH', headers: {'Prefer': 'return=minimal'},
      body: {'export_count': currentCount + 1, 'last_exported_at': DateTime.now().toUtc().toIso8601String()});
  }

  Future<Map<String, dynamic>?> getProfile() async {
    final id = userId;
    if (id == null) return null;
    final response = await _authRequest('/rest/v1/profiles?id=eq.$id&select=*');
    final data = jsonDecode(response.body);
    if (data is! List || data.isEmpty) return null;
    return Map<String, dynamic>.from(data.first as Map);
  }

  Future<void> updateProfileName(String name) async {
    await _authRequest('/rest/v1/profiles?id=eq.$userId', method: 'PATCH',
      headers: {'Prefer': 'return=minimal'}, body: {'full_name': name.trim()});
  }

  Future<void> saveAvatar(String dataUrl) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_avatarPrefix$userId', dataUrl);
  }

  Future<String?> getAvatar() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('$_avatarPrefix$userId');
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      return {'data': decoded};
    } catch (_) { return {'message': response.body}; }
  }

  String _authMessage(Map<String, dynamic> data, int status) {
    final raw = (data['msg'] ?? data['message'] ?? data['error_description'] ?? data['error'] ?? 'Request failed ($status).').toString();
    final lower = raw.toLowerCase();
    if (lower.contains('invalid login credentials')) return 'Email or password is incorrect.';
    if (lower.contains('email not confirmed')) return 'Please confirm your email address before signing in.';
    if (lower.contains('user already registered')) return 'This email is already registered. Please sign in instead.';
    return raw;
  }

  Uri get _groqEndpoint {
    const configured = String.fromEnvironment('NIRAS_GROQ_API_URL');
    if (configured.isNotEmpty) return Uri.parse(configured);
    if (kIsWeb) return Uri.base.resolve('/api/niras-groq');
    return Uri.parse('https://nir-elt-intelligence.vercel.app/api/niras-groq');
  }

  Future<String> groqChat(String systemPrompt, String userPrompt, {int maxTokens = 2000, double temperature = 0.1}) async {
    const delays = [3000, 6000, 12000, 24000];
    Object? lastError;
    for (var attempt = 0; attempt <= delays.length; attempt++) {
      try {
        final response = await _http.post(_groqEndpoint,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({
            'model': model, 'temperature': temperature, 'max_tokens': maxTokens,
            'messages': [
              {'role': 'system', 'content': systemPrompt},
              {'role': 'user', 'content': userPrompt},
            ],
          })).timeout(const Duration(seconds: 55));
        if (response.statusCode >= 200 && response.statusCode < 300) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          final choices = data['choices'];
          if (choices is List && choices.isNotEmpty) {
            final message = (choices.first as Map)['message'];
            final result = (message is Map ? message['content'] : null)?.toString() ?? '';
            if (result.trim().isNotEmpty) return result;
          }
          throw Exception('Groq returned an empty NIRAS response.');
        }
        lastError = Exception('Groq API error: ${response.statusCode} ${response.body}');
        if (![429, 503, 504].contains(response.statusCode) || attempt == delays.length) throw lastError!;
      } on TimeoutException catch (error) {
        lastError = error;
        if (attempt == delays.length) rethrow;
      } on http.ClientException catch (error) {
        lastError = error;
        if (attempt == delays.length) rethrow;
      }
      await Future<void>.delayed(Duration(milliseconds: delays[attempt]));
    }
    throw lastError ?? Exception('NIRAS AI request failed.');
  }

  dynamic parseAiJson(String raw) {
    final ticks = String.fromCharCodes([96, 96, 96]);
    final clean = raw.replaceAll(ticks + 'json', '').replaceAll(ticks, '').trim();
    final start = clean.indexOf(RegExp(r'[\[{]'));
    if (start < 0) throw const FormatException('The AI response did not contain JSON.');
    final end = clean.lastIndexOf(RegExp(r'[\]}]'));
    if (end < start) throw const FormatException('The AI response contained incomplete JSON.');
    return jsonDecode(clean.substring(start, end + 1));
  }

  Future<Map<String, dynamic>> smartFill(String title) async {
    final raw = await groqChat(
      'You are an academic exam metadata assistant. Given an exam title, infer the best metadata values. Respond ONLY with valid JSON, no explanation, no markdown.',
      'Exam title: "$title"\nReturn JSON: {"subject":"short subject name","level":"Beginner|Intermediate|Advanced|Mixed","topic":"specific topic","book_hint":"likely textbook series or empty string"}.');
    final value = parseAiJson(raw);
    if (value is! Map) throw const FormatException('Smart Fill returned invalid metadata.');
    return Map<String, dynamic>.from(value);
  }

  Future<List<Map<String, dynamic>>> generateQuestions({
    required String topic, required String questionType, required String difficulty, required int count,
  }) async {
    const typeInstructions = {
      'mcq': 'MCQ with 4 options (A-D). Mark correct_index (0-3).',
      'true_false': 'True/False. correct_answer must be true or false.',
      'short_answer': 'Short answer. Provide a model correct_answer.',
      'fill_blank': 'Fill in the blank. Use ___ in the stem. Provide correct_answer.',
      'matching': 'Matching. Provide pairs array of [item, match] arrays.',
      'ordering': 'Ordering. Provide items array of strings in correct order.',
      'multiple_select': 'Multiple Select. Provide 4 options and correct_indices array.',
      'mixed': 'Mix MCQ, true_false, short_answer and fill_blank. Each question must have a concrete qtype.',
    };
    final raw = await groqChat(
      'You are an expert ELT exam writer. Generate accurate exam questions in valid JSON only. No markdown or extra text.',
      'Topic/Passage: "$topic"\nType: $questionType — ${typeInstructions[questionType] ?? typeInstructions['mixed']}\nDifficulty: ${difficulty == 'mixed' ? 'Mix easy (40%), medium (40%) and hard (20%) questions.' : difficulty}\nCount: $count\nReturn a JSON array. Each object must include stem, qtype, difficulty, points:1 and explanation. MCQ: options(4), correct_index; True/False: correct_answer; short_answer/fill_blank: correct_answer; matching: pairs(min 3); ordering: items(3–6); multiple_select: options and correct_indices. Never return mixed as a qtype.',
      maxTokens: 2500);
    final parsed = parseAiJson(raw);
    if (parsed is! List || parsed.isEmpty) throw const FormatException('NIRAS did not generate questions.');
    final result = parsed.whereType<Map>().map((e) => _normaliseQuestion(Map<String, dynamic>.from(e))).toList();
    if (result.isEmpty) throw const FormatException('NIRAS returned no valid question objects.');
    return result;
  }

  Map<String, dynamic> _normaliseQuestion(Map<String, dynamic> q) {
    q['stem'] = (q['stem'] ?? q['question'] ?? '').toString().trim();
    q['qtype'] = NirasQuestionTypes.all.contains(q['qtype']) ? q['qtype'] : 'mcq';
    q['difficulty'] ??= 'medium';
    q['points'] ??= 1;
    q['explanation'] ??= '';
    if ((q['stem'] as String).isEmpty) throw const FormatException('A generated question has no question text.');
    if (['mcq', 'multiple_select'].contains(q['qtype']) &&
        (q['options'] is! List || (q['options'] as List).length < 2)) {
      throw const FormatException('A generated choice question is missing its options.');
    }
    if (q['qtype'] == 'mcq' && q['correct_index'] == null) {
      throw const FormatException('A generated multiple-choice question is missing its answer key.');
    }
    if (['true_false', 'short_answer', 'fill_blank'].contains(q['qtype']) &&
        (q['correct_answer'] ?? '').toString().trim().isEmpty) {
      throw const FormatException('A generated question is missing its answer key.');
    }
    if (q['qtype'] == 'matching' && q['pairs'] is! List) throw const FormatException('A matching question is missing its pairs.');
    if (q['qtype'] == 'ordering' && q['items'] is! List) throw const FormatException('An ordering question is missing its items.');
    return q;
  }

  Future<Map<String, dynamic>> generateSkillContent({
    required String skill, required String examType, required String level, required String topic,
    String customExamType = '', String passageLength = 'medium', int questionCount = 5, String questionType = 'mixed',
    String writingTaskType = 'task2', int wordLimit = 250, String speakingPart = 'part2', bool includeRubric = true,
  }) async {
    final resolvedExamType = examType == 'Custom' && customExamType.trim().isNotEmpty ? customExamType.trim() : examType;
    final system = 'You are an expert $resolvedExamType exam content creator. Generate professional, accurate exam content. Return ONLY valid JSON, no markdown, no explanation.';
    late String prompt;
    if (skill == 'reading') {
      final length = {'short': '150-200', 'medium': '280-320', 'long': '550-650'}[passageLength] ?? '280-320';
      prompt = 'Create an $resolvedExamType reading passage at $level level. Topic: ${topic.isEmpty ? 'choose a suitable academic topic' : topic}. Passage length: $length words. Question count: $questionCount. Question type: $questionType. Include matching pairs when matching is selected. Return JSON with title, passage, questions. Each question must have text, qtype, options if needed, correct_index or correct_answer.';
    } else if (skill == 'writing') {
      prompt = 'Create an $resolvedExamType $writingTaskType writing task at $level level on $topic. Word limit: $wordLimit. Return JSON with task_type, prompt, instructions and word_limit. ${includeRubric ? 'Include a suitable four-criterion scoring rubric.' : 'Do not include a scoring rubric.'}';
    } else {
      prompt = 'Create an $resolvedExamType speaking task for $speakingPart at $level level on $topic. Generate $questionCount main and follow-up questions. Return JSON with part, prompt, questions [{text,type}], timer and examiner_notes. ${includeRubric ? 'Include a suitable four-criterion speaking scoring rubric.' : 'Do not include a scoring rubric.'}';
    }
    final parsed = parseAiJson(await groqChat(system, prompt, maxTokens: 2500));
    if (parsed is! Map) throw const FormatException('Skill Generator returned an invalid result.');
    return Map<String, dynamic>.from(parsed);
  }

  Future<Map<String, dynamic>> analyzeDocument(String content) async {
    final sample = content.length <= 24000 ? content : _smartSample(content, 24000);
    final raw = await groqChat(
      'You are a precise academic content analyst for an ELT exam system. Read the provided text and return ONLY valid JSON.',
      'Analyze this educational text and return JSON with subject_area, content_type, difficulty, exam_style, key_facts [{fact,source}], key_terms, learning_objectives, suggested_question_types. Every source must be a verbatim phrase from the provided text. Do not invent facts.\n\nTEXT:\n$sample',
      maxTokens: 2500);
    final parsed = parseAiJson(raw);
    if (parsed is! Map) throw const FormatException('Document analysis returned invalid JSON.');
    return Map<String, dynamic>.from(parsed);
  }

  Future<List<Map<String, dynamic>>> generateFromDocument({
    required String content, required String questionType, required String difficulty, required int count,
    int pageCount = 1, String processingMode = 'auto', void Function(String message)? onProgress,
  }) async {
    if (content.trim().length < 80) throw Exception('The document contains too little readable text. Upload a clearer source or paste the text.');
    final automaticMode = content.length <= 8000 && pageCount <= 3 ? 'quick'
        : content.length <= 50000 && pageCount <= 20 ? 'standard' : 'deep';
    final mode = const ['quick', 'standard', 'deep'].contains(processingMode) ? processingMode : automaticMode;
    onProgress?.call('Analysing document and verifying key facts…');
    final analysis = await analyzeDocument(content);
    final started = DateTime.now();
    final all = <Map<String, dynamic>>[];
    if (mode == 'quick') {
      onProgress?.call('Quick mode · generating questions…');
      all.addAll(await _generateFromChunk(_smartSample(content, 12000), questionType, difficulty, count, analysis, 2500));
    } else {
      final chunks = _chunkText(content, mode == 'standard' ? 10000 : 8000, mode == 'standard' ? 500 : 800);
      final selected = mode == 'standard' ? chunks.take(5).toList() : chunks;
      final perChunk = mode == 'standard' ? (count / selected.length).ceil().clamp(2, 8) : 2;
      for (var i = 0; i < selected.length; i++) {
        onProgress?.call('${mode == 'standard' ? 'Standard' : 'Deep'} mode · analysing section ${i + 1} of ${selected.length}…');
        all.addAll(await _generateFromChunk(selected[i], questionType, difficulty, perChunk, analysis, mode == 'standard' ? 2500 : 1600));
        if (mode == 'standard' && i < selected.length - 1) await Future<void>.delayed(const Duration(milliseconds: 450));
      }
    }
    final deduped = _deduplicate(all, mode == 'deep' ? 0.60 : 0.70);
    final ranked = _rankByDiversity(deduped, count);
    onProgress?.call('Reviewing answer keys, evidence and question quality…');
    if (DateTime.now().difference(started) < const Duration(seconds: 48)) {
      return _validateQuestions(ranked, count, content, analysis);
    }
    return ranked.take(count).toList();
  }

  Future<List<Map<String, dynamic>>> _generateFromChunk(
    String content, String questionType, String difficulty, int count, Map<String, dynamic> analysis, int maxTokens,
  ) async {
    const types = {
      'mixed': 'Mix MCQ (50%), True/False (25%), Short Answer (25%).',
      'mcq': 'All MCQ, four options, mark correct_index 0-3.',
      'true_false': 'All True/False; correct_answer exactly true or false.',
      'short_answer': 'All Short Answer; answer must be supported by the source.',
      'fill_blank': 'All Fill in the Blank; use ___ and exact missing answer.',
      'matching': 'All Matching; at least three pairs from the source.',
      'ordering': 'All Ordering; items in correct source order.',
    };
    final raw = await groqChat(
      'You are an expert academic exam designer. Generate source-grounded ELT questions. Return only valid JSON.',
      'Create exactly $count questions from the source text below. Type: $questionType. ${types[questionType] ?? types['mixed']} Difficulty: ${difficulty == 'mixed' ? 'Mix easy (40%), medium (40%) and hard (20%) questions.' : difficulty}. Return JSON array of objects with stem, qtype, difficulty, points, explanation and appropriate answer key/options/pairs/items. Never invent facts or use outside knowledge. Every answer must be directly supported by the source. Analysis context: ${jsonEncode(analysis)}\n\nSOURCE TEXT:\n$content',
      maxTokens: maxTokens);
    final parsed = parseAiJson(raw);
    if (parsed is! List) throw const FormatException('Document question generation returned invalid JSON.');
    return parsed.whereType<Map>().map((e) => _normaliseQuestion(Map<String, dynamic>.from(e))).toList();
  }

  Future<List<Map<String, dynamic>>> _validateQuestions(
    List<Map<String, dynamic>> questions, int targetCount, String source, Map<String, dynamic> analysis,
  ) async {
    if (questions.isEmpty) return questions;
    final raw = await groqChat(
      'You are a strict ELT exam quality auditor. Keep only questions with clear wording, correct answer keys, plausible distractors and evidence in the supplied source. Return only JSON.',
      'Review these questions against the source. Return a JSON array containing only accepted original question objects, with ai_verified:true and evidence_note. Reject ambiguous questions, unsupported facts, invalid answer keys and duplicates. Do not rewrite answers to make them pass.\nSOURCE:\n${_smartSample(source, 16000)}\nANALYSIS:\n${jsonEncode(analysis)}\nQUESTIONS:\n${jsonEncode(questions)}',
      maxTokens: 3000);
    final parsed = parseAiJson(raw);
    if (parsed is! List) return questions.take(targetCount).toList();
    final accepted = parsed.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    return accepted.take(targetCount).toList();
  }

  List<String> _chunkText(String text, int size, int overlap) {
    final chunks = <String>[];
    var start = 0;
    while (start < text.length) {
      final end = (start + size).clamp(0, text.length);
      chunks.add(text.substring(start, end));
      if (end >= text.length) break;
      start = end - overlap;
    }
    return chunks;
  }

  String _smartSample(String text, int maxLength) {
    if (text.length <= maxLength) return text;
    final third = maxLength ~/ 3;
    final middle = text.length ~/ 2;
    return [text.substring(0, third), text.substring(middle - third ~/ 2, middle + third ~/ 2), text.substring(text.length - third)].join('\n\n[...]\n\n');
  }

  double _similarity(String a, String b) {
    final left = a.toLowerCase().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toSet();
    final right = b.toLowerCase().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toSet();
    if (left.isEmpty && right.isEmpty) return 1;
    return left.intersection(right).length / left.union(right).length;
  }

  List<Map<String, dynamic>> _deduplicate(List<Map<String, dynamic>> questions, double threshold) {
    final result = <Map<String, dynamic>>[];
    for (final question in questions) {
      final stem = (question['stem'] ?? '').toString();
      if (!result.any((item) => _similarity((item['stem'] ?? '').toString(), stem) > threshold)) result.add(question);
    }
    return result;
  }

  List<Map<String, dynamic>> _rankByDiversity(List<Map<String, dynamic>> questions, int count) {
    final groups = <String, List<Map<String, dynamic>>>{};
    for (final q in questions) {
      final type = (q['qtype'] ?? 'mcq').toString();
      (groups[type] ??= []).add(q);
    }
    const order = ['mcq', 'true_false', 'short_answer', 'fill_blank', 'matching', 'ordering', 'multiple_select'];
    final result = <Map<String, dynamic>>[];
    while (result.length < count) {
      var added = false;
      for (final type in order) {
        final group = groups[type];
        if (group != null && group.isNotEmpty && result.length < count) {
          result.add(group.removeAt(0));
          added = true;
        }
      }
      if (!added) break;
    }
    return result;
  }
}
