import 'package:flutter/material.dart';

import 'ext.dart';

/// Slim status bars: offline notice and "new version ready" (web only; empty elsewhere).
class SyncBanner extends StatelessWidget {
  const SyncBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      alignment: Alignment.topCenter,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!app.online)
            _Bar(icon: Icons.cloud_off_rounded, text: context.t('offlineBanner')),
          if (app.updateReady)
            _Bar(
              icon: Icons.system_update_alt_rounded,
              text: context.t(app.updateBlocked ? 'updFinish' : 'updReady'),
              action: TextButton(
                onPressed: app.applyUpdateNow,
                child: Text(context.t('updBtn')),
              ),
            ),
        ],
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({required this.icon, required this.text, this.action});
  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.nir.surface,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: context.nir.border)),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: context.cs.primary),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
            if (action != null) action!,
          ],
        ),
      ),
    );
  }
}
