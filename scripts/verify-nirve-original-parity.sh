#!/usr/bin/env bash
set -euo pipefail
HTML="web/nirve/index.html"
test -s "$HTML"
test "$(wc -c < "$HTML")" -gt 2000000
for feature in "Weakness Memory" "Band Prediction" "BAND TREND" "TOEFL Academic Discussion" "IELTS GT Task 1" "Writing DNA" "Evolution Simulator" "Critical Thinking Coach" "My Writing Archive" "Read aloud" "Dictate" "id=\"examTimer\""; do
  grep -Fq "$feature" "$HTML" || { echo "Missing original NIRVE feature: $feature" >&2; exit 1; }
done
grep -Fq "const GROQ_URL   = '/nirve-api/analyze';" "$HTML"
grep -Fq "navigator.serviceWorker.register('/nirve/sw.js')" "$HTML"
! grep -Fq "navigator.serviceWorker.register('/sw.js')" "$HTML"
grep -Fq '"scope": "/nirve/"' web/nirve/manifest.json
grep -Fq "nirve-intelligence-v2" web/nirve/sw.js
! grep -Fq "keys.filter(k => k !== CACHE)" web/nirve/sw.js
grep -Fq "cp -R web/nirve/. build/web/nirve/" scripts/vercel-build.sh
grep -Fq "cp -R web/nirve/. build/web/nirve/" .github/workflows/build.yml
# Verify that the native Flutter workspace also exposes the core original writing tools.
for feature in "Band Prediction" "BAND TREND" "Progress Validation" "Next Practice"; do
  grep -Fq "$feature" lib/features/nirve/nirve_screen.dart || { echo "Missing native NIRVE feature: $feature" >&2; exit 1; }
done
for feature in "Smart Writing Tools" "Dictate" "Read aloud"; do
  grep -Fq "$feature" lib/features/nirve/nirve_voice_tools.dart || { echo "Missing native NIRVE voice feature: $feature" >&2; exit 1; }
done
grep -Fq "NirveVoiceTools(controller" lib/features/nirve/nirve_screen.dart
grep -Fq "speech_to_text" pubspec.yaml
grep -Fq "flutter_tts" pubspec.yaml
grep -Fq "NirveBandProgress.fromRows" lib/features/nirve/nirve_screen.dart
test -s lib/features/nirve/nirve_voice_tools.dart
test -s lib/features/nirve/nirve_progress.dart
test -s test/nirve_progress_test.dart
echo "NIRVE original-source packaging and isolation checks passed."
