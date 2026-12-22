import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../lib/data/models.dart';
import '../lib/services/ai_service.dart';
import '../lib/services/groq_ai_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sends mode-specific prompt and recent conversation to Worker', () async {
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.toString(), 'https://worker.example/api/chat');
      final payload = jsonDecode(request.body) as Map<String, dynamic>;
      final messages = payload['messages'] as List;
      expect(messages.first['role'], 'system');
      expect(messages.first['content'], contains('grammar and vocabulary intelligence tutor'));
      expect(messages.last['role'], 'user');
      expect(messages.last['content'], 'Explain the past perfect.');
      return http.Response(
        jsonEncode({'reply': 'The past perfect describes an earlier past action.'}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final service = GroqAiService(client: client, baseUrl: 'https://worker.example/');
    final reply = await service.send(AiRequest(
      modeId: 'niron',
      prompt: 'Explain the past perfect.',
      options: 'Level: B2',
      history: [
        Message(id: 'sample', kind: MsgKind.sample, text: 'Ignore this demo'),
        Message(id: 'user', kind: MsgKind.user, text: 'Explain the past perfect.'),
      ],
    ));

    expect(reply.text, contains('earlier past action'));
    expect(reply.prototype, isFalse);
  });


  test('routes NIR CEFR analysis to the dedicated NIR SIM API task', () async {
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.toString(), 'https://worker.example/api/nirsim');
      final payload = jsonDecode(request.body) as Map<String, dynamic>;
      expect(payload['task'], 'cefr_analysis');
      expect(payload['inputType'], 'Text');
      expect(payload['targetLevel'], 'C2');
      final messages = payload['messages'] as List;
      expect(messages, hasLength(1));
      expect(messages.single['role'], 'user');
      expect(messages.single['content'], 'My brother work in a hospital and he like his job.');
      return http.Response(
        jsonEncode({'reply': 'Estimated level: A2. Confidence: Moderate.'}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final service = GroqAiService(client: client, baseUrl: 'https://worker.example/');
    final reply = await service.send(AiRequest(
      modeId: 'cefr',
      prompt: 'My brother work in a hospital and he like his job.',
      options: 'Input: Text · Compare with: C2',
      history: [
        Message(id: 'current', kind: MsgKind.user, text: 'My brother work in a hospital and he like his job.'),
      ],
    ));

    expect(reply.text, contains('Estimated level: A2'));
    expect(reply.prototype, isFalse);
  });

  test('reports non-success Worker responses without exposing credentials', () async {
    final client = MockClient((_) async => http.Response(
      jsonEncode({'error': 'GROQ_API_KEY is not configured on the Worker.'}),
      503,
      headers: {'content-type': 'application/json'},
    ));
    final service = GroqAiService(client: client, baseUrl: 'https://worker.example');

    await expectLater(
      service.send(const AiRequest(
        modeId: 'general',
        prompt: 'Hello',
        options: '',
        history: [
          Message(id: 'user', kind: MsgKind.user, text: 'Hello'),
        ],
      )),
      throwsA(isA<AiServiceException>().having(
        (error) => error.message,
        'message',
        contains('not configured'),
      )),
    );
  });

  test('rejects an empty model reply', () async {
    final client = MockClient((_) async => http.Response(
      jsonEncode({'reply': '  '}),
      200,
      headers: {'content-type': 'application/json'},
    ));
    final service = GroqAiService(client: client, baseUrl: 'https://worker.example');

    await expectLater(
      service.send(const AiRequest(
        modeId: 'general',
        prompt: 'Hello',
        options: '',
        history: [],
      )),
      throwsA(isA<AiServiceException>()),
    );
  });
}
