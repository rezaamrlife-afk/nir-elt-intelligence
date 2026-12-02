import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class NirveEmbeddedWorkspace extends StatelessWidget {
  const NirveEmbeddedWorkspace({super.key, required this.uri});
  final Uri uri;
  Future<void> _open() async =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.edit_note_rounded, size: 42),
          const SizedBox(height: 12),
          const Text(
            'NIRVE opens in its original secure writing workspace on this platform.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _open,
            icon: const Icon(Icons.open_in_new_rounded),
            label: const Text('Open NIRVE'),
          ),
        ],
      ),
    ),
  );
}
