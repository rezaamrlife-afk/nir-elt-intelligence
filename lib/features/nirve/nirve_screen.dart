import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../shell/shell_scaffold.dart';
import 'nirve_embed_stub.dart' if (dart.library.html) 'nirve_embed_web.dart';

class NirveScreen extends StatelessWidget {
  const NirveScreen({super.key});
  static final Uri _workspaceUri = Uri.parse(
    'https://nirve-nir-academy-ai.vercel.app/',
  );

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: 'NIRVE · Writing Intelligence',
      actions: [
        IconButton(
          tooltip: 'Open NIRVE in a separate tab',
          onPressed: () =>
              launchUrl(_workspaceUri, mode: LaunchMode.externalApplication),
          icon: const Icon(Icons.open_in_new_rounded),
        ),
        const SizedBox(width: 8),
      ],
      body: NirveEmbeddedWorkspace(uri: _workspaceUri),
    );
  }
}
