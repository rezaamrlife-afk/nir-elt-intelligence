#!/usr/bin/env bash
set -euo pipefail

fail() {
  echo "NIRON parity check failed: $1" >&2
  exit 1
}

for file in \
  web/niron/index.html \
  web/niron/i18n.js \
  web/niron/manifest.json \
  web/niron/manifest.fa.json \
  web/niron/manifest.tr.json \
  web/niron/sw.js \
  web/niron/icon.svg
do
  [[ -s "$file" ]] || fail "missing integrated source file: $file"
done

grep -q 'NIRONAIService' web/niron/index.html || fail "original NIRON analysis engine is missing"
grep -q 'Learning Lab' web/niron/index.html || fail "Learning Lab is missing"
grep -q 'Dictionary+' web/niron/index.html || fail "Dictionary+ is missing"
grep -q 'Adaptive Coach' web/niron/index.html || fail "Adaptive Coach is missing"
grep -q 'window.NIRON_API_BASE_URL' web/niron/index.html || fail "NIRON API bridge is not configured"
grep -q '/niron/i18n.js' web/niron/index.html || fail "i18n path is not scoped"
grep -q "register('/niron/sw.js'" web/niron/index.html || fail "service-worker path is not scoped"
grep -q '/niron/manifest.fa.json' web/niron/index.html || fail "Persian manifest path is not scoped"
grep -q '/niron/manifest.tr.json' web/niron/index.html || fail "Turkish manifest path is not scoped"

grep -q "niron-intelligence-integrated-" web/niron/sw.js || fail "isolated NIRON cache namespace is missing"
grep -q "url.pathname.startsWith('/niron/')" web/niron/sw.js || fail "service worker is not path-scoped"
if grep -q "keys.filter((k) => k !== CACHE)" web/niron/sw.js; then
  fail "NIRON service worker must not clear other application caches"
fi

grep -q '_vocabularyDrillsPanel' lib/features/niron/niron_screen.dart || fail "native adaptive vocabulary drills are missing"
grep -q '_NironVocabularyGraph' lib/features/niron/niron_screen.dart || fail "native vocabulary graph is missing"
grep -q 'vocabularyMastery' lib/services/niron_learning_engine.dart || fail "native mastery engine is missing"
grep -q 'recordPractice' lib/services/niron_local_store.dart || fail "native learning evidence store is missing"

echo "NIRON original-source and native-parity checks passed."
