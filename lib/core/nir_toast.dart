import 'package:flutter/material.dart';

enum NirToastType { success, info, warning, error }

/// One shared, lightweight feedback surface for every Flutter module.
class NirToast {
  NirToast._();

  static String? _lastMessage;
  static DateTime? _lastShownAt;

  static void success(BuildContext context, String message) =>
      show(context, message, type: NirToastType.success);

  static void info(BuildContext context, String message) =>
      show(context, message, type: NirToastType.info);

  static void warning(BuildContext context, String message) =>
      show(context, message, type: NirToastType.warning);

  static void error(BuildContext context, String message) =>
      show(context, message, type: NirToastType.error);

  static void show(
    BuildContext context,
    String message, {
    NirToastType type = NirToastType.info,
  }) {
    final text = message.trim();
    if (text.isEmpty) return;

    final now = DateTime.now();
    if (_lastMessage == text &&
        _lastShownAt != null &&
        now.difference(_lastShownAt!) < const Duration(milliseconds: 1400)) {
      return;
    }
    _lastMessage = text;
    _lastShownAt = now;

    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;

    final scheme = Theme.of(context).colorScheme;
    final (icon, accent, duration) = switch (type) {
      NirToastType.success => (
          Icons.check_circle_outline_rounded,
          const Color(0xFF2E9B68),
          const Duration(seconds: 2),
        ),
      NirToastType.info => (
          Icons.info_outline_rounded,
          scheme.primary,
          const Duration(milliseconds: 2400),
        ),
      NirToastType.warning => (
          Icons.warning_amber_rounded,
          const Color(0xFFD69A32),
          const Duration(seconds: 3),
        ),
      NirToastType.error => (
          Icons.error_outline_rounded,
          scheme.error,
          const Duration(seconds: 4),
        ),
    };

    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          duration: duration,
          elevation: 8,
          backgroundColor: scheme.surfaceContainerHigh,
          margin: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: scheme.outlineVariant.withAlpha(150)),
          ),
          content: Row(
            children: [
              Icon(icon, color: accent, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 13,
                    height: 1.35,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
  }
}
