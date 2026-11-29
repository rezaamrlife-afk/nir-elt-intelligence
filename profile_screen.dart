import 'package:flutter/material.dart';

import '../../core/app_state.dart';
import '../../core/ext.dart';
import '../../core/widgets.dart';
import '../../data/modes.dart';
import '../shell/shell_scaffold.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final TextEditingController _name;
  late final TextEditingController _goal;
  late String _level;

  @override
  void initState() {
    super.initState();
    final app = context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
    _name = TextEditingController(text: app.profileName);
    _goal = TextEditingController(text: app.profileGoal);
    _level = app.profileLevel;
  }

  @override
  void dispose() {
    _name.dispose();
    _goal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final nir = context.nir;
    final initial = (_name.text.isEmpty ? 'N' : _name.text[0]).toUpperCase();

    Widget stat(String label, int v) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: nir.surface,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Text('$v', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
                Text(label, style: TextStyle(fontSize: 12, color: nir.secondaryText)),
              ],
            ),
          ),
        );

    return ShellScaffold(
      title: context.t('nav_profile'),
      body: Centered(
        maxWidth: 560,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Center(
              child: CircleAvatar(
                radius: 40,
                backgroundColor: context.cs.primary.withAlpha(50),
                child: Text(initial,
                    style: TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        color: context.cs.primary)),
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                stat(context.t('statChats'), app.chats.length),
                const SizedBox(width: 12),
                stat(context.t('statMsgs'), app.messageCount),
              ],
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _name,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: context.t('profileName'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            SectionLabel(context.t('cefrLevel')),
            Wrap(
              spacing: 8,
              children: [
                for (final l in kLevels)
                  ChoiceChip(
                    label: Text(l),
                    selected: _level == l,
                    onSelected: (_) => setState(() => _level = l),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _goal,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: context.t('goal'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () {
                app.saveProfile(name: _name.text, level: _level, goal: _goal.text);
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(
                    content: Text(context.t('saved')),
                    duration: const Duration(seconds: 1),
                  ));
              },
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(context.t('save')),
            ),
            const SizedBox(height: 14),
            Text(context.t('localOnly'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: nir.secondaryText)),
          ],
        ),
      ),
    );
  }
}
