#!/usr/bin/env bash
set -euo pipefail

MANIFEST="android/app/src/main/AndroidManifest.xml"
test -f "$MANIFEST"

python3 - <<'PY'
from pathlib import Path

path = Path("android/app/src/main/AndroidManifest.xml")
xml = path.read_text(encoding="utf-8")

for permission in ("android.permission.RECORD_AUDIO", "android.permission.INTERNET"):
    if permission not in xml:
        xml = xml.replace(
            "    <application",
            f'    <uses-permission android:name="{permission}" />\n    <application',
            1,
        )

recognition = '        <intent><action android:name="android.speech.RecognitionService" /></intent>'
tts = '        <intent><action android:name="android.intent.action.TTS_SERVICE" /></intent>'
missing = []
if "android.speech.RecognitionService" not in xml:
    missing.append(recognition)
if "android.intent.action.TTS_SERVICE" not in xml:
    missing.append(tts)

if missing:
    if "<queries>" in xml:
        xml = xml.replace("</queries>", "\n".join(missing) + "\n    </queries>", 1)
    else:
        queries = "    <queries>\n" + "\n".join(missing) + "\n    </queries>\n"
        xml = xml.replace("    <application", queries + "    <application", 1)

path.write_text(xml, encoding="utf-8")
PY

grep -Fq 'android.permission.RECORD_AUDIO' "$MANIFEST"
grep -Fq 'android.permission.INTERNET' "$MANIFEST"
grep -Fq 'android.speech.RecognitionService' "$MANIFEST"
grep -Fq 'android.intent.action.TTS_SERVICE' "$MANIFEST"
echo "NIRVE speech and text-to-speech Android manifest permissions configured."
