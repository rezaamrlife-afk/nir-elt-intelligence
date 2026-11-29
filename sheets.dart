import 'package:flutter/material.dart';

import '../../core/ext.dart';

void _soon(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(context.t('notAvailable'))));
}

/// Attachments UI. Prototype only: nothing is uploaded or read.
void showAttachSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final it in <(IconData, String)>[
            (Icons.photo_camera_outlined, 'attachCamera'),
            (Icons.photo_outlined, 'attachPhotos'),
            (Icons.attach_file_rounded, 'attachFiles'),
          ])
            ListTile(
              leading: Icon(it.$1),
              title: Text(ctx.t(it.$2)),
              onTap: () {
                Navigator.pop(ctx);
                _soon(context);
              },
            ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
}

void showVoiceSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(ctx.t('voiceTitle'),
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            const VoicePanel(),
          ],
        ),
      ),
    ),
  );
}

/// Voice input UI (animation only). No audio is recorded.
class VoicePanel extends StatefulWidget {
  const VoicePanel({super.key});

  @override
  State<VoicePanel> createState() => _VoicePanelState();
}

class _VoicePanelState extends State<VoicePanel> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  bool _on = false;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _toggle() {
    setState(() => _on = !_on);
    if (_on) {
      _c.repeat(reverse: true);
    } else {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = context.cs.primary;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 112,
            child: AnimatedBuilder(
              animation: _c,
              builder: (_, __) => Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 64 + 44 * _c.value,
                    height: 64 + 44 * _c.value,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent.withAlpha((70 * (1 - _c.value)).round()),
                    ),
                  ),
                  Material(
                    color: _on ? accent : context.nir.surface,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _toggle,
                      child: SizedBox(
                        width: 64,
                        height: 64,
                        child: Icon(
                          _on ? Icons.stop_rounded : Icons.mic_rounded,
                          size: 30,
                          color: _on ? Colors.white : context.cs.onSurface,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Text(_on ? context.t('listening') : context.t('tapToSpeak'),
              style: const TextStyle(fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          Text(
            context.t('voiceNote'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: context.nir.secondaryText),
          ),
        ],
      ),
    );
  }
}
