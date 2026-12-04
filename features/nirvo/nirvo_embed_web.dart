import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

class NirvoEmbeddedWorkspace extends StatelessWidget {
  const NirvoEmbeddedWorkspace({super.key, required this.uri});

  final Uri uri;

  static const String _viewType = 'nirvo-original-speaking-workspace';
  static bool _registered = false;
  static String? _registeredSource;

  void _registerFactory() {
    final source = uri.toString();
    if (_registered && _registeredSource == source) return;

    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final frame = html.IFrameElement()
        ..src = source
        ..title = 'NIRVO Speaking Intelligence'
        ..style.border = '0'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.display = 'block'
        ..allow = 'microphone; autoplay; clipboard-write; fullscreen'
        ..setAttribute('allowfullscreen', 'true')
        ..setAttribute('referrerpolicy', 'strict-origin-when-cross-origin');
      return frame;
    });

    _registered = true;
    _registeredSource = source;
  }

  @override
  Widget build(BuildContext context) {
    _registerFactory();
    return const SizedBox.expand(
      child: HtmlElementView(viewType: _viewType),
    );
  }
}
