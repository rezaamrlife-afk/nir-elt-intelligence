import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

class NirasEmbeddedWorkspace extends StatelessWidget {
  const NirasEmbeddedWorkspace({super.key, required this.uri});

  final Uri uri;

  static const String _viewType = 'niras-original-exam-authoring';
  static bool _registered = false;

  void _registerFactory() {
    if (_registered) return;

    final source = uri.toString();
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final frame = html.IFrameElement()
        ..src = source
        ..title = 'Original NIRAS Exam Authoring Workspace'
        ..style.border = '0'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.display = 'block'
        ..allow = 'clipboard-write';
      frame.setAttribute('referrerpolicy', 'strict-origin-when-cross-origin');
      return frame;
    });

    _registered = true;
  }

  @override
  Widget build(BuildContext context) {
    _registerFactory();
    return const HtmlElementView(viewType: _viewType);
  }
}
