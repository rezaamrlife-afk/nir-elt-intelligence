import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

/// Device/browser-native speech tools for the NIRVE writing editor.
class NirveVoiceTools extends StatefulWidget {
  const NirveVoiceTools({
    super.key,
    required this.controller,
    required this.busy,
    required this.fontSize,
    required this.onFontSizeChanged,
  });

  final TextEditingController controller;
  final bool busy;
  final double fontSize;
  final ValueChanged<double> onFontSizeChanged;

  @override
  State<NirveVoiceTools> createState() => _NirveVoiceToolsState();
}

class _NirveVoiceToolsState extends State<NirveVoiceTools> {
  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _speechReady = false;
  bool _isDictating = false;
  bool _isReading = false;
  String _locale = 'en-US';
  String _dictationBase = '';
  String _lastCommittedSpeech = '';
  String _message = '';

  @override
  void initState() {
    super.initState();
    unawaited(_initialize());
  }

  @override
  void didUpdateWidget(covariant NirveVoiceTools oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.busy && !oldWidget.busy) unawaited(_stopAll());
  }

  Future<void> _initialize() async {
    try {
      _speechReady = await _speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          setState(() {
            _isDictating = status == 'listening';
            if (!_isDictating && _message.startsWith('Listening')) {
              _message = 'Dictation paused. Tap Dictate to continue.';
            }
          });
        },
        onError: (_) {
          if (mounted) setState(() {
            _isDictating = false;
            _message = 'Speech recognition stopped. Check microphone permission and try again.';
          });
        },
      );
    } catch (_) {
      _speechReady = false;
    }
    // A TTS failure must not disable microphone dictation.
    try {
      await _tts.awaitSpeakCompletion(true);
      await _tts.setLanguage(_locale);
      await _tts.setSpeechRate(0.48);
    } catch (_) {}
    if (mounted) setState(() {});
  }

  Future<void> _toggleDictation() async {
    if (_isDictating || _speech.isListening) {
      await _speech.stop();
      return;
    }
    if (!_speechReady) {
      await _initialize();
      if (!_speechReady) {
        if (mounted) setState(() => _message = 'Dictation is not supported or microphone access is unavailable on this device/browser.');
        return;
      }
    }
    try {
      await _tts.stop();
    } catch (_) {}
    _dictationBase = widget.controller.text.trimRight();
    _lastCommittedSpeech = '';
    try {
      await _speech.listen(
        onResult: (result) {
          final recognised = result.recognizedWords.trim();
          if (result.finalResult && recognised.isNotEmpty) {
            final delta = recognised.startsWith(_lastCommittedSpeech)
                ? recognised.substring(_lastCommittedSpeech.length).trim()
                : recognised;
            if (delta.isNotEmpty) {
              final combined = _dictationBase.isEmpty ? delta : '$_dictationBase $delta';
              widget.controller.value = TextEditingValue(
                text: combined,
                selection: TextSelection.collapsed(offset: combined.length),
              );
              _dictationBase = combined;
            }
            _lastCommittedSpeech = recognised;
            if (mounted) setState(() => _message = 'Dictation added to your draft.');
          } else if (recognised.isNotEmpty && mounted) {
            setState(() => _message = 'Listening: $recognised');
          }
        },
        listenOptions: stt.SpeechListenOptions(
          localeId: _locale,
          listenFor: const Duration(minutes: 1),
          pauseFor: const Duration(seconds: 5),
          listenMode: stt.ListenMode.dictation,
          partialResults: true,
          autoPunctuation: true,
        ),
      );
      if (mounted) setState(() {
        _isDictating = _speech.isListening;
        _message = _isDictating ? 'Listening…' : 'Microphone is ready.';
      });
    } catch (_) {
      if (mounted) setState(() {
        _isDictating = false;
        _message = 'Unable to start dictation. Check microphone permission.';
      });
    }
  }

  List<String> _chunks(String text) {
    final chunks = <String>[];
    var current = '';
    for (final sentence in text.split(RegExp(r'(?<=[.!?])\s+'))) {
      var part = sentence.trim();
      while (part.length > 200) {
        final cut = part.lastIndexOf(' ', 200);
        final splitAt = cut > 0 ? cut : 200;
        final head = part.substring(0, splitAt).trim();
        if (head.isNotEmpty) chunks.add(head);
        part = part.substring(splitAt).trim();
      }
      if (part.isEmpty) continue;
      if (current.isNotEmpty && current.length + part.length + 1 > 200) {
        chunks.add(current);
        current = part;
      } else {
        current = current.isEmpty ? part : '$current $part';
      }
    }
    if (current.isNotEmpty) chunks.add(current);
    return chunks;
  }

  Future<void> _readAloud() async {
    final text = widget.controller.text.trim();
    if (text.isEmpty) {
      if (mounted) setState(() => _message = 'Write something first.');
      return;
    }
    try {
      await _speech.stop();
    } catch (_) {}
    try {
      await _tts.stop();
    } catch (_) {}
    if (mounted) setState(() {
      _isDictating = false;
      _isReading = true;
      _message = 'Reading your writing…';
    });
    try {
      await _tts.setLanguage(_locale);
      await _tts.setSpeechRate(0.48);
      for (final chunk in _chunks(text)) {
        if (!mounted) break;
        await _tts.speak(chunk);
      }
    } catch (_) {
      if (mounted) setState(() => _message = 'Read aloud is not supported by this device/browser.');
    } finally {
      if (mounted) setState(() {
        _isReading = false;
        if (_message == 'Reading your writing…') _message = 'Reading complete.';
      });
    }
  }

  Future<void> _stopAll() async {
    try {
      await _speech.stop();
    } catch (_) {}
    try {
      await _tts.stop();
    } catch (_) {}
    if (mounted) setState(() {
      _isDictating = false;
      _isReading = false;
    });
  }

  @override
  void dispose() {
    unawaited(_speech.stop().catchError((_) {}));
    unawaited(_tts.stop().catchError((_) {}));
    super.dispose();
  }

  Widget _stat(String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(value, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          Text(label, style: Theme.of(context).textTheme.labelSmall),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final text = widget.controller.text.trim();
    final words = text.isEmpty ? 0 : text.split(RegExp(r'\s+')).length;
    final sentences = text.isEmpty ? 0 : text.split(RegExp(r'[.!?]+')).where((s) => s.trim().isNotEmpty).length;
    final paragraphs = text.isEmpty ? 0 : text.split(RegExp(r'\n\s*\n')).where((s) => s.trim().isNotEmpty).length;
    final average = sentences == 0 ? 0 : (words / sentences).round();
    final readingMinutes = words == 0 ? 0 : (words / 200).ceil();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Smart Writing Tools', style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          Wrap(spacing: 18, runSpacing: 12, children: [
            _stat('WORDS', '$words'),
            _stat('SENTENCES', '$sentences'),
            _stat('PARAGRAPHS', '$paragraphs'),
            _stat('WORDS / SENTENCE', '$average'),
            _stat('READING TIME', '$readingMinutes min'),
          ]),
          const Divider(height: 24),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
              onPressed: widget.busy || _isReading ? null : _toggleDictation,
              icon: Icon(_isDictating ? Icons.mic_off_rounded : Icons.mic_rounded),
              label: Text(_isDictating ? 'Stop Dictation' : 'Dictate'),
            ),
            OutlinedButton.icon(
              onPressed: widget.busy || _isDictating || _isReading ? null : _readAloud,
              icon: const Icon(Icons.volume_up_rounded),
              label: const Text('Read aloud'),
            ),
            OutlinedButton.icon(
              onPressed: _isDictating || _isReading ? _stopAll : null,
              icon: const Icon(Icons.stop_rounded),
              label: const Text('Stop'),
            ),
            PopupMenuButton<String>(
              onSelected: (value) async {
                setState(() => _locale = value);
                try {
                  await _tts.setLanguage(value);
                } catch (_) {}
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'en-US', child: Text('English (US)')),
                PopupMenuItem(value: 'en-GB', child: Text('English (UK)')),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.language_rounded, size: 18),
                  const SizedBox(width: 6),
                  Text(_locale == 'en-GB' ? 'English (UK)' : 'English (US)'),
                  const Icon(Icons.arrow_drop_down),
                ]),
              ),
            ),
            IconButton(
              tooltip: 'Decrease editor font size',
              onPressed: widget.fontSize <= 12 ? null : () => widget.onFontSizeChanged(widget.fontSize - 1),
              icon: const Icon(Icons.text_decrease_rounded),
            ),
            IconButton(
              tooltip: 'Increase editor font size',
              onPressed: widget.fontSize >= 22 ? null : () => widget.onFontSizeChanged(widget.fontSize + 1),
              icon: const Icon(Icons.text_increase_rounded),
            ),
          ]),
          if (_message.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(_message, style: Theme.of(context).textTheme.bodySmall),
          ],
          const SizedBox(height: 4),
          Text(
            'Voice input uses your device/browser speech recognition. Browser support and microphone permissions may vary.',
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ]),
      ),
    );
  }
}
