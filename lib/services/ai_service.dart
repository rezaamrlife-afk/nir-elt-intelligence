import '../data/models.dart';

class AiRequest {
  const AiRequest({
    required this.modeId,
    required this.prompt,
    required this.options,
    required this.history,
    this.preferences = const {},
  });

  final String modeId; // general, niron, nirvo, ...
  final String prompt; // what the learner typed
  final String options; // e.g. "Focus: Grammar · Level: B1"
  final List<Message> history;

  /// Role, profile fields and AI/accessibility preferences (for a future backend).
  final Map<String, String> preferences;
}

class AiReply {
  const AiReply({required this.text, required this.prototype});
  final String text;

  /// true  -> placeholder, NOT a real model answer (rendered with a Prototype label)
  /// false -> real model answer
  final bool prototype;
}

/// Integration seam for the future.
///
/// Implement this interface (e.g. `SupabaseAiService`, which could call an
/// Edge Function hosting your NIRON / NIRVO / ... prompts) and assign it in
/// `AppState.ai`. Nothing else in the UI needs to change.
abstract class AiService {
  bool get isLive;
  Future<AiReply> send(AiRequest request);
}

/// Default service. Calls nothing, invents nothing: it only echoes the
/// structured request so you can see exactly what a real backend would receive.
class PrototypeAiService implements AiService {
  @override
  bool get isLive => false;

  @override
  Future<AiReply> send(AiRequest request) async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    return AiReply(text: request.prompt, prototype: true);
  }
}
