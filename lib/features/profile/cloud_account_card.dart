import 'package:flutter/material.dart';

import '../../core/ext.dart';
import '../../core/design_system/colors/semantic_palette.dart';
import '../../services/nir_cloud_service.dart';
import '../../services/niron_local_store.dart';

class CloudAccountCard extends StatefulWidget {
  const CloudAccountCard({super.key});

  @override
  State<CloudAccountCard> createState() => _CloudAccountCardState();
}

class _CloudAccountCardState extends State<CloudAccountCard> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _create = false;
  bool _showPassword = false;
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() { _busy = true; _message = null; });
    try {
      await action();
      // Successful actions such as sync set their own specific result message.
      // Do not overwrite that result with a generic connection status.
    } catch (error) {
      if (mounted) setState(() => _message = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sync() async {
    final app = context.app;
    final result = await NirCloudService.instance.sync(
      localStore: NironLocalStore(),
      chats: app.chats.map((chat) => chat.toJson()).toList(),
      profile: {
        'display_name': app.profileName,
        'level': app.profileLevel,
        'goal': app.profileGoal,
        'role': app.role,
        'role_fields': app.pf,
        'preferences': app.prefs,
      },
    );
    app.restoreCloudProfile(result.profile);
    app.restoreCloudChats(result.chats);
    if (mounted) setState(() => _message = 'Cloud sync complete · ${result.recordCount} records · ${result.chats.length} chats');
  }

  @override
  Widget build(BuildContext context) {
    final user = NirCloudService.instance.currentUser;
    final cs = context.cs;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [cs.primary.withAlpha(30), context.nir.surface],
        ),
        border: Border.all(color: context.nir.border),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(color: cs.primary.withAlpha(18), blurRadius: 18, offset: const Offset(0, 6)),
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.cloud_sync_rounded, color: cs.primary),
          const SizedBox(width: 10),
          Expanded(child: Text('NIR Intelligence Cloud',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
          if (user != null) Icon(Icons.verified_rounded, color: NirSemanticPalette.success(Theme.of(context).brightness), size: 19),
        ]),
        const SizedBox(height: 8),
        if (user == null) ...[
          Text('Sign in to back up and sync your learning data across devices.',
              style: TextStyle(color: context.nir.secondaryText, fontSize: 13)),
          if (_create)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: TextField(controller: _name, decoration: const InputDecoration(labelText: 'Full name')),
            ),
          TextField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          TextField(
            controller: _password,
            obscureText: !_showPassword,
            decoration: InputDecoration(labelText: 'Password', suffixIcon: IconButton(
              tooltip: _showPassword ? 'Hide password' : 'Show password',
              onPressed: () => setState(() => _showPassword = !_showPassword),
              icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
            )),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: FilledButton(
              onPressed: _busy ? null : () => _run(() async {
                if (_create) {
                  await NirCloudService.instance.signUp(_email.text, _password.text, displayName: _name.text);
                } else {
                  await NirCloudService.instance.signIn(_email.text, _password.text);
                }
                if (NirCloudService.instance.currentUser != null) {
                  await _sync();
                }
              }),
              child: Text(_busy ? 'Please wait…' : (_create ? 'Create account' : 'Sign in')),
            )),
            TextButton(
              onPressed: _busy ? null : () => setState(() => _create = !_create),
              child: Text(_create ? 'Sign in' : 'Create account'),
            ),
          ]),
        ] else ...[
          Text(user.email ?? user.id, style: TextStyle(color: context.nir.secondaryText)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: FilledButton.icon(
              onPressed: _busy ? null : () => _run(_sync),
              icon: const Icon(Icons.sync_rounded),
              label: Text(_busy ? 'Syncing…' : 'Sync learning data'),
            )),
            IconButton(
              tooltip: 'Sign out',
              onPressed: _busy ? null : () => _run(NirCloudService.instance.signOut),
              icon: const Icon(Icons.logout_rounded),
            ),
          ]),
        ],
        if (_message != null) ...[
          const SizedBox(height: 8),
          Text(_message!, style: TextStyle(fontSize: 12, color: cs.primary)),
        ],
        const SizedBox(height: 4),
        Text('Local storage remains available as a recovery copy.',
            style: TextStyle(fontSize: 11, color: context.nir.secondaryText)),
      ]),
    );
  }
}
