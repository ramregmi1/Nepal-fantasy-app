# Phase 3 — Google OAuth setup (local development first)

Owner decisions, 24 Dec 2026: start locally; create a new Google Cloud project; approve Android application ID `com.nepalfantasy.nepal_fantasy`. This guide does not claim live sign-in or cloud setup has occurred. The repository is public. Keep secrets, test-user addresses, bearer tokens, signing material and downloaded credentials out of Git, PRs, screenshots and shared chats.

## 1. Create the Google Cloud project

- Sign in at [Google Cloud Console](https://console.cloud.google.com/projectcreate) with the owner account. Create a project named **Nepal Fantasy**; let Google assign a unique project ID.
- Open **Google Auth Platform → Branding**; select Get started if necessary. Set the app name to Nepal Fantasy, select an owner-controlled support email, and enter the owner contact email privately.
- Choose External for use with consumer Google accounts. Keep the project in testing while developing. In Audience, add approved test accounts when required. Google may exempt apps using only basic identity scopes from specific test-user restrictions, but the backend staff allowlist is still required.
- Request only basic identity scopes (openid, email, profile); no Gmail, Drive or other unrelated access is needed. Do not publish the consent screen simply to make local testing work.

## 2. Register three OAuth clients in the same project

Under Google Auth Platform → Clients → Create client:

| Name (suggested) | Application type | Required configuration |
| --- | --- | --- |
| Nepal Fantasy Staff Local | Web application | Authorized redirect URI: `http://localhost:8000/auth/google/callback` |
| Nepal Fantasy Mobile Server | Web application | No JavaScript origins or redirect URIs required for the mobile ID-token audience |
| Nepal Fantasy Android Debug | Android | Package `com.nepalfantasy.nepal_fantasy`, SHA-1 of the actual debug signing certificate |

Use the staff web client for Socialite, not the Android ID or mobile server client. Google requires an exact redirect URI match, including the host, port, scheme and path. Keep the browser at localhost rather than switching to 127.0.0.1.

For the Android client, Account 2 should generate/build the debug app on the machine that will actually sign/run it, then obtain its SHA-1 from the signing report. On Windows PowerShell, from mobile/android (after bootstrap/build generated the Gradle wrapper):

    .\gradlew.bat signingReport

Alternatively, after Android Studio creates the debug keystore:

    keytool -list -v -keystore "$env:USERPROFILE\.android\debug.keystore" -alias androiddebugkey -storepass android -keypass android

Only the public certificate fingerprint is needed, never the keystore or its private signing key. Each different debug, release or Play signing certificate needs a separately registered Android client. Do not register an unrelated CI machine's fingerprint instead of the running app's.

## 3. Start the backend and configure values privately

From the repository root, follow the README's Docker Compose setup. In PowerShell copy the template only if the file does not exist:

    if (!(Test-Path backend/.env)) { Copy-Item backend/.env.example backend/.env }
    docker compose up -d db redis
    docker compose run --rm app composer install

Generate APP_KEY once for a new environment (do not replace an existing environment's key):

    docker compose run --rm app php artisan key:generate
    docker compose run --rm app php artisan migrate
    npm ci --prefix backend
    npm run build --prefix backend
    docker compose up -d app

Edit only backend/.env on your own machine. Replace the angle-bracket placeholders there, not in the repository. Use the staff web client's actual client secret locally.

    APP_ENV=local
    APP_URL=http://localhost:8000
    GOOGLE_CLIENT_ID=<staff web OAuth client ID>
    GOOGLE_CLIENT_SECRET=<staff web OAuth client secret>
    GOOGLE_MOBILE_SERVER_CLIENT_ID=<mobile server web OAuth client ID>
    GOOGLE_MOBILE_AUTHORIZED_PARTIES=<Android debug OAuth client ID>

Additional trusted Android OAuth client IDs can be comma-separated. The verifier accepts the mobile web audience and, if the token includes azp, only the audience itself or a listed trusted party. The mobile server web secret is not needed by the Android client or ID-token verifier. Never use Google client secrets in Flutter.

    docker compose exec app php artisan config:clear
    docker compose exec app php artisan staff:grant you@example.invalid admin

Replace the example address only in your local terminal with the approved Google account. Review the confirmation before granting. No staff access is granted by the mobile token flow.

    docker compose exec app php artisan oauth:check
    docker compose exec app php artisan oauth:check --target=staff
    docker compose exec app php artisan oauth:check --target=mobile

The command checks effective configuration, loopback/HTTPS URL rules, staff redirect and existence of an admin grant, client ID syntax, app key presence and (for staging) debug and secure cookie settings. It is read-only, does not contact Google, and does not print credential values, tokens or staff emails. An exit code of 0 only means these checks passed; Google Cloud settings, network reachability, actual credentials and live user login still require testing.

For staging later, use a dedicated HTTPS origin, separate staging credentials, APP_ENV=staging, APP_DEBUG=false and SESSION_SECURE_COOKIE=true. Set the exact HTTPS callback on Google's staff client, refresh Laravel config and run oauth:check --staging. The local Docker service must not be publicly exposed.

## 4. Live tests

### Staff (Account 1)

1. Visit http://localhost:8000 in your browser and sign into the approved Google account. Expect redirection to /admin. An unapproved verified account must be denied by the backend (403), even if Google permits consent.
2. Confirm the expected staff role and sign out. Reopen /admin and confirm the login screen returns.
3. Record pass/fail, date, commit and error category only; do not record emails, authorization codes, access tokens or screenshots containing credentials.

### Android emulator (Account 2)

Use the Web **mobile server** client ID (public identifier) in the existing Flutter build, plus the local emulator endpoint. The Android debug signing fingerprint must match the Android OAuth client in Google Cloud.

    flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1 --dart-define=GOOGLE_SERVER_CLIENT_ID=<mobile server web OAuth client ID>

Run from mobile/ with an Android emulator. For a physical phone use approved HTTPS staging, not a publicly tunneled development server or unencrypted LAN URL. Local emulator sign-in cannot meet the physical-device acceptance gate.

Sign in, select a synthetic or approved competition/season, browse players, perform independent logout on two installations and verify that authorization is revoked on the logged-out installation only. The live Postman collection in docs/nepal-fantasy.postman_collection.json uses a privately supplied valid Google ID token. Never export the Postman environment or log bearer/ID tokens. The CI-only collection uses synthetic tokens and cannot verify real Google OAuth.

## 5. Common failures

| Symptom | Check |
| --- | --- |
| redirect_uri_mismatch | Staff client, exact listed localhost callback, APP_URL and cached config |
| Google account denied / app not accessible | Google audience, testing status and applicable test users |
| Android sign-in developer error | Registered Android package and actual signing SHA-1; use the Web mobile server ID in Dart |
| Backend 503 | Missing mobile server audience or unavailable Google public keys; check config and backend connectivity |
| Backend 401 | Audience, issuer, expiry, signature or authorized party mismatch; do not disable verification |
| Staff 403 | Verified Google email, local staff grant, no conflicting subject/email account |

Official Google references: [OAuth consent setup](https://developers.google.com/workspace/guides/configure-oauth-consent), [create credentials](https://developers.google.com/workspace/guides/create-credentials), [staff web OAuth redirect rules](https://developers.google.com/identity/protocols/oauth2/web-server), [Android backend ID token verification](https://developers.google.com/identity/sign-in/android/backend-auth), [Android client setup guide](https://codelabs.developers.google.com/sign-in-with-google-android).

Phase 3 remains HOLD until live staff/physical Android evidence, approved competition data, and business approvals are complete.
