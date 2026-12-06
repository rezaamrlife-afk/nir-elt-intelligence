import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../lib/services/nir_sim_api_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('uses the dedicated NIR SIM endpoint and preserves teacher/student roles', () async {
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.toString(), 'https://worker.example/api/nirsim');
      final payload = jsonDecode(request.body) as Map<String, dynamic>;
      expect(payload['level'], 'B1');
      expect(payload['profile'], 'Curious Adult');
      final messages = payload['messages'] as List;
      expect(messages[0]['role'], 'assistant');
      expect(messages[0]['content'], 'I do not understand.');
      expect(messages[1]['role'], 'user');
      expect(messages[1]['content'], 'Can you give an example?');
      return http.Response(
        jsonEncode({'reply': 'Could you show me one more example?'}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    final service = NirSimApiService(client: client, baseUrl: 'https://worker.example/');
    final reply = await service.send(
      prompt: 'Can you give an example?',
      cefrLevel: 'B1',
      learnerProfile: 'Curious Adult',
      history: const [
        {'role': 'student', 'text': 'I do not understand.'},
      ],
    );

    expect(reply, 'Could you show me one more example?');
    service.dispose();
  });

  test('defaults to the independent NIR SIM Worker, never the NIRON Worker', () async {
    final client = MockClient((request) async {
      expect(request.url.host, 'nir-sim-api.reza-amrlife.workers.dev');
      expect(request.url.path, '/api/nirsim');
      return http.Response(
        jsonEncode({'reply': 'Ready.'}),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    final service = NirSimApiService(client: client);
    expect(
      await service.send(
        prompt: 'Begin.',
        cefrLevel: 'A1',
        learnerProfile: 'Shy Teen',
      ),
      'Ready.',
    );
    service.dispose();
  });

  test('surfaces dedicated API errors', () async {
    final client = MockClient((_) async => http.Response(
      jsonEncode({'error': 'NIR_SIM_GROQ_MODEL is unavailable.'}),
      503,
      headers: {'content-type': 'application/json'},
    ));
    final service = NirSimApiService(client: client, baseUrl: 'https://worker.example');

    await expectLater(
      service.send(
        prompt: 'Start the simulation.',
        cefrLevel: 'A2',
        learnerProfile: 'Shy Teen',
      ),
      throwsA(isA<NirSimApiException>().having(
        (error) => error.message,
        'message',
        contains('NIR_SIM_GROQ_MODEL'),
      )),
    );
    service.dispose();
  });

  test('rejects invalid CEFR levels before making a request', () async {
    final service = NirSimApiService(
      client: MockClient((_) async => throw StateError('request should not run')),
      baseUrl: 'https://worker.example',
    );

    await expectLater(
      service.send(
        prompt: 'Start the simulation.',
        cefrLevel: 'C2',
        learnerProfile: 'Curious Adult',
      ),
      throwsA(isA<NirSimApiException>()),
    );
    service.dispose();
  });
}
