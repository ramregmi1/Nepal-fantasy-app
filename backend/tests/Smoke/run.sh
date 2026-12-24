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
# Let the OS select a free loopback port. A bind collision after selection
# fails the readiness check rather than connecting Newman to another server.
port="$(node -e 'const s=require("node:net").createServer();s.on("error",err=>{console.error(err.message);process.exitCode=1});s.listen(0,"127.0.0.1",()=>{console.log(s.address().port);s.close()});')"
export APP_ENV=testing APP_DEBUG=false APP_URL="http://127.0.0.1:$port"
export APP_KEY="$(php -r 'echo "base64:".base64_encode(random_bytes(32));')"
export APP_CONFIG_CACHE="$tmp/config.php"
export DB_CONNECTION=sqlite DB_DATABASE="$tmp/smoke.sqlite" DB_URL=""
export CACHE_STORE=array SESSION_DRIVER=array QUEUE_CONNECTION=sync MAIL_MAILER=array
export GOOGLE_MOBILE_SERVER_CLIENT_ID="" GOOGLE_MOBILE_AUTHORIZED_PARTIES=""
touch "$DB_DATABASE"
php tests/Smoke/seed.php

# Manage the actual PHP server process, not artisan serve's parent process.
# Disallow worker children so cleanup always stops the listening process.
unset PHP_CLI_SERVER_WORKERS
(
  cd public
  exec php -S "127.0.0.1:$port" -t . ../vendor/laravel/framework/src/Illuminate/Foundation/resources/server.php
) >"$tmp/server.log" 2>&1 &
server_pid=$!
ready=false
for _ in $(seq 1 30); do
  if ! kill -0 "$server_pid" 2>/dev/null; then break; fi
  # Only trust readiness after our own server confirms the bind.
  if grep -Fq "Development Server (http://127.0.0.1:$port) started" "$tmp/server.log" &&
    curl --fail --silent --connect-timeout 1 --max-time 2 "$APP_URL/up" >/dev/null &&
    kill -0 "$server_pid" 2>/dev/null; then
    ready=true
    break
  fi
  sleep 1
done
if [ "$ready" != true ]; then
  echo "Disposable API server failed to start." >&2
  tail -n 30 "$tmp/server.log" >&2
  exit 1
fi
# No environment file is exported or uploaded. Newman prints test names/status only.
npm exec --yes --package=newman@6.2.1 -- newman run ../docs/nepal-fantasy.ci.postman_collection.json --environment "$tmp/environment.json" --bail --reporters cli
