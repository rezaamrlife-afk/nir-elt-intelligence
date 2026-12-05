import 'package:flutter/material.dart';

import '../core/design_system/colors/brand_palette.dart';
import '../core/design_system/colors/module_palette.dart';

const List<String> kLevels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2'];

/// A selectable option shown above the composer (e.g. "Level: B1").
class OptGroup {
  const OptGroup(this.label, this.choices);
  final String label;
  final List<String> choices;
}

/// Gives each mode its own interaction surface.
/// standard: options bar + composer. voice: adds a speaking panel.
/// longText: large paste-friendly composer for text analysis.
enum ModeLayout { standard, voice, longText }

class LearningMode {
  const LearningMode({
    required this.id,
    required this.name,
    required this.tagline,
    required this.icon,
    required this.color,
    required this.prompts,
    this.groups = const [],
    this.layout = ModeLayout.standard,
  });

  final String id;
  final String name;
  final String tagline;
  final IconData icon;
  final Color color;
  final List<String> prompts;
  final List<OptGroup> groups;
  final ModeLayout layout;
}

const List<LearningMode> kModes = [
  LearningMode(
    id: 'general',
    name: 'General AI',
    tagline: 'Ask anything',
    icon: Icons.auto_awesome,
    color: NirBrandPalette.deepBrown,
    prompts: [
      'Explain the difference between "make" and "do"',
      'Give me a 10-minute warm-up activity for B1 learners',
      'Help me plan my study week for IELTS',
    ],
  ),
  LearningMode(
    id: 'niron',
    name: 'NIRON',
    tagline: 'Grammar & Vocabulary',
    icon: Icons.spellcheck,
    color: NirModulePalettes.niron.lightAccent,
    groups: [
      OptGroup('Focus', ['Grammar', 'Vocabulary', 'Both']),
      OptGroup('Level', kLevels),
    ],
    prompts: [
      'Explain present perfect vs past simple with examples',
      'Teach me 10 academic collocations for "research"',
      'Quiz me on first and second conditionals',
    ],
  ),
  LearningMode(
    id: 'nirvo',
    name: 'NIRVO',
    tagline: 'Speaking',
    icon: Icons.record_voice_over,
    color: NirModulePalettes.nirvo.lightAccent,
    layout: ModeLayout.voice,
    groups: [
      OptGroup('Task', ['Free talk', 'Pronunciation', 'Interview', 'IELTS Part 2']),
      OptGroup('Level', kLevels),
    ],
    prompts: [
      'Let\'s practise ordering food at a restaurant',
      'Give me a 2-minute topic to speak about',
      'How do I pronounce "comfortable" naturally?',
    ],
  ),
  LearningMode(
    id: 'nirve',
    name: 'NIRVE',
    tagline: 'Writing',
    icon: Icons.edit_note,
    color: NirModulePalettes.nirve.lightAccent,
    groups: [
      OptGroup('Text type', ['Essay', 'Email', 'Paragraph', 'Story', 'Report']),
      OptGroup('Level', kLevels),
    ],
    prompts: [
      'Give me feedback on my paragraph:',
      'Help me outline an opinion essay about remote work',
      'Rewrite this email to sound more formal:',
    ],
  ),
  LearningMode(
    id: 'nirev',
    name: 'NIREV',
    tagline: 'Assessment',
    icon: Icons.fact_check_outlined,
    color: NirModulePalettes.nirev.lightAccent,
    groups: [
      OptGroup('Skill', ['Speaking', 'Writing', 'Reading', 'Listening', 'Grammar']),
      OptGroup('Rubric', ['CEFR', 'IELTS', 'TOEFL', 'Custom']),
    ],
    prompts: [
      'Assess this paragraph against CEFR B2 descriptors:',
      'Create an analytic rubric for a 150-word email task',
      'Suggest next steps for a learner stuck at B1',
    ],
  ),
  LearningMode(
    id: 'niras',
    name: 'NIRAS',
    tagline: 'Exam Authoring',
    icon: Icons.quiz_outlined,
    color: NirModulePalettes.niras.lightAccent,
    groups: [
      OptGroup('Skill', ['Reading', 'Listening', 'Grammar', 'Vocabulary', 'Writing']),
      OptGroup('Item type', ['MCQ', 'Cloze', 'True/False', 'Matching', 'Short answer']),
      OptGroup('Items', ['5', '10', '20']),
      OptGroup('Level', kLevels),
    ],
    prompts: [
      'Write a reading passage with 5 MCQs on urban gardening',
      'Create a 10-item cloze test on prepositions',
      'Draft a marking scheme for a speaking test',
    ],
  ),
  LearningMode(
    id: 'nira',
    name: 'NIRA AI',
    tagline: 'Teacher Assistant',
    icon: Icons.school_outlined,
    color: NirModulePalettes.nira.lightAccent,
    groups: [
      OptGroup('Task', ['Lesson plan', 'Worksheet', 'Rubric', 'Parent message', 'Feedback comments']),
      OptGroup('Level', kLevels),
    ],
    prompts: [
      'Plan a 45-minute lesson on the past continuous',
      'Write feedback comments for a B1 writing class',
      'Draft a polite message to parents about homework',
    ],
  ),
  LearningMode(
    id: 'sim',
    name: 'NIR SIM',
    tagline: 'AI Simulation',
    icon: Icons.theater_comedy_outlined,
    color: NirModulePalettes.simulation.lightAccent,
    groups: [
      OptGroup('Scenario', ['Job interview', 'Airport', 'Hotel check-in', 'Doctor visit', 'Classroom']),
      OptGroup('Level', kLevels),
    ],
    prompts: [
      'Start a job interview simulation',
      'Let\'s role-play a hotel check-in',
      'I am a customer returning a product. You are the clerk.',
    ],
  ),
  LearningMode(
    id: 'cefr',
    name: 'NIR CEFR Checker',
    tagline: 'Level analysis',
    icon: Icons.stacked_bar_chart,
    color: NirModulePalettes.cefr.lightAccent,
    layout: ModeLayout.longText,
    groups: [
      OptGroup('Input', ['Text', 'Vocabulary list']),
      OptGroup('Compare with', kLevels),
    ],
    prompts: [
      'Check the CEFR level of the following text:',
      'Which words in this list are above B2?',
      'Simplify this paragraph to A2 level:',
    ],
  ),
];

LearningMode modeById(String id) =>
    kModes.firstWhere((m) => m.id == id, orElse: () => kModes.first);
