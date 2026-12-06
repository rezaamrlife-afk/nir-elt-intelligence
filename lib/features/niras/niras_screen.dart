import 'package:flutter/material.dart';

import '../../core/nir_module_header.dart';
import '../shell/shell_scaffold.dart';
import 'niras_embed.dart';

/// NIRAS remains the original, independent exam-authoring application.
/// Embedding it keeps its full builder, upload pipeline, exports, account and
/// existing API/data boundary intact instead of creating a partial rewrite.
class NirasScreen extends StatelessWidget {
  const NirasScreen({super.key});

  static final Uri _workspaceUri =
      Uri.parse('https://niras-nir-academy-ai.vercel.app/');

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: 'NIRAS',
      body: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const NirModuleHeader(
              title: 'NIRAS',
              subtitle: 'Professional Exam Authoring · Build, validate and export ELT assessments',
              icon: Icons.quiz_rounded,
              statusLabel: 'Original workspace',
              statusDetail: 'Independent NIRAS account, exam library and AI API',
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: NirasEmbeddedWorkspace(uri: _workspaceUri),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
