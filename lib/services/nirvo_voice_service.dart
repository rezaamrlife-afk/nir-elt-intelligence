import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

/// Native speech recognition plus Gemini-generated NIRVO audio playback.
/// Recognition confidence is not phoneme-level pronunciation analysis.
class NirvoVoiceService {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final AudioPlayer _player = AudioPlayer();
  bool _ready = false;

  bool get isListening => _speech.isListening;

  Future<bool> initialize({
    required void Function(String) onStatus,
    required void Function(String) onError,
  }) async {
    try {
      _ready = await _speech.initialize(
        onStatus: onStatus,
        onError: (e) => onError(e.errorMsg),
      );
      await _player.setReleaseMode(ReleaseMode.stop);
      return _ready;
    } catch (_) {
      _ready = false;
      return false;
    }
  }

  Future<bool> listen({
    required String locale,
    required void Function(String, bool, double) onResult,
  }) async {
    if (!_ready) return false;
    try {
      await _player.stop();
      await _speech.listen(
        onResult: (result) => onResult(
          result.recognizedWords, result.finalResult, result.confidence),
        listenOptions: stt.SpeechListenOptions(
          localeId: locale,
          listenFor: const Duration(minutes: 2),
          pauseFor: const Duration(seconds: 5),
          partialResults: true,
          autoPunctuation: true,
          listenMode: stt.ListenMode.dictation,
        ),
      );
      return true;
    } catch (_) { return false; }
  }

  Future<void> stopListening() async {
    try { await _speech.stop(); } catch (_) {}
  }

  Future<void> playAudio(Uint8List bytes) async {
    await _speech.stop();
    await _player.stop();
    await _player.play(BytesSource(bytes, mimeType: 'audio/wav'));
  }

  Future<void> stopAll() async {
    try { await _speech.stop(); } catch (_) {}
    try { await _player.stop(); } catch (_) {}
  }

  Future<void> dispose() async {
    await stopAll();
    await _player.dispose();
  }
}
