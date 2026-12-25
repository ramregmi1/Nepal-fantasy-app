#!/usr/bin/env bash
set -euo pipefail
[[ "${CI:-}" == true && "${NF_PHASE4_HTTP_INTEGRATION:-}" == 1 && "${NF_PHASE4_ANDROID_ACCEPTANCE:-}" == 1 && "${DB_DATABASE:-}" == fantasy_integration && "${DB_HOST:-}" == 127.0.0.1 ]] || { echo 'Refusing non-CI acceptance environment.' >&2; exit 1; }
cd "$(dirname "$0")/../.."
export NF_PHASE4_FIXTURE_DIR="$(mktemp -d "$RUNNER_TEMP/nf-android.XXXXXX")"
chmod 700 "$NF_PHASE4_FIXTURE_DIR"
server_pid=''
cleanup() {
  if [[ -n "$server_pid" ]]; then kill "$server_pid" 2>/dev/null || true; fi
  adb -s emulator-5554 reverse --remove tcp:8765 >/dev/null 2>&1 || true
  rm -rf -- "$NF_PHASE4_FIXTURE_DIR"
}
trap cleanup EXIT
php backend/tests/Integration/fixture.php --seed
# The token is generated for this job; keep it in a private defines file, mask
# both raw and Dart's base64 representation, never upload the test APK.
python3 - <<'PY'
import base64, json, os, pathlib
root = pathlib.Path(os.environ['NF_PHASE4_FIXTURE_DIR'])
token = json.loads((root/'fixture.json').read_text())['token']
print('::add-mask::' + token)
print('::add-mask::' + base64.b64encode(('NF_ANDROID_TOKEN=' + token).encode()).decode())
(root/'android-defines.json').write_text(json.dumps({
    'API_BASE_URL': 'http://127.0.0.1:8765/api/v1',
    'PHASE4_API_PREVIEW': 'true',
    'NF_ANDROID_ACCEPTANCE': 'true',
    'NF_ANDROID_TOKEN': token,
}))
(root/'android-defines.json').chmod(0o600)
PY
php -S 127.0.0.1:8765 backend/tests/Integration/router.php >"$NF_PHASE4_FIXTURE_DIR/server.log" 2>&1 &
server_pid=$!
ready=false
for i in {1..30}; do
  code="$(curl -s -o /dev/null -w '%{http_code}' -H 'Accept: application/json' http://127.0.0.1:8765/api/v1/competitions || true)"
  if [[ "$code" == 401 ]]; then ready=true; break; fi
  sleep 1
done
[[ "$ready" == true ]] || { echo 'Disposable API did not return expected 401.' >&2; exit 1; }
adb -s emulator-5554 reverse tcp:8765 tcp:8765
adb -s emulator-5554 shell wm size 1080x2160
adb -s emulator-5554 shell wm density 420
# Only the ephemeral checkout receives the SDK integration_test dependency
# and test target. Production manifests, lockfile and entrypoint are unchanged.
mkdir -p mobile/integration_test
cp tests/android/squad_acceptance_test.dart mobile/integration_test/
python3 - <<'PY'
from pathlib import Path
p = Path('mobile/pubspec.yaml')
s = p.read_text()
assert s.count('dev_dependencies:\n') == 1
p.write_text(s.replace('dev_dependencies:\n', 'dev_dependencies:\n  integration_test:\n    sdk: flutter\n'))
PY
(
  cd mobile
  flutter pub get
  flutter test integration_test/squad_acceptance_test.dart -d emulator-5554 --dart-define-from-file="$NF_PHASE4_FIXTURE_DIR/android-defines.json" --reporter expanded
)
php backend/tests/Integration/fixture.php --verify
