import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../lib/services/niron_api_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('analyze uses the existing NIRON /api/grok endpoint and mother language', () async {
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/grok');
      final payload = jsonDecode(request.body) as Map<String, dynamic>;
      expect(payload['topic'], 'Passive voice');
      expect(payload['cefr_level'], 'B2');
      expect(payload['ielts_band'], '7');
      expect(payload['type'], 'grammar');
      expect(payload['mother_language'], 'fa');
      return http.Response(
        jsonEncode({
          'status': 'ok',
          'output': {'core_content': {'definition': 'A grammatical voice.'}},
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final service = NironApiService(client: client);

    final result = await service.analyze(
      topic: 'Passive voice',
      cefrLevel: 'B2',
      ieltsBand: '7',
      type: 'grammar',
      motherLanguage: 'fa',
    );
    expect((result['output'] as Map)['core_content']['definition'], 'A grammatical voice.');
    service.dispose();
  });

  test('chat uses the existing Worker route and returns its reply', () async {
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/chat');
      final payload = jsonDecode(request.body) as Map<String, dynamic>;
      final messages = payload['messages'] as List;
      expect(messages, hasLength(2));
      expect(messages.first['role'], 'system');
      expect(messages.last['role'], 'user');
      return http.Response(
        jsonEncode({'reply': 'Use the present perfect here.'}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final service = NironApiService(client: client);

    expect(
      await service.chat(systemPrompt: 'Be a grammar tutor.', userPrompt: 'Explain this tense.'),
      'Use the present perfect here.',
    );
    service.dispose();
  });

  test('chat rejects an empty model reply', () async {
    final client = MockClient((_) async => http.Response(
      jsonEncode({'reply': '  '}),
      200,
      headers: {'content-type': 'application/json'},
    ));
    final service = NironApiService(client: client);

    await expectLater(
      service.chat(systemPrompt: 'System', userPrompt: 'Question'),
      throwsA(isA<NironApiException>()),
    );
    service.dispose();
  });
}
