#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
command -v flutter >/dev/null || { echo 'Install Flutter 3.29.3 first.' >&2; exit 1; }
# Native sources are versioned. Never regenerate over local Android work.
for path in android/app/build.gradle.kts android/app/src/main/AndroidManifest.xml pubspec.lock; do
  test -s "$path" || { echo "Missing $path. Restore it from the project checkout." >&2; exit 1; }
done
flutter pub get --enforce-lockfile
