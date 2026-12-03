#!/usr/bin/env bash
set -euo pipefail

flutter pub get
flutter build web --release --base-href / --dart-define=NIRON_API_BASE_URL="${NIRON_API_BASE_URL:-}"

# Package the original NIRVE app as an isolated static sub-application.
mkdir -p build/web/nirve
cp -R web/nirve/. build/web/nirve/

# Package the original NIRON app as an isolated static sub-application.
mkdir -p build/web/niron
cp -R web/niron/. build/web/niron/

# Vercel supplies a unique deployment ID. Keep a commit-based fallback for manual builds.
BUILD_ID="${VERCEL_DEPLOYMENT_ID:-${VERCEL_GIT_COMMIT_SHA:-local-build}}"
printf '{"build":"%s"}\n' "$BUILD_ID" > build/web/build-info.json

if ! grep -q '__BUILD_ID__' build/web/index.html; then
  echo "Expected __BUILD_ID__ placeholder was not found in build/web/index.html" >&2
  exit 1
fi
sed -i "s/__BUILD_ID__/$BUILD_ID/g" build/web/index.html
