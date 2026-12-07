import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/models.dart';
import 'ai_service.dart';
import 'niron_api_service.dart';
import 'nir_sim_api_service.dart';

/// Calls the NIR Intelligence chat route on the Cloudflare Worker.
/// Provider credentials remain server-side in the Worker secret.
class GroqAiService implements AiService {
  GroqAiService({http.Client? client, String? baseUrl})
      : _client = client ?? http.Client(),
        _baseUrl = baseUrl;

  final http.Client _client;
  final String? _baseUrl;

  @override
  bool get isLive => true;

  @override
  Future<AiReply> send(AiRequest request) async {
    if (request.modeId == 'cefr') return _sendCefr(request);\n    if (request.modeId == 'general') return _sendGeneral(request);

    final baseUrl = _baseUrl ?? NironApiService.baseUrl;
    if (baseUrl.isEmpty) {
      throw const AiServiceException(
        'The AI endpoint is not configured. Set NIRON_API_BASE_URL at build time.',
      );
    }

    final messages = <Map<String, String>>[
      {'role': 'system', 'content': _systemPrompt(request)},
    ];

    final recent = request.history
        .where((m) => m.kind == MsgKind.user || m.kind == MsgKind.assistant)
        .toList()
        .reversed
        .take(14)
        .toList()
        .reversed;

    var totalChars = 0;
    for (final message in recent) {
      final content = message.text.trim();
      if (content.isEmpty) continue;
      if (totalChars + content.length > 20000) break;
      messages.add({
        'role': message.kind == MsgKind.user ? 'user' : 'assistant',
        'content': content,
      });
      totalChars += content.length;
    }

    final uri = Uri.parse('${baseUrl.replaceFirst(RegExp(r'/+$'), '')}/api/chat');
    http.Response response;
    try {
      response = await _client
          .post(
            uri,
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({'messages': messages}),
          )
          .timeout(const Duration(seconds: 60));
    } on Exception {
      throw AiServiceException(
        'Could not connect to the AI service. Check your connection and try again.',
      );
    }

    Map<String, dynamic> data;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) throw const FormatException();
      data = Map<String, dynamic>.from(decoded);
    } on FormatException {
      throw AiServiceException(
        'The AI server returned an unreadable response (HTTP ${response.statusCode}).',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AiServiceException(
        data['error']?.toString() ?? 'AI request failed (HTTP ${response.statusCode}).',
      );
    }

    final answer = data['reply']?.toString().trim() ?? '';
    if (answer.isEmpty) {
      throw const AiServiceException('The AI model returned an empty response.');
    }
    return AiReply(text: answer, prototype: false);
  }



  Future<AiReply> _sendGeneral(AiRequest request) async {
    final recent = request.history
        .where((m) => m.kind == MsgKind.user || m.kind == MsgKind.assistant)
        .toList()
        .reversed
        .take(14)
        .toList()
        .reversed;
    final messages = <Map<String, String>>[];
    var totalChars = 0;
    for (final message in recent) {
      final content = message.text.trim();
      if (content.isEmpty) continue;
      if (totalChars + content.length > 20000) break;
      messages.add({
        'role': message.kind == MsgKind.user ? 'user' : 'assistant',
        'content': content,
      });
      totalChars += content.length;
    }
    final api = NirSimApiService(client: _client);
    try {
      final answer = await api.generalChat(
        messages: messages,
        role: request.preferences['role'] ?? 'general',
        depth: request.preferences['aiDepth'] ?? 'balanced',
        language: request.preferences['aiLang'] == 'ui'
            ? (request.preferences['uiLanguage'] ?? 'en')
            : 'auto',
      );
      return AiReply(text: answer, prototype: false);
    } on NirSimApiException catch (error) {
      throw AiServiceException(error.message);
    }
  }

  Future<AiReply> _sendCefr(AiRequest request) async {
    String selected(String label) {
      final match = RegExp(
        '(?:^|·)\\s*${RegExp.escape(label)}:\\s*([^·]+)',
      ).firstMatch(request.options);
      return match?.group(1)?.trim() ?? '';
    }

    final inputType = selected('Input');
    final compareLevel = selected('Compare with');
    final history = request.history
        .where((m) => m.kind == MsgKind.user || m.kind == MsgKind.assistant)
        .toList();
    // AppState includes the current user message in history; the API appends it once.
    if (history.isNotEmpty &&
        history.last.kind == MsgKind.user &&
        history.last.text.trim() == request.prompt.trim()) {
      history.removeLast();
    }

    final api = NirSimApiService(client: _client, baseUrl: _baseUrl);
    try {
      final answer = await api.analyzeCefr(
        text: request.prompt,
        inputType: inputType.isEmpty ? 'Text' : inputType,
        targetLevel: compareLevel.isEmpty ? null : compareLevel,
        history: history.map((m) => {
          'role': m.kind == MsgKind.user ? 'user' : 'assistant',
          'text': m.text,
        }).toList(),
      );
      return AiReply(text: answer, prototype: false);
    } on NirSimApiException catch (error) {
      throw AiServiceException(error.message);
    }
  }

  String _systemPrompt(AiRequest request) {
    final mode = request.modeId;
    final options = request.options.isEmpty ? 'No extra selections.' : request.options;
    final role = request.preferences['role'] ?? 'general';
    final depth = request.preferences['aiDepth'] ?? 'balanced';
    final outputLanguage = request.preferences['aiLang'] == 'ui'
        ? (request.preferences['uiLanguage'] ?? 'en')
        : 'English';

    const modeGuidance = <String, String>{
      'general': 'Answer clearly and helpfully, with a focus on English language learning, ELT, teaching, and study planning when relevant.',
      'niron': 'Act as a grammar and vocabulary intelligence tutor. Explain rules accurately, give natural examples, contrast common errors, and provide practice when useful.',
      'nirvo': 'Act as a supportive speaking-practice partner. Keep turns conversational, invite the learner to speak, and give concise corrections when useful.',
      'nirve': 'Act as an academic writing coach. Give actionable feedback on organization, coherence, grammar, vocabulary, and task achievement. Do not rewrite everything unless asked.',
      'nirev': 'Act as a careful language assessor. Evaluate only the evidence provided, use CEFR or the requested rubric, and explain uncertainty.',
      'niras': 'Act as an ELT assessment-item author. Create clear, level-appropriate tasks with unambiguous answer keys and plausible distractors.',
      'nira': 'Act as an experienced ELT teacher assistant. Produce practical, classroom-ready lesson plans, materials, rubrics, and feedback.',
      'sim': 'Role-play the requested real-life scenario. Stay in character, adapt to the learner level, and keep the interaction natural.',
      'cefr': 'Act as a cautious CEFR text analyst. Estimate the level from linguistic evidence, identify indicators, and avoid false precision.',
    };

    return [
      'You are NIR Intelligence, an academic ELT assistant. Pedagogy first, AI enhanced.',
      modeGuidance[mode] ?? modeGuidance['general']!,
      'Selected settings: $options',
      'User role: $role.',
      'Response detail: $depth.',
      'Respond in $outputLanguage unless the user explicitly requests another language.',
      'Be accurate, transparent about uncertainty, and never invent sources, scores, or learner data.',
    ].join('\n');
  }
}

class AiServiceException implements Exception {
  const AiServiceException(this.message);
  final String message;

  @override
  String toString() => message;
}
