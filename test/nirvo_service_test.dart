import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nir_academy_ai/services/nirvo_service.dart';

void main() {
  test('NIRVO conversation uses its own Groq bridge and returns the assistant reply', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/nirvo/groq');
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['model'], 'openai/gpt-oss-120b');
      expect(body['messages'], isA<List>());
      return http.Response(jsonEncode({
        'choices': [{'message': {'content': 'That sounds interesting!'}}],
      }), 200);
    });
    final service = NirvoService(client: client, baseUrl: 'https://nirvo.test');
    final reply = await service.respond(
      learnerText: 'I enjoy reading.',
      history: const [{'role': 'user', 'content': 'I enjoy reading.'}],
      level: 'B1',
      mode: 'Speaking Coach',
      topic: 'Daily Life',
      feedbackPreference: 'Concise corrections',
      outputLanguage: 'en',
    );
    expect(reply, 'That sounds interesting!');
    service.dispose();
  });

  test('NIRVO practice parses structured scores and withholds acoustic scores', () async {
    final client = MockClient((request) async {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      expect(body['model'], 'openai/gpt-oss-120b');
      final content = jsonEncode({
        'grammar_score': 80,
        'grammar_cefr': 'B2',
        'vocabulary_score': 90,
        'vocabulary_cefr': 'C1',
        'feedback': [{'type': 'strength', 'title': 'Good range', 'detail': 'You used varied expressions.'}],
        'encouragement': 'Keep going.',
        'pron_watch': [],
        'memory': {'mistakes': [], 'new_words': ['versatile']},
      });
      return http.Response(jsonEncode({
        'choices': [{'message': {'content': content}}],
      }), 200);
    });
    final service = NirvoService(client: client, baseUrl: 'https://nirvo.test');
    final result = await service.evaluatePractice(
      transcript: 'I believe that learning languages is very useful because it helps people communicate with different cultures and understand new perspectives in everyday life and build stronger international relationships.',
      level: 'B2',
      focus: 'Vocabulary',
    );
    expect(result['grammar_score'], 80);
    expect(result['vocabulary_score'], 90);
    expect(result['overall_score'], 84);
    expect(result['fluency_score'], isNull);
    expect(result['pronunciation_score'], isNull);
    expect(result['memory'], isA<Map>());
    service.dispose();
  });

  test('NIRVO reports backend errors without exposing any credentials', () async {
    final client = MockClient((request) async =>
      http.Response(jsonEncode({'error': 'Too many requests'}), 429));
    final service = NirvoService(client: client, baseUrl: 'https://nirvo.test');
    await expectLater(
      service.respond(
        learnerText: 'Hello',
        history: const [{'role': 'user', 'content': 'Hello'}],
        level: 'A2',
        mode: 'Free Conversation',
        topic: 'Daily Life',
        feedbackPreference: 'Fluency first',
        outputLanguage: 'en',
      ),
      throwsA(isA<NirvoApiException>()),
    );
    service.dispose();
  });
}
