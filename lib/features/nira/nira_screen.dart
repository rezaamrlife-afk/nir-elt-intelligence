import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/ext.dart';
import '../shell/shell_scaffold.dart';
import 'nira_embed_stub.dart'
    if (dart.library.html) 'nira_embed_web.dart';

class NiraScreen extends StatelessWidget {
  const NiraScreen({super.key});

  static final Uri _workspaceUri = Uri.parse('https://nir-academy-ai.vercel.app/');

  Future<void> _openWorkspace(BuildContext context) async {
    final opened = await launchUrl(
      _workspaceUri,
      mode: LaunchMode.externalApplication,
    );
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('NIRA Workspace could not be opened. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final nir = context.nir;
    final cs = context.cs;

    return ShellScaffold(
      title: 'NIRA AI · Teacher Assistant',
      actions: [
        IconButton(
          tooltip: 'Open NIRA in a separate tab',
          onPressed: () => _openWorkspace(context),
          icon: const Icon(Icons.open_in_new_rounded),
        ),
        const SizedBox(width: 8),
      ],
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsetsDirectional.fromSTEB(16, 10, 12, 10),
            decoration: BoxDecoration(
              color: nir.surface,
              border: Border(bottom: BorderSide(color: nir.border)),
            ),
            child: Row(
              children: [
                Icon(Icons.school_rounded, color: cs.primary, size: 21),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'NIRA AI',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                      Text(
                        'Teacher AI Assistant · Original NIRA workspace',
                        style: TextStyle(
                          color: nir.secondaryText,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _openWorkspace(context),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: const Text('Open separately'),
                ),
              ],
            ),
          ),
          Expanded(
            child: ClipRect(
              child: NiraEmbeddedWorkspace(uri: _workspaceUri),
            ),
          ),
        ],
      ),
    );
  }
}
