import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/ext.dart';
import '../shell/shell_scaffold.dart';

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
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: nir.surface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: nir.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.school_rounded, color: cs.primary, size: 28),
                          const SizedBox(width: 10),
                          Text(
                            'NIR ELT INTELLIGENCE',
                            style: TextStyle(
                              color: cs.primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.4,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 22),
                      const Text(
                        'NIRA AI',
                        style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Teacher AI Assistant',
                        style: TextStyle(
                          color: nir.secondaryText,
                          fontSize: 19,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'A pedagogy-first ELT platform with six specialised tools for lesson planning, IELTS task generation, corrective feedback, classroom materials and evidence-based prompt design.',
                        style: TextStyle(
                          color: nir.secondaryText,
                          fontSize: 15,
                          height: 1.55,
                        ),
                      ),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: () => _openWorkspace(context),
                        icon: const Icon(Icons.open_in_new_rounded),
                        label: const Text('Open Full NIRA Workspace'),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Opens the original NIRA application in a separate tab. Its tools, account and existing data remain in the original workspace.',
                        style: TextStyle(color: nir.secondaryText, fontSize: 12, height: 1.45),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 720 ? 3 : (constraints.maxWidth >= 420 ? 2 : 1);
                    final cards = [
                      _NiraCapability(
                        icon: Icons.auto_awesome_rounded,
                        title: 'Prompt Generator',
                        description:
                            'Build structured, pedagogically sound prompts for professional ELT tasks.',
                      ),
                      _NiraCapability(
                        icon: Icons.menu_book_rounded,
                        title: 'Lesson Planner',
                        description:
                            'Create TESOL-aligned lessons with PPP/TBL stages, timings and materials.',
                      ),
                      _NiraCapability(
                        icon: Icons.insights_rounded,
                        title: 'IELTS Generator',
                        description:
                            'Generate band-targeted IELTS tasks for Writing, Reading and Speaking.',
                      ),
                      _NiraCapability(
                        icon: Icons.fact_check_rounded,
                        title: 'Error Correction',
                        description:
                            'Provide detailed corrective feedback with CEFR and linguistic notes.',
                      ),
                      _NiraCapability(
                        icon: Icons.description_rounded,
                        title: 'Worksheet Builder',
                        description:
                            'Create print-ready classroom worksheets with exercises and answer keys.',
                      ),
                      _NiraCapability(
                        icon: Icons.library_books_rounded,
                        title: 'Prompt Library',
                        description:
                            'Browse curated, classroom-ready prompts organised by ELT task and skill.',
                      ),
                      _NiraCapability(
                        icon: Icons.forum_rounded,
                        title: 'Pedagogical AI Assistant',
                        description:
                            'Get teacher-focused support across professional ELT workflows.',
                      ),
                    ];
                    return GridView.count(
                      crossAxisCount: columns,
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: columns == 1 ? 2.1 : 1.25,
                      children: cards
                          .map((card) => _CapabilityCard(card: card))
                          .toList(),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NiraCapability {
  const _NiraCapability({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;
}

class _CapabilityCard extends StatelessWidget {
  const _CapabilityCard({required this.card});

  final _NiraCapability card;

  @override
  Widget build(BuildContext context) {
    final nir = context.nir;
    final cs = context.cs;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: nir.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: nir.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(card.icon, color: cs.primary, size: 24),
          const SizedBox(height: 12),
          Text(card.title, style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 7),
          Expanded(
            child: Text(
              card.description,
              style: TextStyle(color: nir.secondaryText, fontSize: 13, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}
