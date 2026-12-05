import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_state.dart';
import '../../core/ext.dart';
import '../../core/l10n.dart';
import '../../core/widgets.dart';
import '../../core/module_login_gate.dart';
import '../../services/nir_cloud_service.dart';
import '../../data/models.dart';
import '../../data/modes.dart';
import '../modes/mode_picker.dart';
import '../shell/shell_scaffold.dart';
import 'sheets.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  final _focus = FocusNode();
  int _lastCount = -1;
  String _savedDraft = '';

  @override
  void initState() {
    super.initState();
    final app = context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
    _savedDraft = app.draftText;
    _ctrl.text = _savedDraft;
    _ctrl.addListener(() {
      if (_ctrl.text != _savedDraft) {
        _savedDraft = _ctrl.text;
        app.saveDraftText(_savedDraft);
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _send(AppState app) {
    final t = _ctrl.text;
    if (t.trim().isEmpty || app.busy) return;
    _ctrl.clear();
    app.send(t);
  }

  void _usePrompt(String p) {
    _ctrl.text = p;
    _ctrl.selection = TextSelection.collapsed(offset: p.length);
    _focus.requestFocus();
  }

  KeyEventResult _onKey(FocusNode n, KeyEvent e, AppState app) {
    final mobile = defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    if (!mobile &&
        e is KeyDownEvent &&
        e.logicalKey == LogicalKeyboardKey.enter &&
        !HardwareKeyboard.instance.isShiftPressed) {
      _send(app);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final chat = app.current;
    final mode = modeById(chat.modeId);

    if (NirCloudService.instance.currentUser == null) {
      return ShellScaffold(
        title: 'General AI · NIR Intelligence',
        body: ModuleLoginGate(
          module: 'NIR Intelligence',
          description: 'Sign in to your NIR Intelligence account before opening General AI and its conversation tools.',
          onSignIn: (email, password) => NirCloudService.instance.signIn(email, password),
          onSignUp: (email, password, name) async {
            await NirCloudService.instance.signUp(email, password, displayName: name);
            if (NirCloudService.instance.currentUser == null) {
              throw Exception('Check your email to confirm your NIR Intelligence account, then sign in.');
            }
          },
          onResetPassword: (email) => NirCloudService.instance.client.auth.resetPasswordForEmail(email),
          onAuthenticated: () { if (mounted) setState(() {}); },
        ),
      );
    }

    final count = chat.messages.length + (app.busy ? 1 : 0);
    if (count != _lastCount) {
      _lastCount = count;
      _scrollToEnd();
    }

    return ShellScaffold(
      titleWidget: _ModeTitle(mode: mode),
      actions: [
        IconButton(
          tooltip: context.t('newChat'),
          icon: const Icon(Icons.edit_square),
          onPressed: () => app.newChat(),
        ),
      ],
      body: Column(
        children: [
          const _ProtoBanner(),
          Expanded(
            child: Centered(
              maxWidth: 820,
              child: chat.messages.isEmpty
                  ? _Welcome(mode: mode, onPrompt: _usePrompt)
                  : ListView.builder(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                      itemCount: count,
                      itemBuilder: (_, i) {
                        if (i >= chat.messages.length) return const _Typing();
                        final m = chat.messages[i];
                        return _FadeIn(
                          key: ValueKey(m.id),
                          child: _MessageView(message: m, mode: mode),
                        );
                      },
                    ),
            ),
          ),
          Centered(maxWidth: 820, child: _composer(context, app, mode)),
        ],
      ),
    );
  }

  Widget _composer(BuildContext context, AppState app, LearningMode mode) {
    final nir = context.nir;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mode.layout == ModeLayout.voice) const VoicePanel(),
          if (mode.layout == ModeLayout.longText)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Icon(Icons.content_paste_rounded, size: 14, color: nir.secondaryText),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(context.t('pasteHint'),
                        style: TextStyle(fontSize: 12, color: nir.secondaryText)),
                  ),
                ],
              ),
            ),
          if (mode.groups.isNotEmpty) _OptionsBar(mode: mode),
          Container(
            decoration: BoxDecoration(
              color: nir.surface,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: nir.border),
              boxShadow: [
                BoxShadow(
                  color: context.cs.primary.withAlpha(22),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            padding: const EdgeInsetsDirectional.only(start: 4, end: 6, top: 4, bottom: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: IconButton(
                    tooltip: context.t('attach'),
                    onPressed: () => showAttachSheet(context),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ),
                Expanded(
                  child: Focus(
                    onKeyEvent: (n, e) => _onKey(n, e, app),
                    child: TextField(
                      controller: _ctrl,
                      focusNode: _focus,
                      minLines: mode.layout == ModeLayout.longText ? 4 : 1,
                      maxLines: 8,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.newline,
                      decoration: InputDecoration(
                        hintText: context.t('askHint'),
                        hintStyle: TextStyle(color: nir.secondaryText),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                      ),
                    ),
                  ),
                ),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _ctrl,
                  builder: (_, v, __) {
                    final has = v.text.trim().isNotEmpty;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: has
                          ? IconButton.filled(
                              onPressed: app.busy ? null : () => _send(app),
                              icon: const Icon(Icons.arrow_upward_rounded),
                            )
                          : IconButton(
                              tooltip: context.t('voiceTitle'),
                              onPressed: () => showVoiceSheet(context),
                              icon: const Icon(Icons.mic_none_rounded),
                            ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------

class _ModeTitle extends StatelessWidget {
  const _ModeTitle({required this.mode});
  final LearningMode mode;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => showModePicker(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ModeAvatar(mode: mode, size: 30),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(mode.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  Text(mode.tagline,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, color: context.nir.secondaryText)),
                ],
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.expand_more_rounded, color: context.nir.secondaryText),
          ],
        ),
      ),
    );
  }
}

class _ProtoBanner extends StatelessWidget {
  const _ProtoBanner();

  @override
  Widget build(BuildContext context) {
    if (context.app.ai.isLive) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      color: context.cs.primary.withAlpha(24),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, size: 14, color: context.cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(context.t('protoBanner'),
                style: TextStyle(fontSize: 12, color: context.cs.primary)),
          ),
        ],
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome({required this.mode, required this.onPrompt});
  final LearningMode mode;
  final void Function(String) onPrompt;

  @override
  Widget build(BuildContext context) {
    final nir = context.nir;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ModeAvatar(mode: mode, size: 60),
              const SizedBox(height: 18),
              Text(
                mode.id == 'general' ? context.t('welcome') : mode.name,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800, letterSpacing: -0.4, height: 1.2),
              ),
              const SizedBox(height: 10),
              Text(
                L.mode(context, mode.id),
                textAlign: TextAlign.center,
                style: TextStyle(color: nir.secondaryText, height: 1.4),
              ),
              const SizedBox(height: 28),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text(context.t('suggested'),
                    style: TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600, color: nir.secondaryText)),
              ),
              const SizedBox(height: 8),
              for (final p in mode.prompts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Material(
                    color: nir.surface,
                    elevation: 0,
                    shadowColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: nir.border),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      hoverColor: context.cs.primary.withAlpha(14),
                      onTap: () => onPrompt(p),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                        child: Row(
                          children: [
                            Expanded(child: Text(p, style: const TextStyle(fontSize: 14.5))),
                            const SizedBox(width: 8),
                            Icon(Icons.north_west_rounded, size: 16, color: nir.secondaryText),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionsBar extends StatelessWidget {
  const _OptionsBar({required this.mode});
  final LearningMode mode;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final nir = context.nir;
    return SizedBox(
      height: 44,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(bottom: 6),
        children: [
          for (final g in mode.groups)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: PopupMenuButton<String>(
                tooltip: g.label,
                onSelected: (v) => app.select(g.label, v),
                itemBuilder: (_) => [
                  for (final c in g.choices) PopupMenuItem(value: c, child: Text(c)),
                ],
                child: Builder(builder: (context) {
                  final sel = app.selections[g.label];
                  final active = sel != null;
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: active ? context.cs.primary : nir.border),
                      color: active ? context.cs.primary.withAlpha(28) : Colors.transparent,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          active ? '${g.label}: $sel' : g.label,
                          style: TextStyle(
                            fontSize: 13,
                            color: active ? context.cs.primary : nir.secondaryText,
                            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                        Icon(Icons.arrow_drop_down_rounded,
                            size: 18, color: active ? context.cs.primary : nir.secondaryText),
                      ],
                    ),
                  );
                }),
              ),
            ),
        ],
      ),
    );
  }
}

class _FadeIn extends StatelessWidget {
  const _FadeIn({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
      builder: (_, v, c) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, 10 * (1 - v)), child: c),
      ),
      child: child,
    );
  }
}

class _MessageView extends StatelessWidget {
  const _MessageView({required this.message, required this.mode});
  final Message message;
  final LearningMode mode;

  @override
  Widget build(BuildContext context) {
    final nir = context.nir;
    final m = message;

    if (m.kind == MsgKind.user) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: context.cs.primary.withAlpha(30),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: context.cs.primary.withAlpha(56)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectableText(m.text, style: const TextStyle(fontSize: 15.5, height: 1.45)),
                  if (m.meta.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(m.meta, style: TextStyle(fontSize: 11.5, color: nir.secondaryText)),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    final isProto = m.kind == MsgKind.prototype;
    final isSample = m.kind == MsgKind.sample;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ModeAvatar(mode: mode, size: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isProto || isSample)
                  Row(
                    children: [
                      _Tag(label: isProto ? context.t('protoTitle') : context.t('sample')),
                    ],
                  ),
                const SizedBox(height: 6),
                if (isProto) ...[
                  Text(context.t('protoBody'),
                      style: TextStyle(fontSize: 14, height: 1.5, color: nir.secondaryText)),
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(color: nir.border),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(context.t('captured'),
                            style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: nir.secondaryText)),
                        const SizedBox(height: 6),
                        SelectableText(m.text, style: const TextStyle(fontSize: 14.5)),
                        if (m.meta.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(m.meta, style: TextStyle(fontSize: 12, color: nir.secondaryText)),
                        ],
                      ],
                    ),
                  ),
                ] else
                  SelectableText(m.text, style: const TextStyle(fontSize: 15.5, height: 1.55)),
                if (isSample) ...[
                  const SizedBox(height: 8),
                  Text(context.t('sampleNote'),
                      style: TextStyle(
                          fontSize: 11.5,
                          fontStyle: FontStyle.italic,
                          color: nir.secondaryText)),
                ],
                if (!isProto)
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: context.t('copy'),
                      iconSize: 18,
                      color: nir.secondaryText,
                      icon: const Icon(Icons.copy_rounded),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: m.text));
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(SnackBar(
                            content: Text(context.t('copied')),
                            duration: const Duration(seconds: 1),
                          ));
                      },
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        border: Border.all(color: context.cs.primary.withAlpha(120)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 11.5, fontWeight: FontWeight.w600, color: context.cs.primary)),
    );
  }
}

class _Typing extends StatefulWidget {
  const _Typing();

  @override
  State<_Typing> createState() => _TypingState();
}

class _TypingState extends State<_Typing> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(44, 8, 0, 8),
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Container(
                margin: const EdgeInsets.only(right: 5),
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: context.nir.secondaryText
                      .withAlpha((60 + 180 * ((_c.value * 3 - i).clamp(0, 1))).round()),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
