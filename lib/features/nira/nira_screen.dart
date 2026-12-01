import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';

import '../shell/shell_scaffold.dart';

/// Hosts the complete, existing NIRA AI application as an isolated workspace.
/// The original NIRA deployment, authentication, API routes, and saved data
/// remain on their own origin; this integration does not migrate or rewrite them.
class NiraScreen extends StatefulWidget {
  const NiraScreen({super.key});

  @override
  State<NiraScreen> createState() => _NiraScreenState();
}

class _NiraScreenState extends State<NiraScreen> {
  static const String _viewType = 'nir-intelligence-nira-workspace';
  static const String _niraUrl = 'https://nir-academy-ai.vercel.app/';
  static bool _viewFactoryRegistered = false;

  @override
  void initState() {
    super.initState();
    if (!_viewFactoryRegistered) {
      ui_web.platformViewRegistry.registerViewFactory(
        _viewType,
        (int viewId) {
          final frame = html.IFrameElement()
            ..src = _niraUrl
            ..title = 'NIRA AI — Teacher Intelligence Assistant'
            ..style.border = '0'
            ..style.width = '100%'
            ..style.height = '100%'
            ..style.display = 'block'
            ..allow = 'clipboard-read; clipboard-write; fullscreen'
            ..allowFullscreen = true
            ..loading = 'eager';
          return frame;
        },
      );
      _viewFactoryRegistered = true;
    }
  }

  void _openStandalone() {
    html.window.open(_niraUrl, '_blank');
  }

  @override
  Widget build(BuildContext context) {
    return ShellScaffold(
      title: 'NIR Intelligence · NIRA Workspace',
      actions: [
        IconButton(
          tooltip: 'Open NIRA in a new tab',
          onPressed: _openStandalone,
          icon: const Icon(Icons.open_in_new_rounded),
        ),
        const SizedBox(width: 8),
      ],
      body: const SizedBox.expand(
        child: HtmlElementView(viewType: _viewType),
      ),
    );
  }
}
