#!/usr/bin/env bash
set -euo pipefail

test -s lib/features/nirvo/nirvo_screen.dart
test -s lib/features/nirvo/nirvo_embed_web.dart
test -s lib/features/nirvo/nirvo_embed_stub.dart

grep -Fq "nirvo" lib/core/app_state.dart
grep -Fq "Section.nirvo => const NirvoScreen()" lib/features/shell/home_router.dart
grep -Fq "(Section.nirvo, Icons.record_voice_over_rounded, 'nav_nirvo')" lib/features/shell/shell_scaffold.dart
grep -Fq "https://nirvo-nir-academy-ai.vercel.app/" lib/features/nirvo/nirvo_screen.dart
grep -Fq "microphone; autoplay; clipboard-write; fullscreen" lib/features/nirvo/nirvo_embed_web.dart
grep -Fq "LaunchMode.externalApplication" lib/features/nirvo/nirvo_embed_stub.dart

for key in "'nav_nirvo':"; do
  test "$(grep -Fc "$key" lib/core/l10n.dart)" -eq 5
done

grep -Fq "Run NIRVO workspace integration checks" .github/workflows/build.yml
grep -Fq "verify-nirvo-integration.sh" .github/workflows/build.yml
grep -Fq "NIRVO Speaking Intelligence workspace" README.md

echo "NIRVO workspace integration checks passed."
