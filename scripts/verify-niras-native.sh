#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
NIRAS="$ROOT/lib/features/niras"
SERVICES="$ROOT/lib/services"

test -f "$NIRAS/niras_screen.dart"
test -f "$NIRAS/niras_builder.dart"
test -f "$NIRAS/niras_models.dart"
test -f "$SERVICES/niras_service.dart"
test -f "$SERVICES/niras_document_service.dart"
test -f "$SERVICES/niras_export_service.dart"

if grep -RniE 'WebView|IFrame|HtmlElementView|NirasEmbeddedWorkspace|url_launcher' "$NIRAS" "$SERVICES/niras_document_service.dart"; then
  echo "NIRAS still contains an embedded-app renderer or external-app launcher." >&2
  exit 1
fi

test ! -e "$NIRAS/niras_embed.dart"
test ! -e "$NIRAS/niras_embed_stub.dart"
test ! -e "$NIRAS/niras_embed_web.dart"
test ! -e "$ROOT/api/niras-proxy.js"
test ! -e "$ROOT/scripts/niras-proxy.test.cjs"

grep -q "bvwudwvikijmzbutpdtw.supabase.co" "$SERVICES/niras_service.dart"
grep -q "openai/gpt-oss-120b" "$SERVICES/niras_service.dart"
grep -q "auth/v1/token?grant_type=password" "$SERVICES/niras_service.dart"
grep -q "auth/v1/token?grant_type=refresh_token" "$SERVICES/niras_service.dart"
grep -q "rest/v1/exams" "$SERVICES/niras_service.dart"
grep -q "api/niras-groq" "$SERVICES/niras_service.dart"

for feature in mcq true_false short_answer fill_blank matching ordering multiple_select; do
  grep -q "'$feature'" "$NIRAS/niras_models.dart"
done

grep -q "generateFromDocument" "$SERVICES/niras_service.dart"
grep -q "extractDocx" "$SERVICES/niras_document_service.dart"
grep -q "extractPdfRange" "$SERVICES/niras_document_service.dart"
grep -q "extractImage" "$SERVICES/niras_document_service.dart"
grep -q "PdfViewer.fromBytes" "$SERVICES/niras_document_service.dart"
grep -q "sharePdf" "$SERVICES/niras_export_service.dart"
grep -q "shareDocx" "$SERVICES/niras_export_service.dart"
grep -q "PdfViewer.fromBytes" "$NIRAS/niras_builder.dart"
if grep -q "PdfPreview" "$NIRAS/niras_builder.dart"; then
  echo "NIRAS preview must use the native Flutter PDF canvas, not the browser PDF preview." >&2
  exit 1
fi
grep -q "niras-groq.js" "$ROOT/vercel.json"
if grep -q '"/niras' "$ROOT/vercel.json"; then
  echo "Legacy NIRAS app routes must not be published." >&2
  exit 1
fi

echo "Native NIRAS parity structure checks passed."
