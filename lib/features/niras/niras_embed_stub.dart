import 'dart:convert';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:http/http.dart' as http;
import 'package:share_plus/share_plus.dart';

class NirasEmbeddedWorkspace extends StatefulWidget {
  const NirasEmbeddedWorkspace({super.key, required this.uri});

  final Uri uri;

  @override
  State<NirasEmbeddedWorkspace> createState() => _NirasEmbeddedWorkspaceState();
}

class _NirasEmbeddedWorkspaceState extends State<NirasEmbeddedWorkspace> {
  int _progress = 0;
  int? _popupWindowId;
  bool _loadFailed = false;

  static final InAppWebViewSettings _settings = InAppWebViewSettings(
    javaScriptEnabled: true,
    domStorageEnabled: true,
    databaseEnabled: true,
    supportMultipleWindows: true,
    javaScriptCanOpenWindowsAutomatically: true,
    useOnDownloadStart: true,
    allowFileAccess: true,
    allowContentAccess: true,
    mediaPlaybackRequiresUserGesture: true,
    supportZoom: true,
  );

  static const String _blobDownloadBridge = r"""
(function () {
  if (window.__nirasNativeExportBridgeInstalled) return;
  window.__nirasNativeExportBridgeInstalled = true;
  document.addEventListener('click', function (event) {
    var anchor = event.target && event.target.closest
      ? event.target.closest('a[download]') : null;
    if (!anchor || !anchor.href || !anchor.href.startsWith('blob:')) return;
    event.preventDefault();
    event.stopImmediatePropagation();
    var fileName = anchor.download || 'NIRAS-export.doc';
    fetch(anchor.href).then(function (response) { return response.blob(); })
      .then(function (blob) {
        var reader = new FileReader();
        reader.onload = function () {
          window.flutter_inappwebview.callHandler(
            'nirasDownloadBlob', fileName, reader.result
          );
        };
        reader.readAsDataURL(blob);
      })
      .catch(function (error) {
        console.error('[NIRAS export] Could not prepare the file:', error);
      });
  }, true);
})();
""";

  Future<void> _registerExportBridge(InAppWebViewController controller) async {
    controller.addJavaScriptHandler(
      handlerName: 'nirasDownloadBlob',
      callback: (arguments) async {
        if (arguments.length < 2) return false;
        final fileName = _safeFileName(arguments[0].toString());
        final dataUrl = arguments[1].toString();
        final match = RegExp(
          r'^data:([^;,]+)?(?:;charset=[^;,]+)?;base64,(.+)$',
          dotAll: true,
        ).firstMatch(dataUrl);
        if (match == null) return false;

        final mimeType = match.group(1) ?? 'application/octet-stream';
        final Uint8List bytes;
        try {
          bytes = base64Decode(match.group(2)!);
        } catch (_) {
          return false;
        }
        await _shareExport(bytes, fileName, mimeType);
        return true;
      },
    );
    await controller.evaluateJavascript(source: _blobDownloadBridge);
  }

  String _safeFileName(String value) {
    final cleaned = value.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    if (cleaned.isEmpty) return 'NIRAS-export';
    return cleaned.length > 120 ? cleaned.substring(0, 120) : cleaned;
  }

  Future<void> _shareExport(
    Uint8List bytes,
    String fileName,
    String mimeType,
  ) async {
    if (bytes.isEmpty) return;
    await Share.shareXFiles(
      [XFile.fromData(bytes, name: fileName, mimeType: mimeType)],
      text: 'NIRAS exam export',
    );
  }

  Future<void> _downloadHttpFile(DownloadStartRequest request) async {
    final uri = request.url.uriValue;
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) return;
    try {
      final response = await http.get(uri);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Download failed (${response.statusCode}).');
      }
      final fallbackName = uri.pathSegments.isNotEmpty
          ? uri.pathSegments.last
          : 'NIRAS-export';
      final fileName = _safeFileName(request.suggestedFilename ?? fallbackName);
      await _shareExport(
        response.bodyBytes,
        fileName,
        request.mimeType ?? 'application/octet-stream',
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('NIRAS export could not be opened: $error')),
      );
    }
  }

  Widget _webView({int? windowId}) {
    return InAppWebView(
      windowId: windowId,
      initialUrlRequest: windowId == null
          ? URLRequest(url: WebUri(widget.uri.toString()))
          : null,
      initialSettings: _settings,
      onWebViewCreated: (controller) {
        if (windowId == null) _registerExportBridge(controller);
      },
      onLoadStop: (controller, url) async {
        if (windowId == null) {
          await _registerExportBridge(controller);
          if (mounted) setState(() => _loadFailed = false);
        }
      },
      onProgressChanged: (controller, progress) {
        if (windowId == null && mounted) {
          setState(() => _progress = progress);
        }
      },
      onCreateWindow: (controller, action) async {
        if (mounted) setState(() => _popupWindowId = action.windowId);
        return true;
      },
      onCloseWindow: (controller) {
        if (mounted) setState(() => _popupWindowId = null);
      },
      onDownloadStartRequest: (controller, request) {
        _downloadHttpFile(request);
      },
      onPrintRequest: (controller, url, printJobController) async => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _webView(),
        if (_progress < 100 && !_loadFailed)
          Align(
            alignment: Alignment.topCenter,
            child: LinearProgressIndicator(
              value: _progress == 0 ? null : _progress / 100,
              minHeight: 2,
            ),
          ),
        if (_loadFailed)
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.wifi_off_rounded, size: 36),
                const SizedBox(height: 12),
                const Text('NIRAS could not be loaded.'),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => setState(() {
                    _loadFailed = false;
                    _progress = 0;
                  }),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        if (_popupWindowId != null)
          Positioned.fill(
            child: Material(
              color: Theme.of(context).colorScheme.surface,
              child: Stack(
                children: [
                  Positioned.fill(child: _webView(windowId: _popupWindowId)),
                  SafeArea(
                    child: Align(
                      alignment: Alignment.topRight,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: IconButton.filledTonal(
                          tooltip: 'Close print preview',
                          onPressed: () => setState(() => _popupWindowId = null),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
