# Isolated authentication acceptance (Windows)

Owner approved the visual design, not a merge or overwrite of the existing emulator. This procedure leaves both previous stacks on 8000/8001 alone. It uses a new synthetic database, port 8002, local mail log, and a dedicated Google Play AVD. No real email delivery or production release.

## 1. Prepare the exact tested backend

Open Windows PowerShell in the existing Git clone:

    cd "$env:USERPROFILE\Nepal-fantasy-app"
    git fetch origin
    git worktree add --detach "$env:USERPROFILE\NepalFantasyAuthReview" origin/feature/auth-isolated-acceptance
    cd "$env:USERPROFILE\NepalFantasyAuthReview"
    .\scripts\setup-auth-acceptance.ps1 -SourceEnv "$env:USERPROFILE\NepalFantasySchedule\backend\.env" -ConfirmSynthetic

The setup refuses an existing target folder, Compose project, volume, occupied port and remote Docker endpoint. It copies only four email module files onto the exact backend pin from the successful cross-stack CI (3746ff6). It reads only the public mobile OAuth IDs from the existing env, creates a new env from the template, and does not copy APP_KEY, staff credentials or existing database data. No containers are started by this script. If the source env is elsewhere, select that local file instead. Do not share its contents.

## 2. Start new synthetic stack

Run each command separately, stop at any failure. All compose invocations use the explicit project and file. Do not run the default compose file here.

    cd "$env:USERPROFILE\NepalFantasyAuthBackend"
    $dc = @("-p","nf-auth-acceptance","-f","compose.auth-acceptance.yaml")
    docker compose @dc up -d db redis
    docker compose @dc run --rm app composer install --no-interaction --prefer-dist
    docker compose @dc run --rm app php artisan key:generate
    docker compose @dc run --rm app php artisan migrate
    docker compose @dc up -d app
    docker compose @dc ps

Generate the application key only on this new database/checkout and only once. Seed through the existing guarded wrapper:

    $oldProject = $env:COMPOSE_PROJECT_NAME
    $oldFile = $env:COMPOSE_FILE
    try {
        $env:COMPOSE_PROJECT_NAME = "nf-auth-acceptance"
        $env:COMPOSE_FILE = "$PWD\compose.auth-acceptance.yaml"
        & .\scripts\seed-synthetic-local.ps1
    } finally {
        $env:COMPOSE_PROJECT_NAME = $oldProject
        $env:COMPOSE_FILE = $oldFile
    }

Confirm 36 players, four clubs, two fixtures. For local squad saving only, find the actual synthetic season ID:

    docker compose @dc exec db psql -U postgres -d fantasy -c "SELECT s.id,s.name FROM seasons s JOIN competitions c ON c.id=s.competition_id WHERE s.is_synthetic AND c.is_synthetic;"
    notepad backend\.env

In this NEW env only, set NF_LOCAL_SQUAD_SEASON_ID to the ID shown by the query (not an assumed ID). Leave APP_ENV=local and APP_DEBUG=true for the guarded synthetic pilot. Never enable the test-only flag or edit a deadline.

    docker compose @dc exec app php artisan config:clear
    docker compose @dc restart app
    docker compose @dc exec app php artisan oauth:check --target=mobile
    curl.exe -i -H "Accept: application/json" "http://127.0.0.1:8002/api/v1/competitions"

Expected JSON 401 without authentication. This checks readiness only. No staff grant or staff OAuth setup is required.

## 3. Build, then review before installing

    cd "$env:USERPROFILE\NepalFantasyAuthReview\mobile"
    flutter pub get --enforce-lockfile
    flutter analyze
    flutter test
    $env:GOOGLE_SERVER_CLIENT_ID = Read-Host "Existing Mobile Server Web client ID"
    flutter build apk --debug --dart-define=API_BASE_URL=http://10.0.2.2:8002/api/v1 --dart-define=GOOGLE_SERVER_CLIENT_ID=$env:GOOGLE_SERVER_CLIENT_ID

This builds without installing. For installation, create a **new** Google Play AVD named NepalFantasy_AuthAcceptance in Android Studio, API 35, using the existing local signing certificate. Start only the new AVD and use flutter devices. Check its identity and boot completion:

    $adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
    & $adb devices -l
    $id = Read-Host "New AVD emulator ID"
    & $adb -s $id emu avd name
    & $adb -s $id shell getprop sys.boot_completed
    & $adb -s $id shell pm path com.nepalfantasy.nepal_fantasy

Require the exact new AVD name, boot_completed 1 and no previously installed Nepal Fantasy package. If any check differs, stop. Only after explicit installation approval:

    flutter run --debug -d $id --dart-define=API_BASE_URL=http://10.0.2.2:8002/api/v1 --dart-define=GOOGLE_SERVER_CLIENT_ID=$env:GOOGLE_SERVER_CLIENT_ID

Never use a previously installed AVD or physical phone for this loopback build.

## 4. Acceptance checklist (record PASS/FAIL, no personal data)

- Register with a unique fictional @example.invalid address and a test-only 12+ character password. Check the UI for email verification.
- On the new backend, privately open backend/storage/logs/laravel.log with Notepad. Find the latest email verification code. Do not paste/share any logs or codes; MAIL_MAILER=log does not deliver real emails. Enter the code, then sign in.
- Check wrong password, invalid code, restart/session restore, logout and password recovery. Verify the old password fails after reset and the new one works. Use a different fictional account to confirm squad isolation.
- Open the synthetic season, 36 players, fixtures, create a legal squad, choose captain/vice, save and reopen. If the deadline expired, report locked state; do not reopen it.
- Sign out and try live Google with an approved test account, matching existing Android debug SHA-1 and existing OAuth IDs. Sign in, browse, and sign out. Do not link accounts automatically or change credentials.
- Confirm home, player, team/pitch, fixtures and profile layouts are usable. Capture only screens without emails, tokens, codes or personal data.
- Record date, commit, AVD, and pass/fail for each step. A physical-device/HTTPS check and actual mail transport remain separate gates.

## 5. Pause or recover

Never delete volumes, reset an existing database, or regenerate an existing key. If preparation fails, stop and inspect the new folder; do not rerun the script over it. If backend startup fails, report only the failing command and redacted error; use the explicit compose arguments to inspect the new stack. Pause with:

    cd "$env:USERPROFILE\NepalFantasyAuthBackend"
    docker compose -p nf-auth-acceptance -f compose.auth-acceptance.yaml stop

Resume the prepared stack with up -d; the data and original deadline remain. No merge is authorized by this runbook.
