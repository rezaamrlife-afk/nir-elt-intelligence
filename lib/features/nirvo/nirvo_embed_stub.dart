import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class NirvoEmbeddedWorkspace extends StatelessWidget {
  const NirvoEmbeddedWorkspace({super.key, required this.uri});

  final Uri uri;

  Future<void> _open() async {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened) throw StateError('Could not open the NIRVO workspace.');
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.record_voice_over_rounded, size: 44),
            const SizedBox(height: 14),
            const Text(
              'The full NIRVO Speaking Intelligence workspace opens securely in your browser on this device.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _open,
              icon: const Icon(Icons.open_in_new_rounded),
              label: const Text('Open NIRVO'),
            ),
          ],
        ),
      ),
    );
  }
}
