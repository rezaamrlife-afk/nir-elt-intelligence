#!/usr/bin/env bash
set -euo pipefail

MANIFEST="android/app/src/main/AndroidManifest.xml"
test -f "$MANIFEST"

python3 - <<'PY'
from pathlib import Path
import re

path = Path("android/app/src/main/AndroidManifest.xml")
xml = path.read_text(encoding="utf-8")

if "android.permission.RECORD_AUDIO" not in xml:
    xml = re.sub(
        r"(<manifest\\b[^>]*>)",
        r'\\1\\n    <uses-permission android:name="android.permission.RECORD_AUDIO" />',
        xml,
        count=1,
    )

recognition = '<intent><action android:name="android.speech.RecognitionService" /></intent>'
tts = '<intent><action android:name="android.intent.action.TTS_SERVICE" /></intent>'
if "<queries>" not in xml:
    queries = f"    <queries>\\n      {recognition}\\n      {tts}\\n    </queries>\\n"
    xml = xml.replace("    <application", queries + "    <application", 1)
else:
    if "android.speech.RecognitionService" not in xml:
        xml = xml.replace("</queries>", f"      {recognition}\\n    </queries>", 1)
    if "android.intent.action.TTS_SERVICE" not in xml:
        xml = xml.replace("</queries>", f"      {tts}\\n    </queries>", 1)

path.write_text(xml, encoding="utf-8")
PY

grep -Fq 'android.permission.RECORD_AUDIO' "$MANIFEST"
grep -Fq 'android.speech.RecognitionService' "$MANIFEST"
grep -Fq 'android.intent.action.TTS_SERVICE' "$MANIFEST"
echo "NIRVE speech and text-to-speech Android manifest permissions configured."
