import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../core/module_login_gate.dart';
import '../../core/nir_module_header.dart';
import '../../services/niras_service.dart';
import '../../services/niras_export_service.dart';
import 'niras_models.dart';
import 'niras_auth_validation.dart';
import 'niras_password_recovery_gate.dart';
import 'niras_builder.dart';
import '../shell/shell_scaffold.dart';

class NirasScreen extends StatefulWidget {
  const NirasScreen({super.key});
  @override State<NirasScreen> createState() => _NirasScreenState();
}

class _NirasScreenState extends State<NirasScreen> {
  final api = NirasService.instance;
  bool _loading = true, _busy = false;
  String? _error;
  List<Map<String, dynamic>> _rows = [];
  Map<String, dynamic>? _profile;
  NirasExam? _editing;
  int _totalExports = 0;

  @override
  void initState() { super.initState(); _initialize(); }

  Future<void> _initialize() async {
    try {
      await api.initialize();
      if (api.isSignedIn) await _loadDashboard();
    } catch (e) { _error = _message(e); }
    finally { if (mounted) setState(() => _loading = false); }
  }

  Future<void> _loadDashboard() async {
    if (!api.isSignedIn) return;
    setState(() { _busy = true; _error = null; });
    try {
      final results = await Future.wait([api.getExams(), api.getProfile()]);
      final rows = results[0] as List<Map<String, dynamic>>;
      final profile = results[1] as Map<String, dynamic>?;
      if (!mounted) return;
      setState(() {
        _rows = rows;
        _profile = profile;
        _totalExports = rows.fold<int>(0, (sum, row) =>
          sum + (int.tryParse((row['export_count'] ?? 0).toString()) ?? 0));
      });
    } catch (e) { if (mounted) setState(() => _error = _message(e)); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  String _message(Object error) => error.toString().replaceFirst('Exception: ', '');

  Future<void> _signOut() async {
    try {
      await api.signOut();
      if (mounted) setState(() { _rows = []; _profile = null; _editing = null; });
    } catch (e) { if (mounted) _showMessage(_message(e), error: true); }
  }

  void _newExam() => setState(() => _editing = NirasExam.blank());

  Future<void> _openExam(String id) async {
    setState(() { _busy = true; _error = null; });
    try {
      final row = await api.getExam(id);
      if (mounted) setState(() => _editing = NirasExam.fromRow(row));
    } catch (e) { if (mounted) _showMessage(_message(e), error: true); }
    finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _saveExam(NirasExam exam) async {
    try {
      if (exam.id == null || exam.id!.isEmpty) {
        final row = await api.createExam(exam);
        exam.id = row['id']?.toString();
        exam.createdAt = DateTime.tryParse((row['created_at'] ?? '').toString());
        exam.updatedAt = DateTime.tryParse((row['updated_at'] ?? '').toString());
      } else {
        await api.updateExam(exam);
      }
      exam.updatedAt = DateTime.now();
    } catch (e) {
      if (mounted) _showMessage('Save failed: ${_message(e)}', error: true);
      rethrow;
    }
  }

  Future<void> _deleteExam(Map<String, dynamic> row) async {
    final id = row['id']?.toString();
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete exam?'),
        content: Text('Delete "${row['title'] ?? 'Untitled Exam'}"? This cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton.tonal(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await api.deleteExam(id);
      await _loadDashboard();
      if (mounted) _showMessage('Exam deleted');
    } catch (e) { if (mounted) _showMessage(_message(e), error: true); }
  }

  Future<void> _profileDialog() async {
    final name = TextEditingController(text: (_profile?['full_name'] ?? '').toString());
    final password = TextEditingController();
    final confirm = TextEditingController();
    String? avatar = await api.getAvatar();
    bool showPassword = false, saving = false;
    String? status;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(builder: (context, setDialog) {
        Future<void> chooseAvatar() async {
          final result = await FilePicker.platform.pickFiles(type: FileType.image, withData: true);
          if (result != null && result.files.isNotEmpty && result.files.first.bytes != null) {
            final file = result!.files.first;
            final mime = file.extension?.toLowerCase() == 'png' ? 'image/png' : 'image/jpeg';
            setDialog(() => avatar = 'data:$mime;base64,${base64Encode(file.bytes!)}');
          }
        }
        Future<void> save() async {
          if (password.text.isNotEmpty && password.text.length < 8) {
            setDialog(() => status = 'Password must contain at least 8 characters.'); return;
          }
          if (password.text != confirm.text) {
            setDialog(() => status = 'Password confirmation does not match.'); return;
          }
          setDialog(() { saving = true; status = null; });
          try {
            if (name.text.trim().isNotEmpty) await api.updateProfileName(name.text.trim());
            if (password.text.isNotEmpty) await api.updatePassword(password.text);
            if (avatar != null) await api.saveAvatar(avatar!);
            await _loadDashboard();
            if (dialogContext.mounted) Navigator.pop(dialogContext);
            _showMessage('Profile updated');
          } catch (e) {
            setDialog(() => status = _message(e));
          } finally {
            if (dialogContext.mounted) setDialog(() => saving = false);
          }
        }
        return AlertDialog(
          title: const Text('NIRAS profile'),
          content: SizedBox(width: 420, child: SingleChildScrollView(child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(radius: 34,
                backgroundImage: avatar == null ? null : MemoryImage(base64Decode(avatar!.split(',').last)),
                child: avatar == null ? const Icon(Icons.person_outline, size: 30) : null),
              TextButton.icon(onPressed: saving ? null : chooseAvatar,
                icon: const Icon(Icons.image_outlined), label: const Text('Change avatar')),
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Full name')),
              const SizedBox(height: 12),
              TextField(controller: password, obscureText: !showPassword,
                decoration: InputDecoration(labelText: 'New password (optional)',
                  suffixIcon: IconButton(onPressed: () => setDialog(() => showPassword = !showPassword),
                    icon: Icon(showPassword ? Icons.visibility_off : Icons.visibility)))),
              const SizedBox(height: 12),
              TextField(controller: confirm, obscureText: !showPassword,
                decoration: const InputDecoration(labelText: 'Confirm new password')),
              if (status != null) Padding(padding: const EdgeInsets.only(top: 12),
                child: Text(status!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
            ],
          ))),
          actions: [
            TextButton(onPressed: saving ? null : () => Navigator.pop(dialogContext), child: const Text('Cancel')),
            FilledButton(onPressed: saving ? null : save,
              child: saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Text('Save')),
          ],
        );
      }),
    );
    name.dispose(); password.dispose(); confirm.dispose();
  }

  Future<void> _exportExam(Map<String, dynamic> row) async {
    try {
      final full = await api.getExam(row['id'].toString());
      final exam = NirasExam.fromRow(full);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Export exam'),
          content: const Text('Choose the file format and whether to include the teacher answer key.'),
          actions: [
            TextButton(onPressed: () async { Navigator.pop(context); await _shareExam(exam, teacher: false, word: false); }, child: const Text('Student PDF')),
            TextButton(onPressed: () async { Navigator.pop(context); await _shareExam(exam, teacher: true, word: false); }, child: const Text('Teacher PDF')),
            TextButton(onPressed: () async { Navigator.pop(context); await _shareExam(exam, teacher: false, word: true); }, child: const Text('Student Word')),
            FilledButton(onPressed: () async { Navigator.pop(context); await _shareExam(exam, teacher: true, word: true); }, child: const Text('Teacher Word')),
          ],
        ),
      );
    } catch (e) { if (mounted) _showMessage(_message(e), error: true); }
  }

  Future<void> _shareExam(NirasExam exam, {required bool teacher, required bool word}) async {
    try {
      if (word) {
        await const NirasExportService().shareDocx(exam, teacher: teacher);
      } else {
        await const NirasExportService().sharePdf(exam, teacher: teacher);
      }
      if (exam.id != null) {
        await api.incrementExportCount(exam.id!, exam.exportCount);
        exam.exportCount++;
        await _loadDashboard();
      }
    } catch (e) { if (mounted) _showMessage('Export failed: ${_message(e)}', error: true); }
  }

  void _showMessage(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor: error ? Theme.of(context).colorScheme.error : null,
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: 'NIRAS',
      actions: _editing == null && api.isSignedIn ? [
        IconButton(tooltip: 'Profile', onPressed: _profileDialog, icon: const Icon(Icons.account_circle_outlined)),
        IconButton(tooltip: 'Sign out', onPressed: _signOut, icon: const Icon(Icons.logout_rounded)),
      ] : const [],
      body: _loading ? const Center(child: CircularProgressIndicator())
        : api.isPasswordRecoveryPending ? NirasPasswordRecoveryGate(
            errorMessage: api.passwordRecoveryError,
            onSubmit: api.completePasswordRecovery,
            onCompleted: () {
              if (mounted) {
                setState(() {});
                _showMessage('Password updated. Please sign in with your new password.');
              }
            },
            onBack: () {
              api.cancelPasswordRecovery();
              if (mounted) setState(() {});
            },
          )
        : !api.isSignedIn ? ModuleLoginGate(
            module: 'NIRAS',
            description: 'Create and manage academic exams with AI-powered authoring tools. Your NIRAS account and exam library remain independent.',
            requirePasswordConfirmation: true,
            onSignIn: (email, password) async {
              final error = NirasAuthValidation.email(email) ?? NirasAuthValidation.signInPassword(password);
              if (error != null) throw Exception(error);
              await api.signIn(email, password);
              await _loadDashboard();
              if (mounted) setState(() {});
            },
            onSignUp: (email, password, name) async {
              final error = NirasAuthValidation.email(email) ??
                  NirasAuthValidation.fullName(name) ??
                  NirasAuthValidation.newPassword(password);
              if (error != null) throw Exception(error);
              await api.signUp(email, password, name);
              if (!api.isSignedIn) throw Exception('Check your email for the account confirmation link, then sign in.');
              await _loadDashboard();
              if (mounted) setState(() {});
            },
            onResetPassword: (email) async {
              final error = NirasAuthValidation.email(email);
              if (error != null) throw Exception(error);
              await api.sendPasswordReset(email);
            },
            onAuthenticated: () { if (mounted) setState(() {}); },
          )
        : _editing != null ? NirasBuilder(
            key: ValueKey(_editing!.id ?? 'new-niras-exam'),
            exam: _editing!,
            onBack: () async { setState(() => _editing = null); await _loadDashboard(); },
            onSave: _saveExam,
            onExport: (exam) => _shareExam(exam, teacher: true, word: false),
          ) : _dashboard(),
    );
  }

  Widget _dashboard() {
    final theme = Theme.of(context);
    final name = (_profile?['full_name'] ?? api.email ?? 'NIRAS user').toString();
    final questionCount = _rows.fold<int>(0, (sum, row) {
      try { return sum + NirasExam.fromRow(row).questionCount; } catch (_) { return sum; }
    });
    return RefreshIndicator(
      onRefresh: _loadDashboard,
      child: ListView(padding: const EdgeInsets.all(20), children: [
        NirModuleHeader(
          title: 'NIRAS',
          subtitle: 'AI-Powered Exam Authoring & Assessment Design',
          icon: Icons.quiz_rounded,
          statusLabel: 'NATIVE WORKSPACE',
          statusDetail: 'Signed in as $name',
          actions: [
            FilledButton.icon(onPressed: _newExam, icon: const Icon(Icons.add_rounded), label: const Text('New exam')),
          ],
        ),
        const SizedBox(height: 18),
        LayoutBuilder(builder: (context, constraints) {
          final width = constraints.maxWidth < 650 ? constraints.maxWidth : (constraints.maxWidth - 24) / 3;
          return Wrap(spacing: 12, runSpacing: 12, children: [
            _statCard('Exams', _rows.length.toString(), Icons.library_books_outlined, width),
            _statCard('Questions', questionCount.toString(), Icons.quiz_outlined, width),
            _statCard('Exports', _totalExports.toString(), Icons.file_download_outlined, width),
          ]);
        }),
        const SizedBox(height: 22),
        Row(children: [
          Expanded(child: Text('Exam library', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800))),
          if (_busy) const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
          IconButton(tooltip: 'Refresh', onPressed: _loadDashboard, icon: const Icon(Icons.refresh_rounded)),
        ]),
        if (_error != null) Padding(padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(_error!, style: TextStyle(color: theme.colorScheme.error))),
        if (!_busy && _rows.isEmpty) _emptyState(),
        for (final row in _rows) _examCard(row),
        const SizedBox(height: 28),
      ]),
    );
  }

  Widget _statCard(String title, String value, IconData icon, double width) => SizedBox(
    width: width, child: Card(child: Padding(padding: const EdgeInsets.all(16),
      child: Row(children: [
        CircleAvatar(child: Icon(icon)), const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          Text(title, style: Theme.of(context).textTheme.bodySmall),
        ])),
      ]))),
  );

  Widget _emptyState() => Card(child: Padding(padding: const EdgeInsets.all(28),
    child: Column(children: [
      const Icon(Icons.post_add_rounded, size: 44), const SizedBox(height: 10),
      Text('No exams yet', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 6),
      const Text('Create your first exam. Everything is block-based and fully flexible.', textAlign: TextAlign.center),
      const SizedBox(height: 14),
      FilledButton.icon(onPressed: _newExam, icon: const Icon(Icons.add), label: const Text('Create first exam')),
    ])));

  Widget _examCard(Map<String, dynamic> row) {
    final title = (row['title'] ?? 'Untitled Exam').toString();
    final subject = (row['subject'] ?? '').toString();
    final level = (row['level'] ?? '').toString();
    final updated = DateTime.tryParse((row['updated_at'] ?? '').toString());
    final exports = int.tryParse((row['export_count'] ?? 0).toString()) ?? 0;
    return Card(margin: const EdgeInsets.only(bottom: 10),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          const CircleAvatar(child: Icon(Icons.description_outlined)), const SizedBox(width: 12),
          Expanded(child: InkWell(onTap: () => _openExam(row['id'].toString()),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 5),
              Wrap(spacing: 6, runSpacing: 4, children: [
                if (subject.isNotEmpty) _metaChip(subject),
                if (level.isNotEmpty) _metaChip(level),
                if (updated != null) _metaChip('Updated ${MaterialLocalizations.of(context).formatShortDate(updated.toLocal())}'),
                if (exports > 0) _metaChip('$exports exports'),
              ]),
            ]))),
          PopupMenuButton<String>(
            tooltip: 'Exam actions',
            onSelected: (value) {
              if (value == 'edit') _openExam(row['id'].toString());
              if (value == 'export') _exportExam(row);
              if (value == 'delete') _deleteExam(row);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'edit', child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Edit'))),
              PopupMenuItem(value: 'export', child: ListTile(leading: Icon(Icons.file_download_outlined), title: Text('Export'))),
              PopupMenuItem(value: 'delete', child: ListTile(leading: Icon(Icons.delete_outline), title: Text('Delete'))),
            ],
          ),
        ]),
      ),
    );
  }

  Widget _metaChip(String text) => Chip(label: Text(text, style: const TextStyle(fontSize: 11)),
    visualDensity: VisualDensity.compact, padding: EdgeInsets.zero, side: BorderSide.none);
}
