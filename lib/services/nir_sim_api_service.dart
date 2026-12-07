import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class NirSimApiService {
  NirSimApiService({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl;

  static const String _configuredBaseUrl = String.fromEnvironment(
    'NIR_SIM_API_BASE_URL',
    defaultValue: 'https://nir-sim-api.reza-amrlife.workers.dev',
  );

  final http.Client _client;
  final String? _baseUrl;

  Future<String> send({
    required String prompt,
    required String cefrLevel,
    required String learnerProfile,
    List<Map<String, String>> history = const [],
  }) async {
    final cleanPrompt = prompt.trim();
    if (cleanPrompt.isEmpty) {
      throw const NirSimApiException('The simulation prompt is empty.');
    }
    if (!const {'A1', 'A2', 'B1', 'B2', 'C1'}.contains(cefrLevel)) {
      throw const NirSimApiException('Choose a valid CEFR level from A1 to C1.');
    }
    if (learnerProfile.trim().isEmpty || learnerProfile.length > 120) {
      throw const NirSimApiException('The learner profile is invalid.');
    }

    final messages = <Map<String, String>>[];
    for (final turn in history.reversed.take(13).toList().reversed) {
      final content = (turn['text'] ?? '').trim();
      if (content.isEmpty) continue;
      final role = switch (turn['role']) {
        'teacher' => 'user',
        'student' => 'assistant',
        _ => null,
      };
      if (role == null) continue;
      messages.add({'role': role, 'content': content});
    }
    messages.add({'role': 'user', 'content': cleanPrompt});

    final baseUrl = (_baseUrl ?? _configuredBaseUrl).trim();
    if (baseUrl.isEmpty) {
      throw const NirSimApiException('The NIR SIM API endpoint is not configured.');
    }
    final uri = Uri.parse(baseUrl.replaceFirst(RegExp(r'/+$'), '') + '/api/nirsim');

    final payload = <String, dynamic>{
      'level': cefrLevel,
      'profile': learnerProfile.trim(),
      'messages': messages,
    };
    while (utf8.encode(jsonEncode(payload)).length > 24 * 1024 && messages.length > 1) {
      messages.removeAt(0);
    }
    final body = jsonEncode(payload);
    if (utf8.encode(body).length > 24 * 1024) {
      throw const NirSimApiException('This simulation message is too long. Shorten it and try again.');
    }

    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (!kIsWeb) {
      headers['Origin'] = 'https://nir-elt-intelligence.vercel.app';
    }

    http.Response response;
    try {
      response = await _client
          .post(uri, headers: headers, body: body)
          .timeout(const Duration(seconds: 60));
    } on Exception {
      throw const NirSimApiException(
        'Could not connect to the NIR SIM service. Check your connection and try again.',
      );
    }

    Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) throw const FormatException();
      data = Map<String, dynamic>.from(decoded);
    } on FormatException {
      throw NirSimApiException(
        'The NIR SIM server returned an unreadable response (HTTP ' + response.statusCode.toString() + ').',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NirSimApiException(
        data['error']?.toString() ?? 'NIR SIM request failed (HTTP ' + response.statusCode.toString() + ').',
      );
    }

    final reply = data['reply']?.toString().trim() ?? '';
    if (reply.isEmpty) {
      throw const NirSimApiException('The NIR SIM engine returned an empty response.');
    }
    return reply;
  }



  /// Sends General AI conversations through the dedicated NIR SIM Worker.
  /// The Worker owns the system prompt, provider model and rate limit.
  Future<String> generalChat({
    required List<Map<String, String>> messages,
    String role = 'general',
    String depth = 'balanced',
    String language = 'auto',
  }) async {
    if (messages.isEmpty || messages.length > 14) {
      throw const NirSimApiException('The General AI conversation is invalid.');
    }
    var chars = 0;
    for (final message in messages) {
      if (!const {'user', 'assistant'}.contains(message['role']) ||
          (message['content'] ?? '').trim().isEmpty) {
        throw const NirSimApiException('The General AI message format is invalid.');
      }
      chars += message['content']!.length;
    }
    if (chars > 20000) {
      throw const NirSimApiException('The General AI conversation is too long.');
    }
    final baseUrl = (_baseUrl ?? _configuredBaseUrl).trim();
    if (baseUrl.isEmpty) {
      throw const NirSimApiException('The NIR SIM API endpoint is not configured.');
    }
    final uri = Uri.parse(baseUrl.replaceFirst(RegExp(r'/+
  /// This task is separately routed server-side; the NIR SIM classroom flow is unchanged.
  Future<String> analyzeCefr({
    required String text,
    required String inputType,
    String? targetLevel,
    List<Map<String, String>> history = const [],
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) {
      throw const NirSimApiException('Paste English text or a vocabulary list to analyse.');
    }
    if (cleanText.length > 16000) {
      throw const NirSimApiException('This CEFR sample is too long. Shorten it and try again.');
    }
    if (!const {'Text', 'Vocabulary list'}.contains(inputType)) {
      throw const NirSimApiException('Choose Text or Vocabulary list as the input type.');
    }
    if (targetLevel != null &&
        !const {'A1', 'A2', 'B1', 'B2', 'C1', 'C2'}.contains(targetLevel)) {
      throw const NirSimApiException('Choose a valid CEFR comparison level from A1 to C2.');
    }

    final messages = <Map<String, String>>[];
    for (final turn in history.reversed.take(12).toList().reversed) {
      final content = (turn['text'] ?? '').trim();
      if (content.isEmpty) continue;
      final role = switch (turn['role']) {
        'user' => 'user',
        'assistant' => 'assistant',
        _ => null,
      };
      if (role == null) continue;
      messages.add({'role': role, 'content': content});
    }
    messages.add({'role': 'user', 'content': cleanText});

    var totalChars = messages.fold<int>(
      0,
      (total, message) => total + message['content']!.length,
    );
    while (totalChars > 20000 && messages.length > 1) {
      totalChars -= messages.removeAt(0)['content']!.length;
    }
    if (totalChars > 20000) {
      throw const NirSimApiException('This CEFR conversation is too long. Shorten the sample and try again.');
    }

    final payload = <String, dynamic>{
      'task': 'cefr_analysis',
      'inputType': inputType,
      if (targetLevel != null) 'targetLevel': targetLevel,
      'messages': messages,
    };
    while (utf8.encode(jsonEncode(payload)).length > 24 * 1024 && messages.length > 1) {
      messages.removeAt(0);
    }
    final body = jsonEncode(payload);
    if (utf8.encode(body).length > 24 * 1024) {
      throw const NirSimApiException('This CEFR sample is too large to analyse. Shorten it and try again.');
    }

    final baseUrl = (_baseUrl ?? _configuredBaseUrl).trim();
    if (baseUrl.isEmpty) {
      throw const NirSimApiException('The NIR SIM API endpoint is not configured.');
    }
    final uri = Uri.parse(baseUrl.replaceFirst(RegExp(r'/+$'), '') + '/api/nirsim');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (!kIsWeb) {
      headers['Origin'] = 'https://nir-elt-intelligence.vercel.app';
    }

    http.Response response;
    try {
      response = await _client
          .post(uri, headers: headers, body: body)
          .timeout(const Duration(seconds: 60));
    } on Exception {
      throw const NirSimApiException(
        'Could not connect to the NIR CEFR service. Check your connection and try again.',
      );
    }

    Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) throw const FormatException();
      data = Map<String, dynamic>.from(decoded);
    } on FormatException {
      throw NirSimApiException(
        'The NIR CEFR server returned an unreadable response (HTTP ${response.statusCode}).',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NirSimApiException(
        data['error']?.toString() ?? 'NIR CEFR request failed (HTTP ${response.statusCode}).',
      );
    }

    final reply = data['reply']?.toString().trim() ?? '';
    if (reply.isEmpty) {
      throw const NirSimApiException('The NIR CEFR engine returned an empty response.');
    }
    return reply;
  }

  void dispose() => _client.close();
}

class NirSimApiException implements Exception {
  const NirSimApiException(this.message);

  final String message;

  @override
  String toString() => message;
}
), '') + '/api/nirsim');
    final body = jsonEncode({
      'task': 'general_chat',
      'role': role,
      'depth': depth,
      'language': language,
      'messages': messages,
    });
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (!kIsWeb) headers['Origin'] = 'https://nir-elt-intelligence.vercel.app';
    http.Response response;
    try {
      response = await _client.post(uri, headers: headers, body: body)
          .timeout(const Duration(seconds: 75));
    } on Exception {
      throw const NirSimApiException(
        'Could not connect to General AI. Check your connection and try again.',
      );
    }
    Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) throw const FormatException();
      data = Map<String, dynamic>.from(decoded);
    } on FormatException {
      throw NirSimApiException(
        'General AI returned an unreadable response (HTTP ${response.statusCode}).',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NirSimApiException(
        data['error']?.toString() ??
            'General AI request failed (HTTP ${response.statusCode}).',
      );
    }
    final reply = data['reply']?.toString().trim() ?? '';
    if (reply.isEmpty) {
      throw const NirSimApiException('General AI returned an empty response.');
    }
    return reply;
  }

  /// Runs NIR CEFR text/vocabulary analysis through the dedicated NIR SIM Worker.
  /// This task is separately routed server-side; the NIR SIM classroom flow is unchanged.
  Future<String> analyzeCefr({
    required String text,
    required String inputType,
    String? targetLevel,
    List<Map<String, String>> history = const [],
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) {
      throw const NirSimApiException('Paste English text or a vocabulary list to analyse.');
    }
    if (cleanText.length > 16000) {
      throw const NirSimApiException('This CEFR sample is too long. Shorten it and try again.');
    }
    if (!const {'Text', 'Vocabulary list'}.contains(inputType)) {
      throw const NirSimApiException('Choose Text or Vocabulary list as the input type.');
    }
    if (targetLevel != null &&
        !const {'A1', 'A2', 'B1', 'B2', 'C1', 'C2'}.contains(targetLevel)) {
      throw const NirSimApiException('Choose a valid CEFR comparison level from A1 to C2.');
    }

    final messages = <Map<String, String>>[];
    for (final turn in history.reversed.take(12).toList().reversed) {
      final content = (turn['text'] ?? '').trim();
      if (content.isEmpty) continue;
      final role = switch (turn['role']) {
        'user' => 'user',
        'assistant' => 'assistant',
        _ => null,
      };
      if (role == null) continue;
      messages.add({'role': role, 'content': content});
    }
    messages.add({'role': 'user', 'content': cleanText});

    var totalChars = messages.fold<int>(
      0,
      (total, message) => total + message['content']!.length,
    );
    while (totalChars > 20000 && messages.length > 1) {
      totalChars -= messages.removeAt(0)['content']!.length;
    }
    if (totalChars > 20000) {
      throw const NirSimApiException('This CEFR conversation is too long. Shorten the sample and try again.');
    }

    final payload = <String, dynamic>{
      'task': 'cefr_analysis',
      'inputType': inputType,
      if (targetLevel != null) 'targetLevel': targetLevel,
      'messages': messages,
    };
    while (utf8.encode(jsonEncode(payload)).length > 24 * 1024 && messages.length > 1) {
      messages.removeAt(0);
    }
    final body = jsonEncode(payload);
    if (utf8.encode(body).length > 24 * 1024) {
      throw const NirSimApiException('This CEFR sample is too large to analyse. Shorten it and try again.');
    }

    final baseUrl = (_baseUrl ?? _configuredBaseUrl).trim();
    if (baseUrl.isEmpty) {
      throw const NirSimApiException('The NIR SIM API endpoint is not configured.');
    }
    final uri = Uri.parse(baseUrl.replaceFirst(RegExp(r'/+$'), '') + '/api/nirsim');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (!kIsWeb) {
      headers['Origin'] = 'https://nir-elt-intelligence.vercel.app';
    }

    http.Response response;
    try {
      response = await _client
          .post(uri, headers: headers, body: body)
          .timeout(const Duration(seconds: 60));
    } on Exception {
      throw const NirSimApiException(
        'Could not connect to the NIR CEFR service. Check your connection and try again.',
      );
    }

    Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) throw const FormatException();
      data = Map<String, dynamic>.from(decoded);
    } on FormatException {
      throw NirSimApiException(
        'The NIR CEFR server returned an unreadable response (HTTP ${response.statusCode}).',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NirSimApiException(
        data['error']?.toString() ?? 'NIR CEFR request failed (HTTP ${response.statusCode}).',
      );
    }

    final reply = data['reply']?.toString().trim() ?? '';
    if (reply.isEmpty) {
      throw const NirSimApiException('The NIR CEFR engine returned an empty response.');
    }
    return reply;
  }

  void dispose() => _client.close();
}

class NirSimApiException implements Exception {
  const NirSimApiException(this.message);

  final String message;

  @override
  String toString() => message;
}
