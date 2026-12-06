import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class NirasEmbeddedWorkspace extends StatelessWidget {
  const NirasEmbeddedWorkspace({super.key, required this.uri});

  final Uri uri;

  Future<void> _open(BuildContext context) async {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the original NIRAS workspace.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.quiz_rounded, size: 48, color: colors.primary),
              const SizedBox(height: 16),
              Text(
                'Continue in the original NIRAS workspace',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 10),
              Text(
                'The original workspace keeps your NIRAS sign-in, saved exams, document uploads, AI generation and PDF/Word exports working with its own API and database.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: () => _open(context),
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Open NIRAS'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
