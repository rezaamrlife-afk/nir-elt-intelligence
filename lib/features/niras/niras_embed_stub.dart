import 'dart:convert';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:in_app_webview_flutter/flutter_inappwebview.dart';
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

  static final InAppWebViewSettings _settings = InAppWebViewSettings(
    javaScriptEnabled: true,
    domStorageEnabled: true,
    databaseEnabled: true,
    supportMultipleWindows: true,
    javaScriptCanOpenWindowsAutomatically: true,
    useOnDownloadStart: true,
    useOnShowFileChooser: true,
    allowFileAccess: true,
    allowContentAccess: true,
    mediaPlaybackRequiresUserGesture: true,
    supportZoom: true,
  );

  static const String _blobDownloadBridge = r"""
(function () {
  if (window.__nirasNativeExportBridgeInstalled) return;
  window.__nirasNativeExportBridgeInstalled = true;

  var pendingBlobUrls = new Set();
  var nativeRevokeObjectURL = URL.revokeObjectURL.bind(URL);
  URL.revokeObjectURL = function (url) {
    if (pendingBlobUrls.has(url)) return;
    nativeRevokeObjectURL(url);
  };

  document.addEventListener('click', function (event) {
    var anchor = event.target && event.target.closest
      ? event.target.closest('a[download]') : null;
    if (!anchor || !anchor.href || !anchor.href.startsWith('blob:')) return;

    event.preventDefault();
    event.stopImmediatePropagation();
    var blobUrl = anchor.href;
    var fileName = anchor.download || 'NIRAS-export.doc';
    pendingBlobUrls.add(blobUrl);

    fetch(blobUrl).then(function (response) { return response.blob(); })
      .then(function (blob) {
        return new Promise(function (resolve) {
          var reader = new FileReader();
          reader.onload = function () { resolve(reader.result); };
          reader.onerror = function () { resolve(null); };
          reader.readAsDataURL(blob);
        });
      })
      .then(function (dataUrl) {
        if (!dataUrl) throw new Error('Could not read the exported document.');
        return window.flutter_inappwebview.callHandler(
          'nirasDownloadBlob', fileName, dataUrl
        );
      })
      .catch(function (error) {
        console.error('[NIRAS export] Could not prepare the file:', error);
      })
      .finally(function () {
        pendingBlobUrls.delete(blobUrl);
        nativeRevokeObjectURL(blobUrl);
      });
  }, true);
})();
""";

  void _registerExportHandler(InAppWebViewController controller) {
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
  }

  Future<void> _installExportBridge(InAppWebViewController controller) async {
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

  List<String> _extensionsForAcceptTypes(List<String> acceptTypes) {
    final extensions = <String>{};
    for (final rawType in acceptTypes) {
      for (final item in rawType.split(',')) {
        final value = item.trim().toLowerCase();
        if (value.isEmpty) continue;
        if (value.startsWith('.')) {
          extensions.add(value.substring(1));
        } else if (value == 'image/*') {
          extensions.addAll(['png', 'jpg', 'jpeg', 'webp', 'gif', 'bmp']);
        } else if (value == 'application/pdf') {
          extensions.add('pdf');
        } else if (value == 'application/msword') {
          extensions.add('doc');
        } else if (value ==
            'application/vnd.openxmlformats-officedocument.wordprocessingml.document') {
          extensions.add('docx');
        } else if (value == 'text/plain') {
          extensions.add('txt');
        } else if (value == 'image/png') {
          extensions.add('png');
        } else if (value == 'image/jpeg') {
          extensions.addAll(['jpg', 'jpeg']);
        } else if (value == 'image/webp') {
          extensions.add('webp');
        }
      }
    }
    return extensions.toList()..sort();
  }

  Future<ShowFileChooserResponse?> _showFileChooser(
    ShowFileChooserRequest request,
  ) async {
    try {
      final allowMultiple = request.mode == ShowFileChooserRequestMode.OPEN_MULTIPLE;
      final extensions = _extensionsForAcceptTypes(request.acceptTypes);
      final result = await FilePicker.platform.pickFiles(
        allowMultiple: allowMultiple,
        type: extensions.isEmpty ? FileType.any : FileType.custom,
        allowedExtensions: extensions.isEmpty ? null : extensions,
      );
      if (result == null || result.files.isEmpty) {
        return ShowFileChooserResponse(filePaths: null, handledByClient: true);
      }

      final fileUris = result.files
          .map((file) => file.path)
          .whereType<String>()
          .map((path) {
            final parsed = Uri.tryParse(path);
            return parsed != null && parsed.hasScheme
                ? parsed.toString()
                : Uri.file(path).toString();
          })
          .toList();

      return ShowFileChooserResponse(
        filePaths: fileUris.isEmpty ? null : fileUris,
        handledByClient: true,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not select a NIRAS source file: $error')),
        );
      }
      return ShowFileChooserResponse(filePaths: null, handledByClient: true);
    }
  }

  Future<void> _downloadHttpFile(DownloadStartRequest request) async {
    final uri = Uri.parse(request.url.toString());
    if (uri.scheme != 'https' && uri.scheme != 'http') return;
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
        if (windowId == null) _registerExportHandler(controller);
      },
      onLoadStop: (controller, url) async {
        if (windowId == null) {
          await _installExportBridge(controller);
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
      onShowFileChooser: (controller, request) => _showFileChooser(request),
      onDownloadStartRequest: (controller, request) {
        _downloadHttpFile(request);
      },
      onPrintRequest: (controller, url, _) async => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _webView(),
        if (_progress < 100)
          Align(
            alignment: Alignment.topCenter,
            child: LinearProgressIndicator(
              value: _progress == 0 ? null : _progress / 100,
              minHeight: 2,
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
