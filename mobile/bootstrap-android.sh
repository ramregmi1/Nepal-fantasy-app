#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
command -v flutter >/dev/null || { echo 'Install the Flutter SDK first.' >&2; exit 1; }
# Generate the platform in an isolated directory so authored Dart files aren't overwritten.
if [ ! -d android ]; then
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' EXIT
  flutter create --platforms=android --org com.nepalfantasy --project-name nepal_fantasy "$tmp/nepal_fantasy"
  cp -R "$tmp/nepal_fantasy/android" .
  cp "$tmp/nepal_fantasy/.metadata" .
fi
python3 - <<'PY'
from pathlib import Path
p=Path('android/app/src/main/AndroidManifest.xml')
s=p.read_text()
if 'android.permission.INTERNET' not in s:
    s=s.replace('<application', '<uses-permission android:name="android.permission.INTERNET" />\n    <application', 1)
p.write_text(s)
# Restrict plaintext HTTP to the debug build for local API development.
p=Path('android/app/src/debug/AndroidManifest.xml')
p.parent.mkdir(parents=True,exist_ok=True)
p.write_text('''<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.INTERNET" />
    <application android:usesCleartextTraffic="true" />
</manifest>
''')
# Secure storage must not be restored onto a different installation.
p=Path('android/app/src/main/AndroidManifest.xml')
s=p.read_text()
if 'android:allowBackup' not in s:
    s=s.replace('<application', '<application android:allowBackup="false"',1)
p.write_text(s)
PY
flutter pub get
