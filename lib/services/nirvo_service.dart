import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// NIRVO-only client. Calls a same-origin bridge which forwards to the original
/// NIRVO Groq/Gemini backend; it never uses the NIRON API service.
class NirvoService {
  NirvoService({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl;

  final http.Client _client;
  final String? _baseUrl;
  static const String _configuredBaseUrl = String.fromEnvironment('NIRVO_API_BASE_URL');

  String get baseUrl {
    final configured = (_baseUrl ?? _configuredBaseUrl).trim();
    if (configured.isNotEmpty) return configured.replaceFirst(RegExp(r'/+$'), '');
    return kIsWeb ? Uri.base.origin : 'https://nir-elt-intelligence.vercel.app';
  }

  Uri _uri(String path) => Uri.parse('${baseUrl}$path');

  Future<String> respond({
    required String learnerText,
    required List<Map<String, String>> history,
    required String level,
    required String mode,
    required String topic,
    required String feedbackPreference,
    required String outputLanguage,
    Map<String, dynamic> memory = const {},
  }) async {
    final recent = history.where((m) =>
      (m['role'] == 'user' || m['role'] == 'assistant') &&
      (m['content'] ?? '').trim().isNotEmpty
    ).toList();
    final messages = <Map<String, String>>[
      {'role': 'system', 'content': _systemPrompt(
        level: level, mode: mode, topic: topic,
        feedbackPreference: feedbackPreference,
        outputLanguage: outputLanguage, memory: memory,
      )},
      ...recent.skip(recent.length > 12 ? recent.length - 12 : 0),
    ];
    if (messages.length == 1) {
      messages.add({'role': 'user', 'content': learnerText.trim()});
    }
    final result = await _postJson('/api/nirvo/groq', {
      'model': 'openai/gpt-oss-120b',
      'messages': messages,
      'max_tokens': 1100,
      'temperature': 0.7,
    });
    final choices = result['choices'];
    final reply = choices is List && choices.isNotEmpty && choices.first is Map
        ? ((choices.first as Map)['message'] is Map
            ? ((choices.first as Map)['message'] as Map)['content']?.toString().trim() ?? ''
            : '')
        : '';
    if (reply.isEmpty) {
      throw const NirvoApiException('NIRVO returned an empty AI response.');
    }
    return reply;
  }

  String _systemPrompt({
    required String level,
    required String mode,
    required String topic,
    required String feedbackPreference,
    required String outputLanguage,
    required Map<String, dynamic> memory,
  }) {
    final bilingual = outputLanguage == 'fa'
        ? 'Reply in exactly two parts: first a natural English response, then a concise Persian explanation. Keep the English part suitable for spoken conversation. Voice playback must use only the English part.'
        : outputLanguage == 'tr'
          ? 'Reply in exactly two parts: first a natural English response, then a concise Turkish explanation. Keep the English part suitable for spoken conversation. Voice playback must use only the English part.'
          : 'Respond in natural English. Use Persian or Turkish only when explicitly requested.';
    final modeGuidance = switch (mode) {
      'Free Conversation' => 'Have a natural, relaxed conversation. Do not interrupt with unsolicited tips or corrections. Ask one relevant follow-up question.',
      'Roleplay' => 'Stay in the selected real-life scenario and character. Let the learner lead; do not break character unless feedback is requested.',
      'Vocabulary Focus' => 'Naturally introduce useful topic vocabulary, explain meaning briefly in context, and invite the learner to use it.',
      'Weakness Focus' => 'Prioritise the learner\'s recurring weak areas from memory. Give one manageable correction at a time.',
      _ => 'Act as a supportive speaking coach. Encourage extended spoken production and give concise, selective corrections.',
    };
    return '''You are NIRVO, the English Speaking Intelligence module of NIR Academy.
Learner CEFR level: $level. Mode: $mode. Topic/scenario: $topic.
$modeGuidance
$bilingual
Feedback preference: $feedbackPreference.
Learning memory: ${jsonEncode(memory)}. Use it discreetly; never expose it as a data dump.
Be pedagogically supportive, accurate and concise. Never claim to hear pronunciation from text.
When feedback is requested, separate strengths, corrections with reasons, natural phrasing,
useful vocabulary and one practical next step. Do not add unsolicited tips in Free Conversation.''';
  }

  Future<Map<String, dynamic>> evaluatePractice({
    required String transcript,
    required String level,
    required String focus,
  }) async {
    final result = await _postJson('/api/nirvo/groq', {
      'model': 'openai/gpt-oss-120b',
      'max_tokens': 1800,
      'temperature': 0.3,
      'messages': [
        {'role': 'system', 'content': '''You are NIRVO's evidence-based English speaking practice assessor.
Assess only what can be judged from the supplied transcript. Do not invent acoustic pronunciation
or spoken-fluency evidence. Return ONLY valid JSON with this structure:
{
  "grammar_score": 0-100 or null,
  "grammar_cefr": "A1|A2|B1|B2|C1|C2" or null,
  "vocabulary_score": 0-100 or null,
  "vocabulary_cefr": "A1|A2|B1|B2|C1|C2" or null,
  "feedback": [{"type":"strength|improve","title":"...","detail":"..."}],
  "encouragement": "one motivating sentence",
  "pron_watch": [{"word":"exact word from transcript","tip":"spelling-based practice tip, max 15 words"}],
  "memory": {
    "mistakes": [{"category":"tense|agreement|articles|prepositions|word order|word choice|other","quote":"exact words from transcript","fix":"corrected words"}],
    "new_words": ["up to five useful words or collocations"]
  }
}
Use null for grammar under 10 words and vocabulary under 25 words. Give 3-4 useful feedback items.
Do not state that the learner mispronounced anything. Pronunciation notes must be spelling-based only.'''},
        {'role': 'user', 'content': 'Learner level: $level\nFocus: $focus\nTranscript:\n$transcript'},
      ],
    });
    final raw = _content(result);
    final match = RegExp(r'\{[\s\S]*\}').firstMatch(raw);
    if (match == null) throw const NirvoApiException('NIRVO practice feedback was not valid JSON.');
    final decoded = jsonDecode(match.group(0)!);
    if (decoded is! Map) throw const NirvoApiException('NIRVO practice feedback was not a JSON object.');
    final data = Map<String, dynamic>.from(decoded);
    int? cleanScore(dynamic value) {
      if (value is! num || !value.isFinite) return null;
      final rounded = value.round();
      if (rounded < 0) return 0;
      if (rounded > 100) return 100;
      return rounded;
    }
    String? cleanLevel(dynamic value) {
      final text = value?.toString().toUpperCase().trim();
      return const ['A1','A2','B1','B2','C1','C2'].contains(text) ? text : null;
    }
    final words = transcript.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).length;
    final grammar = words >= 10 ? cleanScore(data['grammar_score']) : null;
    final vocabulary = words >= 25 ? cleanScore(data['vocabulary_score']) : null;
    final components = [grammar, vocabulary].whereType<int>().toList();
    final overall = components.length >= 2
        ? ((grammar! * 0.6 + vocabulary! * 0.4).round()) : null;
    return {
      'grammar_score': grammar,
      'grammar_cefr': grammar == null ? null : cleanLevel(data['grammar_cefr']),
      'vocabulary_score': vocabulary,
      'vocabulary_cefr': vocabulary == null ? null : cleanLevel(data['vocabulary_cefr']),
      'fluency_score': null,
      'pronunciation_score': null,
      'overall_score': overall,
      'feedback': data['feedback'] is List ? data['feedback'] : const [],
      'encouragement': data['encouragement']?.toString() ?? 'Keep practicing consistently.',
      'pron_watch': data['pron_watch'] is List ? data['pron_watch'] : const [],
      'memory': data['memory'] is Map ? Map<String, dynamic>.from(data['memory']) : <String, dynamic>{},
    };
  }


  Future<String> evaluateIelts({
    required int part,
    required String question,
    required String answer,
  }) async {
    final result = await _postJson('/api/nirvo/groq', {
      'model': 'openai/gpt-oss-120b',
      'max_tokens': 1600,
      'temperature': 0.3,
      'messages': [
        {'role': 'system', 'content': 'Act as a careful IELTS Speaking mock examiner. Evaluate Fluency & Coherence, Lexical Resource, Grammatical Range & Accuracy, and Pronunciation. The input is text only: do not score actual pronunciation; state that limitation. Give an indicative unofficial band estimate with evidence, specific corrections and improvements. Never imply this is an official IELTS result.'},
        {'role': 'user', 'content': 'IELTS Speaking Part $part\nQuestion: $question\nCandidate response: $answer'},
      ],
    });
    return _content(result);
  }

  Future<Uint8List> synthesizeSpeech(
    String text, {String accent = 'American'}
  ) async {
    final response = await _client.post(
      _uri('/api/nirvo/tts'),
      headers: const {'Content-Type': 'application/json', 'Accept': 'audio/wav'},
      body: jsonEncode({'text': text.trim(), 'accent': accent, 'lang': 'en'}),
    ).timeout(const Duration(seconds: 60));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw NirvoApiException('NIRVO voice generation failed (HTTP ${response.statusCode}).');
    }
    if (response.bodyBytes.length < 44) {
      throw const NirvoApiException('NIRVO returned an invalid audio file.');
    }
    return response.bodyBytes;
  }

  Future<Map<String, dynamic>> _postJson(String path, Map<String, dynamic> body) async {
    final response = await _client.post(
      _uri(path),
      headers: const {'Content-Type': 'application/json', 'Accept': 'application/json'},
      body: jsonEncode(body),
    ).timeout(const Duration(seconds: 60));
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) throw const FormatException();
      final data = Map<String, dynamic>.from(decoded);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw NirvoApiException(data['error']?.toString() ??
          'NIRVO request failed (HTTP ${response.statusCode}).');
      }
      return data;
    } on FormatException {
      throw NirvoApiException('NIRVO returned an unreadable response (HTTP ${response.statusCode}).');
    }
  }

  String _content(Map<String, dynamic> result) {
    final choices = result['choices'];
    final text = choices is List && choices.isNotEmpty && choices.first is Map &&
        (choices.first as Map)['message'] is Map
      ? ((choices.first as Map)['message'] as Map)['content']?.toString().trim() ?? ''
      : '';
    if (text.isEmpty) throw const NirvoApiException('NIRVO returned an empty assessment.');
    return text;
  }

  void dispose() => _client.close();
}

class NirvoApiException implements Exception {
  const NirvoApiException(this.message);
  final String message;
  @override
  String toString() => message;
}
