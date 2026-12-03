import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../shell/shell_scaffold.dart';
import 'nirvo_embed_stub.dart'
    if (dart.library.html) 'nirvo_embed_web.dart';

class NirvoScreen extends StatelessWidget {
  const NirvoScreen({super.key});

  static final Uri _workspaceUri =
      Uri.parse('https://nirvo-nir-academy-ai.vercel.app/');

  Future<void> _openOriginal(BuildContext context) async {
    final opened = await launchUrl(
      _workspaceUri,
      mode: LaunchMode.externalApplication,
    );
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the NIRVO workspace.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: 'NIRVO | Speaking Intelligence',
      actions: [
        IconButton(
          tooltip: 'Open NIRVO in a new tab',
          onPressed: () => _openOriginal(context),
          icon: const Icon(Icons.open_in_new_rounded),
        ),
      ],
      body: NirvoEmbeddedWorkspace(uri: _workspaceUri),
    );
  }
}
