#!/usr/bin/env bash
set -euo pipefail

test -s lib/features/nirvo/nirvo_screen.dart
test -s lib/features/nirvo/nirvo_embed_web.dart
test -s lib/features/nirvo/nirvo_embed_stub.dart

grep -Fq "nirvo" lib/core/app_state.dart
grep -Fq "Section.nirvo => const NirvoScreen()" lib/features/shell/home_router.dart
grep -Fq "('nirvo', Icons.mic_rounded, 'NIRVO')" lib/features/shell/shell_scaffold.dart
grep -Fq "NirvoService" lib/features/nirvo/nirvo_screen.dart
grep -Fq "NirvoAuthService" lib/features/nirvo/nirvo_screen.dart
grep -Fq "NirvoVoiceService" lib/features/nirvo/nirvo_screen.dart
grep -Fq "Speaking Coach" lib/features/nirvo/nirvo_screen.dart
grep -Fq "Free Conversation" lib/services/nirvo_service.dart
grep -Fq "Roleplay" lib/services/nirvo_service.dart
grep -Fq "Vocabulary Focus" lib/services/nirvo_service.dart
grep -Fq "Weakness Focus" lib/services/nirvo_service.dart
grep -Fq "Start 1-min prep + 2-min talk" lib/features/nirvo/nirvo_screen.dart
grep -Fq "nirvo-nir-academy-ai.vercel.app/api/groq" api/nirvo/groq.js
grep -Fq "nirvo-nir-academy-ai.vercel.app/api/tts" api/nirvo/tts.js
grep -Fq "liixgxwpcxusocpixadt.supabase.co" lib/services/nirvo_auth_service.dart
grep -Fq "from('sessions')" lib/services/nirvo_store.dart
grep -Fq "from('sessions')" lib/services/nirvo_store.dart
! grep -Fq "NirCloudService" lib/features/nirvo/nirvo_screen.dart
! grep -Fq "NirCloudService" lib/services/nirvo_store.dart
! grep -Fq "nir_intelligence_records" lib/services/nirvo_store.dart
grep -Fq "playAudio" lib/services/nirvo_voice_service.dart
node --check api/nirvo/groq.js
node --check api/nirvo/tts.js
! grep -q "niron_api_service.dart" lib/services/nirvo_service.dart
! grep -q "nirvo_embed_" lib/features/nirvo/nirvo_screen.dart

for key in "'nav_nirvo':"; do
  test "$(grep -Fc "$key" lib/core/l10n.dart)" -eq 5
done

grep -Fq "Run NIRVO workspace integration checks" .github/workflows/build.yml
grep -Fq "verify-nirvo-integration.sh" .github/workflows/build.yml
grep -Fq "NIRVO Speaking Intelligence workspace" README.md

echo "NIRVO workspace integration checks passed."
