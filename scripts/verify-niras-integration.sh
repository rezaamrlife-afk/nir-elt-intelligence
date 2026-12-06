#!/usr/bin/env bash
set -euo pipefail

fail() { echo "NIRAS integration check failed: $1" >&2; exit 1; }

grep -Fq "Section.niras => const NirasScreen()" lib/features/shell/home_router.dart || fail "NIRAS route is missing"
grep -Fq "Section.niras => NirModuleId.niras" lib/features/shell/home_router.dart || fail "NIRAS module theme is missing"
grep -Fq "('niras', Icons.quiz_rounded, 'NIRAS')" lib/features/shell/shell_scaffold.dart || fail "NIRAS sidebar entry is missing"
grep -Fq "sectionTitle(labels.coreModules, count: '06')" lib/features/shell/shell_scaffold.dart || fail "Core module count is stale"
grep -Fq "sectionTitle(labels.specializedTools, count: '02')" lib/features/shell/shell_scaffold.dart || fail "Specialized tool count is stale"
grep -Fq "'niras' => app.section == Section.niras" lib/features/modes/modes_screen.dart || fail "Modes grid does not open the dedicated NIRAS module"
grep -Fq "const Set<String> _chatModeIds = {'general', 'sim', 'cefr'};" lib/features/modes/mode_picker.dart || fail "NIRAS is still exposed as a duplicate shared-chat mode"
grep -Fq "https://nir-elt-intelligence.vercel.app/niras/" lib/features/niras/niras_screen.dart || fail "Same-origin NIRAS integration route is missing"
grep -Fq "SizedBox.expand(" lib/features/niras/niras_screen.dart || fail "Original workspace does not fill the module content area"
if grep -Fq "NirModuleHeader" lib/features/niras/niras_screen.dart; then fail "Redundant NIRAS wrapper header changes the original layout"; fi
if grep -Fq "Padding(" lib/features/niras/niras_screen.dart; then fail "Extra wrapper padding changes the original layout"; fi
grep -Fq "HtmlElementView(viewType: _viewType)" lib/features/niras/niras_embed_web.dart || fail "Web embed is missing"
grep -Fq "InAppWebView(" lib/features/niras/niras_embed_stub.dart || fail "NIRAS is not embedded on native platforms"
grep -Fq "nirasDownloadBlob" lib/features/niras/niras_embed_stub.dart || fail "Native Word export bridge is missing"
grep -Fq "onShowFileChooser" lib/features/niras/niras_embed_stub.dart || fail "Native document upload chooser is missing"
grep -Fq "file_picker:" pubspec.yaml || fail "Native document picker dependency is missing"
grep -Fq "onPrintRequest" lib/features/niras/niras_embed_stub.dart || fail "Native print handling is missing"
grep -Fq "niras-intelligence-bootstrap" api/niras-proxy.js || fail "Login-first bootstrap is missing"
grep -Fq "NIRAS_ORIGIN" api/niras-proxy.js || fail "Original NIRAS origin is not pinned in the proxy"
grep -Fq "decodedPath.split('/').some((part) => part === '..')" api/niras-proxy.js || fail "Encoded path traversal protection is missing"
grep -Fq "in_app_webview_flutter:" pubspec.yaml || fail "Native in-app WebView dependency is missing"
grep -Fq "Share.shareXFiles" lib/features/niras/niras_embed_stub.dart || fail "Native Word export sharing is missing"
grep -Fq "onCreateWindow" lib/features/niras/niras_embed_stub.dart || fail "Native print popup handling is missing"
grep -Fq '"/niras/:path*"' vercel.json || fail "NIRAS proxy rewrite is missing"
if grep -Fq "LaunchMode.externalApplication" lib/features/niras/niras_embed_stub.dart; then fail "NIRAS must not launch in an external browser"; fi

echo "NIRAS integration boundaries and original-workspace layout checks passed."
