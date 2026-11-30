import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Native Flutter client for the existing NIRON server-side API.
/// No provider key is stored in this app; Groq credentials remain on Vercel.
class NironApiService {
  NironApiService({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  static const String _configuredBaseUrl = String.fromEnvironment('NIRON_API_BASE_URL');
  static String get baseUrl => _configuredBaseUrl.isNotEmpty
      ? _configuredBaseUrl
      : (kIsWeb ? '' : 'https://niron-nir-academy-ai.vercel.app');

  Future<Map<String, dynamic>> analyze({
    required String topic,
    required String cefrLevel,
    required String ieltsBand,
    required String type,
    String? motherLanguage,
  }) {
    return _post('/api/grok', {
      'topic': topic.trim(),
      'cefr_level': cefrLevel,
      'ielts_band': ieltsBand,
      'type': type,
      'mother_language': motherLanguage,
    });
  }

  Future<List<Map<String, dynamic>>> generateVocabulary({
    required String sourceType,
    required String value,
    required String cefrLevel,
    required int count,
    String? ieltsTarget,
    String? motherLanguage,
  }) async {
    final result = await _post('/api/vocab', {
      'source_type': sourceType,
      'value': value.trim(),
      'cefr_level': cefrLevel,
      'ielts_target': ieltsTarget,
      'count': count,
      'mother_language': motherLanguage,
    });
    final words = result['words'];
    if (result['status'] != 'ok' || words is! List) {
      throw NironApiException('The Vocabulary Hub returned an unexpected response.');
    }
    return words
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<Map<String, dynamic>> dictionary({
    required String word,
    required String cefrLevel,
    String? motherLanguage,
    bool validated = false,
  }) {
    return _post('/api/dictionary', {
      'word': word.trim(),
      'cefr_level': cefrLevel,
      'mother_language': motherLanguage,
      if (validated) 'validated': true,
    });
  }

  /// Uses the existing Worker-side Groq route for focused learning feedback.
  /// No API key is exposed in the Flutter client and no new provider is added.
  Future<String> chat({
    required String systemPrompt,
    required String userPrompt,
  }) async {
    final result = await _post('/api/chat', {
      'messages': [
        {'role': 'system', 'content': systemPrompt},
        {'role': 'user', 'content': userPrompt},
      ],
    });
    final reply = result['reply']?.toString().trim() ?? '';
    if (reply.isEmpty) {
      throw const NironApiException('The AI model returned an empty response.');
    }
    return reply;
  }

  Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) async {
    if (baseUrl.isEmpty) {
      throw const NironApiException(
        'NIRON Web connection is not configured yet. Deploy the Cloudflare Worker and set NIRON_API_BASE_URL in GitHub Actions Variables.',
      );
    }
    final uri = Uri.parse('${baseUrl.replaceFirst(RegExp(r'/+$'), '')}$path');
    http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: const {'Content-Type': 'application/json', 'Accept': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(const Duration(seconds: 45));
    } on Exception catch (error) {
      throw NironApiException('Could not connect to NIRON. Check your connection and try again.', cause: error);
    }

    Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) throw const FormatException('Expected a JSON object.');
      data = Map<String, dynamic>.from(decoded);
    } on FormatException {
      throw NironApiException('NIRON returned an unreadable response (HTTP ${response.statusCode}).');
    }

    if (response.statusCode < 200 || response.statusCode >= 300 || data['status'] == 'error') {
      final message = data['error']?.toString();
      throw NironApiException(
        message == null || message.isEmpty
            ? 'NIRON request failed (HTTP ${response.statusCode}).'
            : message,
        statusCode: response.statusCode,
      );
    }
    return data;
  }

  void dispose() => _client.close();
}

class NironApiException implements Exception {
  const NironApiException(this.message, {this.statusCode, this.cause});

  final String message;
  final int? statusCode;
  final Object? cause;

  @override
  String toString() => message;
}
