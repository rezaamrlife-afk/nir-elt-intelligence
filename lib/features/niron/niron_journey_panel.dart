import 'package:flutter/material.dart';

class NironJourneyPanel extends StatelessWidget {
  const NironJourneyPanel({
    super.key,
    required this.onOpenCore,
    required this.onOpenVocabulary,
    required this.onOpenGrammar,
    required this.onOpenModule,
  });

  final VoidCallback onOpenCore;
  final VoidCallback onOpenVocabulary;
  final VoidCallback onOpenGrammar;
  final ValueChanged<String> onOpenModule;

  static const _chapters = <({String title, String text, List<String> points})>[
    (
      title: 'What is NIRON?',
      text: 'NIRON is a specialized language intelligence system — not a tutor or a course. It helps you identify what to improve in English through CEFR alignment and IELTS mapping.',
      points: [
        'Lexical intelligence',
        'Grammar pattern recognition',
        'Adaptive diagnosis instead of generic practice',
      ],
    ),
    (
      title: 'How Intelligence Works',
      text: 'Enter a word, phrase, or grammar structure. NIRON analyses it against your CEFR level and IELTS target, then presents a structured, level-aware report.',
      points: [
        'CEFR alignment from A1 to C2',
        'IELTS band mapping from 5 to 9',
        'Lexical and grammatical analysis',
      ],
    ),
    (
      title: 'The Five Intelligence Tabs',
      text: 'Core analysis is organized into five diagnostic layers. Each layer reveals a different dimension of your language precision.',
      points: [
        'Diagnosis',
        'Analysis',
        'Practice',
        'Pathway',
        'Definitions',
      ],
    ),
    (
      title: 'Intelligence Modules',
      text: 'NIR Intelligence brings the original NIRON learning domains together with additional practice and progress tools.',
      points: [
        'Vocabulary Hub — generate CEFR-aligned word sets with meanings, collocations, register, and IELTS relevance.',
        'Grammar Lab — explore grammar patterns and strengthen structural accuracy.',
      ],
    ),
    (
      title: 'Precision Learning Philosophy',
      text: 'NIRON measures, diagnoses, and targets. Clear, focused input helps produce a more useful diagnosis.',
      points: [
        'Be specific: enter one word or structure at a time.',
        'Set your actual CEFR level for more relevant guidance.',
        'Use the pathway to target gaps rather than memorizing disconnected lists.',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.route_outlined, color: colors.primary, size: 26),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'NIRON Journey',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    const Chip(label: Text('5 chapters')),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'AI does not learn for you. It helps you see what to improve next.',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontStyle: FontStyle.italic,
                        color: colors.primary,
                      ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'A short guide to NIRON’s intelligence model, analysis workflow, and learning modules.',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('NIRON Workspace', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 5),
                const Text('All NIRON learning tools, together inside NIR Intelligence. Choose a module to begin.'),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    ('Core Intelligence', 'Analyse vocabulary and grammar', Icons.psychology_outlined, 'core'),
                    ('Vocabulary Hub', 'Build CEFR-aligned vocabulary', Icons.menu_book_outlined, 'vocabulary'),
                    ('Dictionary', 'Look up and analyse words', Icons.import_contacts_outlined, 'dictionary'),
                    ('Dictionary+', 'Explore extended word tools', Icons.library_books_outlined, 'dictionaryPlus'),
                    ('Learning Lab', 'Review and practise saved words', Icons.science_outlined, 'learningLab'),
                    ('Grammar Lab', 'Practise grammar adaptively', Icons.rule_outlined, 'grammarLab'),
                    ('Context Practice', 'Use vocabulary in context', Icons.edit_note_outlined, 'contextPractice'),
                    ('Word Network', 'Explore word connections', Icons.hub_outlined, 'vocabularyNetwork'),
                    ('Adaptive Coach', 'Get your next learning step', Icons.auto_awesome_outlined, 'adaptiveCoach'),
                    ('History', 'Revisit previous analyses', Icons.history, 'history'),
                    ('Saved Outputs', 'Open saved learning results', Icons.bookmarks_outlined, 'savedOutputs'),
                    ('Progress', 'View learning progress', Icons.insights_outlined, 'dashboard'),
                    ('Backup & Restore', 'Export or restore your data', Icons.backup_outlined, 'backup'),
                  ].map((item) => SizedBox(
                    width: 220,
                    child: Card(
                      margin: EdgeInsets.zero,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => onOpenModule(item.$4),
                        child: Padding(
                          padding: const EdgeInsets.all(13),
                          child: Row(
                            children: [
                              Icon(item.$3, color: colors.primary, size: 23),
                              const SizedBox(width: 11),
                              Expanded(child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(item.$1, style: const TextStyle(fontWeight: FontWeight.w700)),
                                  const SizedBox(height: 3),
                                  Text(item.$2, style: Theme.of(context).textTheme.bodySmall),
                                ],
                              )),
                              const Icon(Icons.chevron_right, size: 18),
                            ],
                          ),
                        ),
                      ),
                    ),
                  )).toList(),
                ),
              ],
            ),
          ),
        ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => NironAboutPage(
                  onOpenCore: onOpenCore,
                  onOpenVocabulary: onOpenVocabulary,
                  onOpenGrammar: onOpenGrammar,
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: colors.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(Icons.auto_awesome_outlined, color: colors.onPrimaryContainer),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'What is NIRON?',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Discover the intelligence model, CEFR alignment, and precision-learning approach.',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Read More About NIRON',
                          style: TextStyle(color: colors.primary, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios_rounded, size: 16, color: colors.primary),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: onOpenCore,
          icon: const Icon(Icons.psychology_outlined),
          label: const Text('Begin with Core Analysis'),
        ),
      ],
    );
  }
}


class NironAboutPage extends StatelessWidget {
  const NironAboutPage({
    super.key,
    required this.onOpenCore,
    required this.onOpenVocabulary,
    required this.onOpenGrammar,
  });

  final VoidCallback onOpenCore;
  final VoidCallback onOpenVocabulary;
  final VoidCallback onOpenGrammar;

  static const _icons = <IconData>[
    Icons.psychology_outlined,
    Icons.account_tree_outlined,
    Icons.layers_outlined,
    Icons.widgets_outlined,
    Icons.track_changes_outlined,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('About NIRON'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Card(
                clipBehavior: Clip.antiAlias,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [colors.primaryContainer, colors.surfaceContainerHighest],
                    ),
                  ),
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'NIRON · LANGUAGE INTELLIGENCE',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: colors.primary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Understand your English. Improve with precision.',
                        style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'NIRON is a specialized language intelligence system—not a tutor or a course. It helps identify what to improve through CEFR-aligned vocabulary and grammar analysis, IELTS mapping, and focused learning pathways.',
                        style: theme.textTheme.bodyLarge?.copyWith(height: 1.55),
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: const [
                          _NironInfoPill(label: 'CEFR · A1–C2'),
                          _NironInfoPill(label: 'IELTS · 5–9'),
                          _NironInfoPill(label: 'Vocabulary + Grammar'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              for (var i = 0; i < NironJourneyPanel._chapters.length; i++)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: colors.primaryContainer,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(_icons[i], color: colors.onPrimaryContainer),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('0${i + 1} · NIRON FRAMEWORK', style: theme.textTheme.labelSmall?.copyWith(color: colors.primary, fontWeight: FontWeight.w800, letterSpacing: .8)),
                                  const SizedBox(height: 3),
                                  Text(NironJourneyPanel._chapters[i].title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(NironJourneyPanel._chapters[i].text, style: theme.textTheme.bodyMedium?.copyWith(height: 1.55)),
                        const SizedBox(height: 12),
                        if (i == 2)
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (var j = 0; j < NironJourneyPanel._chapters[i].points.length; j++)
                                Chip(
                                  avatar: CircleAvatar(
                                    backgroundColor: colors.primaryContainer,
                                    child: Text('${j + 1}', style: TextStyle(color: colors.onPrimaryContainer, fontSize: 12)),
                                  ),
                                  label: Text(NironJourneyPanel._chapters[i].points[j]),
                                ),
                            ],
                          )
                        else
                          for (final point in NironJourneyPanel._chapters[i].points)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 9),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.check_circle_outline, size: 18, color: colors.primary),
                                  const SizedBox(width: 10),
                                  Expanded(child: Text(point, style: theme.textTheme.bodyMedium?.copyWith(height: 1.4))),
                                ],
                              ),
                            ),
                        if (i == 3) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  onOpenVocabulary();
                                },
                                icon: const Icon(Icons.menu_book_outlined),
                                label: const Text('Open Vocabulary Hub'),
                              ),
                              OutlinedButton.icon(
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  onOpenGrammar();
                                },
                                icon: const Icon(Icons.rule_outlined),
                                label: const Text('Open Grammar Lab'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 6),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  onOpenCore();
                },
                icon: const Icon(Icons.psychology_outlined),
                label: const Text('Begin with Core Analysis'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NironInfoPill extends StatelessWidget {
  const _NironInfoPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: colors.surface.withOpacity(.72),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
    );
  }
}
