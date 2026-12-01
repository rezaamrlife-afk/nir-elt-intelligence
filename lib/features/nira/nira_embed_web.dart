import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

class NiraEmbeddedWorkspace extends StatelessWidget {
  const NiraEmbeddedWorkspace({super.key, required this.uri});

  final Uri uri;

  static final String _viewType =
      'nira-original-workspace-${uriHostKey}';

  static String get uriHostKey => 'nir-academy-ai';

  static bool _registered = false;

  static void _registerFactory() {
    if (_registered) return;
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final frame = html.IFrameElement()
        ..src = 'https://nir-academy-ai.vercel.app/'
        ..title = 'Original NIRA AI Teacher Assistant'
        ..style.border = '0'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.display = 'block'
        ..allow = 'clipboard-write'
        ..referrerPolicy = 'no-referrer';
      return frame;
    });
    _registered = true;
  }

  @override
  Widget build(BuildContext context) {
    _registerFactory();
    return const HtmlElementView(viewType: 'nira-original-workspace-nir-academy-ai');
  }
}
