import 'package:flutter/material.dart';

class ModuleLoginGate extends StatefulWidget {
  const ModuleLoginGate({
    super.key,
    required this.module,
    required this.description,
    required this.onSignIn,
    required this.onSignUp,
    required this.onResetPassword,
    this.onAuthenticated,
    this.requirePasswordConfirmation = false,
  });

  final String module;
  final String description;
  final Future<void> Function(String email, String password) onSignIn;
  final Future<void> Function(String email, String password, String name) onSignUp;
  final Future<void> Function(String email) onResetPassword;
  final VoidCallback? onAuthenticated;
  final bool requirePasswordConfirmation;

  @override
  State<ModuleLoginGate> createState() => _ModuleLoginGateState();
}

class _ModuleLoginGateState extends State<ModuleLoginGate> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  final _name = TextEditingController();
  bool _create = false, _reset = false, _busy = false, _showPassword = false;
  String? _error, _message;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (_create && widget.requirePasswordConfirmation && _password.text != _confirmPassword.text) {
      setState(() { _error = 'Passwords do not match.'; _message = null; });
      return;
    }
    setState(() { _busy = true; _error = null; _message = null; });
    try {
      if (_reset) {
        await widget.onResetPassword(_email.text.trim());
        if (mounted) setState(() => _message = 'Password reset instructions have been sent if the account exists.');
      } else if (_create) {
        await widget.onSignUp(_email.text.trim(), _password.text, _name.text.trim());
        widget.onAuthenticated?.call();
      } else {
        await widget.onSignIn(_email.text.trim(), _password.text);
        widget.onAuthenticated?.call();
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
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
                  Icon(Icons.lock_outline_rounded, size: 42, color: cs.primary),
                  const SizedBox(height: 12),
                  Text(widget.module, textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(widget.description, textAlign: TextAlign.center),
                  const SizedBox(height: 22),
                  if (_create && !_reset)
                    TextField(controller: _name, textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: 'Full name')),
                  TextField(controller: _email, keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'Email')),
                  if (!_reset) ...[
                    const SizedBox(height: 12),
                    TextField(controller: _password, obscureText: !_showPassword,
                      textInputAction: widget.requirePasswordConfirmation && _create ? TextInputAction.next : TextInputAction.done,
                      onSubmitted: (_) { if (!widget.requirePasswordConfirmation || !_create) _submit(); },
                      decoration: InputDecoration(labelText: 'Password', suffixIcon: IconButton(
                        tooltip: _showPassword ? 'Hide password' : 'Show password',
                        onPressed: () => setState(() => _showPassword = !_showPassword),
                        icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                      ))),
                    if (_create && widget.requirePasswordConfirmation) ...[
                      const SizedBox(height: 12),
                      TextField(controller: _confirmPassword, obscureText: !_showPassword,
                        textInputAction: TextInputAction.done, onSubmitted: (_) => _submit(),
                        decoration: const InputDecoration(labelText: 'Confirm password')),
                    ],
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(_reset ? 'Send reset link' : _create ? 'Create account' : 'Sign in'),
                  ),
                  if (!_reset)
                    TextButton(onPressed: _busy ? null : () => setState(() { _create = !_create; _error = null; }),
                      child: Text(_create ? 'I already have an account' : 'Create account')),
                  TextButton(onPressed: _busy ? null : () => setState(() { _reset = !_reset; _create = false; _error = null; }),
                    child: Text(_reset ? 'Back to sign in' : 'Forgot password?')),
                  if (_error != null) Padding(padding: const EdgeInsets.only(top: 8),
                    child: Text(_error!, textAlign: TextAlign.center, style: TextStyle(color: cs.error))),
                  if (_message != null) Padding(padding: const EdgeInsets.only(top: 8),
                    child: Text(_message!, textAlign: TextAlign.center, style: TextStyle(color: cs.primary))),
                  const SizedBox(height: 8),
                  Text('This account and session are independent of other NIR modules.',
                    textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
