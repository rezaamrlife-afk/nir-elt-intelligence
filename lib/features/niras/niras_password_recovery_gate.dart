import 'package:flutter/material.dart';

class NirasPasswordRecoveryGate extends StatefulWidget {
  const NirasPasswordRecoveryGate({super.key, required this.onSubmit, required this.onCompleted, required this.onBack, this.errorMessage});
  final Future<void> Function(String password) onSubmit;
  final VoidCallback onCompleted;
  final VoidCallback onBack;
  final String? errorMessage;
  @override
  State<NirasPasswordRecoveryGate> createState() => _NirasPasswordRecoveryGateState();
}

class _NirasPasswordRecoveryGateState extends State<NirasPasswordRecoveryGate> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _showPassword = false, _busy = false;
  String? _error;
  @override
  void dispose() { _password.dispose(); _confirm.dispose(); super.dispose(); }

  Future<void> _submit() async {
    if (_busy || widget.errorMessage != null) return;
    if (_password.text.length < 8) { setState(() => _error = 'Password must contain at least 8 characters.'); return; }
    if (_password.text != _confirm.text) { setState(() => _error = 'Passwords do not match.'); return; }
    setState(() { _busy = true; _error = null; });
    try { await widget.onSubmit(_password.text); if (mounted) widget.onCompleted(); }
    catch (error) { if (mounted) setState(() => _error = error.toString().replaceFirst('Exception: ', '')); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final linkError = widget.errorMessage;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock_reset_rounded, size: 42, color: colors.primary),
                  const SizedBox(height: 12),
                  Text('Reset NIRAS password', textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  const Text('Choose a new password for your independent NIRAS account.', textAlign: TextAlign.center),
                  if (linkError == null) ...[
                    const SizedBox(height: 22),
                    TextField(controller: _password, obscureText: !_showPassword, textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'New password')),
                    const SizedBox(height: 12),
                    TextField(controller: _confirm, obscureText: !_showPassword, textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submit(), decoration: const InputDecoration(labelText: 'Confirm new password')),
                    Align(alignment: Alignment.centerRight, child: TextButton.icon(
                      onPressed: () => setState(() => _showPassword = !_showPassword),
                      icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                      label: Text(_showPassword ? 'Hide password' : 'Show password'),
                    )),
                  ],
                  if (linkError != null || _error != null)
                    Padding(padding: const EdgeInsets.only(top: 10),
                      child: Text(linkError ?? _error!, textAlign: TextAlign.center, style: TextStyle(color: colors.error))),
                  const SizedBox(height: 16),
                  if (linkError == null) FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Update password'),
                  ),
                  TextButton(onPressed: _busy ? null : widget.onBack, child: const Text('Back to sign in')),
                  const SizedBox(height: 8),
                  Text('This reset only affects your NIRAS account.', textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
