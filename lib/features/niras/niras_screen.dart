import 'package:flutter/material.dart';

import '../shell/shell_scaffold.dart';
import 'niras_embed.dart';

/// Show the original NIRAS workspace without a second, redesigned module UI.
/// The original application owns its complete interface, authentication,
/// exam library, AI workflow, exports, Supabase project and Groq API.
class NirasScreen extends StatelessWidget {
  const NirasScreen({super.key});

  static final Uri _workspaceUri =
      Uri.parse('https://nir-elt-intelligence.vercel.app/niras/');

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: 'NIRAS',
      body: SizedBox.expand(
        child: NirasEmbeddedWorkspace(uri: _workspaceUri),
      ),
    );
  }
}
