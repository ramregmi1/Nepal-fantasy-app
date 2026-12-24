#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
umask 077
tmp="$(mktemp -d "${TMPDIR:-/tmp}/nepal-fantasy-smoke.XXXXXXXX")"
server_pid=""
cleanup() {
  if [ -n "$server_pid" ]; then kill "$server_pid" 2>/dev/null || true; wait "$server_pid" 2>/dev/null || true; fi
  rm -rf "$tmp"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
export NEPAL_FANTASY_SMOKE_DIR="$tmp"
export APP_ENV=testing APP_DEBUG=false APP_URL=http://127.0.0.1:8765
export APP_KEY="$(php -r 'echo "base64:".base64_encode(random_bytes(32));')"
export APP_CONFIG_CACHE="$tmp/config.php"
export DB_CONNECTION=sqlite DB_DATABASE="$tmp/smoke.sqlite" DB_URL=""
export CACHE_STORE=array SESSION_DRIVER=array QUEUE_CONNECTION=sync MAIL_MAILER=array
export GOOGLE_MOBILE_SERVER_CLIENT_ID="" GOOGLE_MOBILE_AUTHORIZED_PARTIES=""
touch "$DB_DATABASE"
php tests/Smoke/seed.php

# Refuse to connect to an existing service on the selected loopback port.
if curl --silent --connect-timeout 1 --max-time 1 "$APP_URL/up" >/dev/null; then
  echo "Port 8765 is already in use; aborting smoke test." >&2
  exit 1
fi
php artisan serve --host=127.0.0.1 --port=8765 --no-reload >"$tmp/server.log" 2>&1 &
server_pid=$!
ready=false
for _ in $(seq 1 30); do
  if ! kill -0 "$server_pid" 2>/dev/null; then break; fi
  if curl --fail --silent --connect-timeout 1 --max-time 2 "$APP_URL/up" >/dev/null; then ready=true; break; fi
  sleep 1
done
if [ "$ready" != true ]; then
  echo "Disposable API server failed to start." >&2
  exit 1
fi
# No environment file is exported or uploaded. Newman prints test names/status only.
npm exec --yes --package=newman@6.2.1 -- newman run ../docs/nepal-fantasy.ci.postman_collection.json --environment "$tmp/environment.json" --bail --reporters cli
