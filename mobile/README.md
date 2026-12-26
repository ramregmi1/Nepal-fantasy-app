# Nepal Fantasy · Phase 3 Android on Windows

Use Windows PowerShell 5.1 or PowerShell 7 on the same Windows PC as Android Studio. The owner reports Android Studio installed, a debug certificate generated and three OAuth clients registered. Keep the existing registrations and keystore. The approved package is `com.nepalfantasy.nepal_fantasy`. Account 1 manages Laravel.

## 1. Install the pinned tools

1. Install [Git for Windows](https://git-scm.com/download/win) and a 64-bit JDK 17. Use the [Flutter SDK archive](https://docs.flutter.dev/install/archive) to download **Windows x64 stable 3.29.3**. Extract so that `C:\src\flutter\bin\flutter.bat` exists. Dart 3.7.2 is bundled. Avoid paths with spaces for Flutter and the checkout. Do not run flutter upgrade.
2. In Windows user environment variables set JAVA_HOME to the JDK directory. Add `%JAVA_HOME%\bin` and `C:\src\flutter\bin` to Path. Enable Developer Mode in Windows settings for plugin symlinks. Reopen PowerShell and check the selected executables.

```powershell
git --version
Get-Command flutter
flutter --version
java -version
flutter config --jdk-dir "$env:JAVA_HOME"
```

3. In Android Studio open **Tools → SDK Manager** (or **More Actions → SDK Manager** on the welcome screen). Note the Android SDK Location. Install Android 15 SDK Platform **API 35**. Under SDK Tools enable Show Package Details and install Platform-Tools, Command-line Tools (latest), Android Emulator, Build-Tools **35.0.0** and NDK (Side by side) **27.0.12077973**. Apply changes.
4. Set ANDROID_HOME to the SDK location. These commands use the default path for this session. Substitute your actual location if different. Run the license command and review the prompts. Confirm Android toolchain in doctor is healthy. A missing Visual Studio desktop workload does not prevent an Android build.

```powershell
$env:ANDROID_HOME = "$env:LOCALAPPDATA\Android\Sdk"
$env:Path = "$env:ANDROID_HOME\platform-tools;$env:ANDROID_HOME\emulator;$env:Path"
flutter config --android-sdk "$env:ANDROID_HOME"
flutter doctor --android-licenses
flutter doctor -v
```

## 2. Check out and prepare mobile

Use a clean clone for these commands. For an existing checkout inspect git status first and preserve local changes. After the PR merges, use develop. Do not regenerate the project with flutter create. The Android directory and pubspec.lock are tracked.

```powershell
git clone https://github.com/ramregmi1/Nepal-fantasy-app.git
Set-Location Nepal-fantasy-app
git switch feature/phase3-mobile-local-readiness
Set-Location mobile
.\windows-ready.ps1 -Mode Setup
```

If script execution is blocked, review the script and use a permitted PowerShell session under your workstation policy. No administrator rights or permanent policy change are required by this script. Use `-SdkRoot 'D:\Android\Sdk'` for a custom SDK. Keep Flutter configured to the same location.

| Mode | What it checks or does |
| --- | --- |
| Setup | Checks Flutter 3.29.3, SDK files and package ID. Runs doctor, locked dependency resolution, analysis and tests. Works before Laravel or OAuth is ready. |
| Build | After Setup, builds a debug APK with the local emulator URL and Web ID. No running API or emulator required. |
| Check (default) | Validates ID syntax, selects a booted emulator, checks Play services and expects JSON 401 from the protected host endpoint. No login or tokens are sent. |
| Run | Repeats Check and starts Flutter debug on the selected emulator with both build defines. |

## 3. Use the existing OAuth clients

| Google Cloud registration | Use |
| --- | --- |
| Mobile Server **Web** | Use this public ID for Flutter GOOGLE_SERVER_CLIENT_ID and Laravel GOOGLE_MOBILE_SERVER_CLIENT_ID. GoogleSignIn receives it as serverClientId. |
| Android debug | Match the exact package and local debug SHA-1. Coordinate GOOGLE_MOBILE_AUTHORIZED_PARTIES with Account 1. |
| Staff Web | Staff portal only. Never supply this client or its secret to Flutter. |

Use the Mobile Server Web **ID only**. The prompt below avoids putting a literal ID in command history. The value is embedded in the debug app and is not a secret. Never paste a client secret, ID token, access token, key or OAuth JSON. Do not commit build output. Changing a build define requires stopping the app and rebuilding.

```powershell
$env:GOOGLE_SERVER_CLIENT_ID = Read-Host 'Mobile Server Web client ID'
.\windows-ready.ps1 -Mode Build
Push-Location android
.\gradlew.bat :app:signingReport
Pop-Location
```

The APK is at `build\app\outputs\flutter-apk\app-debug.apk`. Compare the **app debug** variant SHA-1 with the existing Android client. A CI build can have a different certificate. Do not delete or replace the local keystore. Ask Account 1 to run the [OAuth configuration check](../docs/PHASE3-GOOGLE-OAUTH-SETUP.md) and confirm the same Mobile Server Web ID. ID syntax cannot distinguish the three client types.

## 4. Start a Google Play emulator

Enable hardware virtualization in BIOS/UEFI and Windows Hypervisor Platform in Windows Features if required, then restart. In Android Studio Device Manager choose Create Virtual Device, a Pixel phone and an API 35 **Google Play** image matching the host architecture (normally x86_64). Download it, finish and start the AVD. Wait for the home screen, confirm internet access and sign into Play with an approved test account. Check the OAuth consent test-user list if the app is in testing.

```powershell
flutter emulators
flutter devices
& "$env:ANDROID_HOME\platform-tools\adb.exe" devices
```

## 5. Connect to Account 1's Laravel API

Have Account 1 serve this repository's Phase 3 API at `127.0.0.1:8000` on the Windows host. With Docker Desktop or WSL confirm the port is published to Windows loopback. The emulator uses `http://10.0.2.2:8000/api/v1` because localhost inside Android points to Android itself. Do not expose the local server to the LAN.

```powershell
curl.exe -i -H "Accept: application/json" http://127.0.0.1:8000/api/v1/competitions
.\windows-ready.ps1 -Mode Check
.\windows-ready.ps1 -Mode Run
```

Expect **401 with JSON** before login. Check verifies the Windows host only. Run exercises the emulator path. With multiple emulators append `-EmulatorId emulator-5554` using the actual ID. If needed, the equivalent manual launch after Setup is

```powershell
flutter run --debug -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1 "--dart-define=GOOGLE_SERVER_CLIENT_ID=$env:GOOGLE_SERVER_CLIENT_ID"
```

Cancel the chooser once and retry. Sign in, select a season, verify the NPT deadline, search and filter players, restart to check session restoration, then sign out. Only approved roster data can establish the live browsing result. Remove the session variable when finished with `Remove-Item Env:GOOGLE_SERVER_CLIENT_ID`.

| Symptom | Next check |
| --- | --- |
| Host timeout, HTML or 404 | Confirm port 8000 serves the correct Laravel project and /api/v1 routes. Do not treat a web login page as API readiness. |
| Host succeeds but Android cannot connect | Use the Android Studio emulator, debug build, 10.0.2.2 and the same host port. Check local proxy and firewall rules. |
| Google developer error or no ID token | Recheck local SHA-1, package, Play services, test user and Mobile Server Web ID. Rebuild after changes. |
| POST /auth/google returns 401 or 503 | Coordinate audience, authorized parties, clock, Google key access and server configuration with Account 1. Never post raw tokens. |

## Behavior and limitations

- Sign in, pick a season, see upcoming gameweek and first three fixtures with an option to show the full schedule, search/filter/paginate players.
- Only the device UUID and Sanctum token are persisted using flutter_secure_storage. Logout first revokes the current server token; if the server is unreachable, it shows retry instead of claiming success. Expired sessions clear local credentials.
- The backend uses Google's signed ID token, strict audience and issuer validation, Google public keys over HTTPS, expiry and verified email. Current JWT keys are cached for five minutes; an unrecognized key fails closed until the cache refreshes.
- No squad building, scoring, transfers, points or offline mode yet. No price unit or form score is invented. Form is null on the API until scoring exists.
- Native platform generation, Flutter analysis, widget tests, Android build, Google sign-in and the physical device flow MUST be run and recorded before gate approval.

## Physical Android verification record

Use the same commit tested in CI. Confirm the package ID and signing fingerprint with the owner first. Run the configured build against approved HTTPS staging with a test account. Record the commit, Android version, build type and outcomes in the PR. Keep credentials, device identifiers and personal information out of the record.

On the workstation connected to the phone, enable USB debugging for the test and approve that workstation. From mobile/ run the following with the selected phone ID, approved HTTPS staging API URL ending in /api/v1 and Web client ID supplied locally. Do not use the emulator HTTP URL on a physical device.

    flutter devices
    $env:PHONE_ID = Read-Host "Physical device ID"
    $env:STAGING_API_URL = Read-Host "Approved HTTPS staging URL ending in /api/v1"
    $env:GOOGLE_SERVER_CLIENT_ID = Read-Host "Mobile Server Web client ID"
    flutter run -d "$env:PHONE_ID" "--dart-define=API_BASE_URL=$env:STAGING_API_URL" "--dart-define=GOOGLE_SERVER_CLIENT_ID=$env:GOOGLE_SERVER_CLIENT_ID"

1. Cancel the Google chooser and verify that sign-in remains usable. Sign in, restart the app and verify that the session restores.
2. Pick a competition and season. Check the deadline and fixture kickoff against staging in Nepal time, including a phone set to another time zone.
3. With more than three fixtures, open View all under Upcoming fixtures, check the fourth fixture and press Android Back to return Home. Test Clear search while typing and Reset filters after a search with no matches. Search for a known player, change position, clear search and load the next page. Under a simulated network interruption, retry the next page and confirm existing players remain visible.
4. Change seasons while a search is pending. Verify old results never appear. Test an empty result and a season without an upcoming deadline.
5. Sign in on a second installation. Sign out on the first, restart and verify the second can still refresh. With a test session revoked by an authorized operator, refresh and verify a return to sign-in.

## Account 2 verification handoff

- PASS on Linux with Flutter 3.29.3 / Dart 3.7.2 — `flutter analyze --no-pub` reported no issues. `flutter test --no-pub --reporter expanded --dart-define=GOOGLE_SERVER_CLIENT_ID=000000000000-synthetic.apps.googleusercontent.com` passed 19 tests. The synthetic define verified the GoogleSignIn serverClientId property without contacting Google.
- PASS in simulation — PowerShell 7.4.19 on Linux exercised Setup, Check, Build and Run with stub Flutter/ADB tools, a simulated SDK directory and a temporary HTTP responder. Check rejected an invalid ID and HTTP 404 and accepted JSON 401. The harness verified the emulator target and build arguments. This is not a native Windows or APK test.
- The Cloud workspace had no Android SDK or phone. Its existing port 8000 service returned 404 for the protected endpoint. This says nothing about the owner's Windows backend. See [Phase checks](https://github.com/ramregmi1/Nepal-fantasy-app/actions/workflows/ci.yml) for hosted debug APK results on the matching commit.
- Pending on Windows — run Setup, Build, Check and Run. Verify actual Google login and browsing, then complete the physical device checklist. OAuth registration is owner-reported. Live authentication and the Phase 3 gate remain unverified.

## PR #6 review follow-up — 24 Dec 2026

Single-account workflow (owner decision). Three review findings addressed on feature/phase3-mobile-review-fixes: keep the auth exchange guard until the underlying HTTP response settles after a UI timeout, claim the sign-in operation before secure-storage restoration, and parse/validate the protected host's JSON 401 body. Regression cases added for delayed response, overlapping restore retry and malformed/non-object/empty JSON. The client-side exchange guard covers an outstanding response in the running app; transport loss or app termination can still leave an ambiguous server outcome (server-side idempotency would be a separate API change). No backend or squad changes. Flutter and PowerShell are unavailable in this workspace, so execution is pending hosted CI / local Windows Setup; do not claim passes until results arrive. Previous PR head 7851075 passed CI but is not evidence for these changes. Owner reported successful emulator host response and authenticated empty browse screen; populated data, live staff sign-in, physical Android/staging and approved real roster remain open. PR #6 and PR #8 were merged while these fixes were prepared. Review follow-up CI before merging, then test the synthetic import.

Run `.\test\windows-host-api-test.ps1` from mobile/ to verify response validation without contacting Laravel (also runs in Setup).

## Account 2 · Phase 3 UI review

Branch `feature/phase3-mobile-ui-redesign` targets `develop`. Keep the API and existing authentication exchange intact. Drafts #25 and #26 overlap the Flutter entry point and depend on later-phase work. Coordinate those changes separately before integration.

![Sign-in, Home, Players and Fixtures using synthetic data](previews/overview.png)

[Original sign-in](previews/before-login.png) · [Original Home](previews/before-home.png) · [All renders](previews/)

The old scroll placed player search after the schedule. I reviewed public store screenshots for [Premier League](https://play.google.com/store/apps/details?id=com.pl.premierleague) and [UEFA Gaming](https://play.google.com/store/apps/details?id=com.uefa.eurofantasy) for player discovery and numeric hierarchy, plus [FotMob](https://play.google.com/store/apps/details?id=com.mobilefootie.wc2010) and [OneFootball](https://play.google.com/store/apps/details?id=de.motain.iliga) for fixture grouping and compact dark lists.

- UI-1 establishes the dark theme, bundled Manrope and Noto Sans Devanagari fonts (OFL files in assets), original stadium illustration, shirt and club initials. Colours help distinguish positions and clubs. The initials are generated locally.
- UI-2 covers restoration, Google sign-in, progress and errors. The [Google mark](https://developers.google.com/identity/images/g-logo.png) is used only for sign-in.
- UI-3 adds persistent tab navigation, a season sheet, deadline countdown and previews. Pull down to refresh. The app requests the current week on resume and when a future deadline passes.
- UI-4 provides searchable, paginated Players with read-only detail sheets, plus the complete Fixtures list grouped by Nepal date. Prices are API strings.
- UI-5 covers Profile, sign-out confirmation, accessibility and regression checks. Profile uses the current in-memory Google account when available. Restored sessions can show a neutral Google label. Android supplies the installed version through MainActivity.

### Evidence and follow-up

Flutter 3.29.3 on Linux passed 31 tests, including 320×700 at 150% text, 360×800, 390×844, 412×915, landscape and tablet checks. PowerShell 7 passed 10 host API validation cases. The screenshots are actual Flutter widget renders with fictional HTTP responses at 390×844 logical pixels and 2× capture. The sample banner is test-only. The splash has no data. The widget host lacks Android package metadata. To refresh the individual after images from mobile with the pinned Flutter SDK on PATH, set FLUTTER_ROOT to its root and run the following commands.

```sh
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub
flutter test --no-pub test/render_ui.dart
montage previews/{login,home,players,fixtures}.png -tile 4x1 -geometry 360x+5+5 -background '#22344a' previews/overview.png
```

The local Linux runner has no Android SDK. Check the PR mobile job for the debug build. On a signed Android device follow the checklist above, verify the version on Profile, cancel and confirm sign-out, and check accessibility with TalkBack. Live OAuth, staging, performance and physical Android acceptance remain open.

## UI V2 · Account 2 handoff

Branch `feature/phase3-mobile-ui-v2` targets develop. The other account integrated #26 and #28 into the separate #25 branch. Coordinate before combining changes to the Flutter entry point, API and navigation. This branch uses the current develop API only.

### Windows emulator timeout

From mobile in Windows PowerShell with the saved Mobile Server Web client ID, an online Google Play emulator and Laravel on host loopback, run

```powershell
flutter pub get --enforce-lockfile
.\windows-ready.ps1 -Mode Run -EmulatorId emulator-5556 -ReversePort
```

Use the ID in `flutter devices` if it changes. The optional switch checks the unauthenticated host endpoint for JSON 401 and maps device TCP 8000 to Windows TCP 8000 via adb. Existing identical routes are reused. Conflicting routes fail without replacement. Run again after an emulator restart. Without the switch, Run keeps the 10.0.2.2 route. Host checks cannot prove authenticated requests from Android.

### Changes and checks

- UI-6 retries transient GET timeouts, HTTP client failures and 502/503/504 once after 350 ms. Each attempt has a 15 s timeout. A Retry-After header prevents the immediate status retry. Auth requests keep their existing policy. Current matching results remain in memory during refresh and are labeled on failure. A cold start still needs network access.
- UI-7 updates typography, navigation and button contrast. UI-8 includes Home shortcuts, countdown and a [season without a future deadline](previews/no-deadline.png). UI-9 updates dated fixtures, crests and position-coded player cards. UI-10 adds session-only compact cards in Profile, loading placeholders and [timeout recovery](previews/error.png).
- Linux verification passed all 36 Flutter tests, the standalone screenshot run and PowerShell 7 host checks with mocked adb mapping. See Actions for Windows and Android builds. Screenshots are Flutter test renders with synthetic responses. Live Windows forwarding, phone testing and OAuth remain unverified here.
- Verify on device by choosing the synthetic test season and opening Players. A season with no future deadline can still show players. Disconnect the test network during refresh and check that loaded results remain, then reconnect and tap Retry. No database changes required.

### Team layout

[Pitch](previews/pitch.png) · [List](previews/team-list.png) · [Empty pitch](previews/pitch-empty.png)

Choose a season, then tap Team. Tap a position to fetch registered players for that position. Tap a shirt to replace or remove the player or assign a starter as captain or vice-captain. List shows full names. The 4-4-2 view uses the approved 15 slots and shows spend against the pilot budget. Shirts are illustrative. An opponent abbreviation and H/A appear for a matching scheduled club, otherwise the card shows price or injury status. The draft remains in memory per season until logout or app restart. It does not validate or submit a lineup, activate chips or implement transfers. The develop contract explicitly disables squad saving.

The pitch screenshot is populated through all 15 slot pickers using synthetic data. Run the same render test as above. Use the Team tab to verify the mobile picker on the owner's authenticated emulator.


## Phase 3 premium redesign — mobile-only

Based on develop at `deaf0b6` (merged UI V2). Retain earlier contributions, local fonts and Google mark. This branch deliberately does not import the stacked Phase 4–5 integration or fixture backend PR. The default signed-in journey has Home, Players, Fixtures and Profile. The existing memory-only Team prototype remains in the repository and isolated test harness; it is not a Phase 3 destination. No squad or transfer requests are added.

### Interface research (25 Dec 2026)

- [Official Fantasy Premier League](https://www.premierleague.com/en/news/4680259/whats-new-in-202627-fantasy-more-ways-to-view-your-squad/): compact navigation and position-focused browsing; adapt only patterns, not branding, assets or visual layout.
- [UEFA Champions League Fantasy](https://www.uefa.com/uefachampionsleague/news/0290-1bb85d3f4b26-91a2ce134d9a-1000--champions-league-fantasy-football-seven-things-you-might-not/): matchday context and deadline clarity.
- [FotMob official publisher listing](https://play.google.com/store/apps/details?id=com.mobilefootie.wc2010): score/fixture scanability and competition context, without invented results.
- [OneFootball official publisher listing](https://play.google.com/store/apps/details?id=de.motain.iliga): mobile-first football browsing and concise club labels.
- [Team11 Nepal official guide](https://team11nepal.com/how): match-first entry and local relevance; no contest, payment or wagering features adopted.

Use Nepal Fantasy’s own navy/crimson/mint identity, locally licensed Manrope and Devanagari fonts, fictional shirt/crest treatments and original Himalayan stadium drawing. No external platform artwork or proprietary interface reproductions.

### Visual review and test

Official visual references reviewed: FPL feature graphic, [UEFA Gaming store screenshots](https://play.google.com/store/apps/details?id=com.uefa.eurofantasy), FotMob and OneFootball store screenshots, and Team11's match selection graphic. The initial hosted render (475e56d) was visually inspected across all 12 screens. The follow-up improves the synthetic label, compact fixture initials, full-width loading placeholder and sign-in artwork proportions. No reference artwork included.

[First successful Phase checks run](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51807311620): Flutter analysis, Flutter tests, debug APK, Windows readiness, and both disposable backend suites passed on 475e56d. The follow-up is subject to fresh CI.

From mobile with Flutter 3.29.3:
```sh
flutter pub get
flutter analyze
flutter test
flutter test test/premium_render_test.dart
```

The premium render test captures actual Flutter widget output at 390×844 into `build/premium-previews/` using mock HTTP and a test-only synthetic label. CI logs include chunked PNG data for review without changing shared workflow files. The previous standalone renderer and Team regression remain available. Automated tests are not live device/OAuth acceptance.

Phase 3 API remains limited to existing competitions, current-gameweek and player data with existing sign-in/logout. A null current week is not a historical fixture feed: display the honest empty schedule while player browsing remains usable. Independent historical fixtures require separate backend integration and approval. Prices, player status, deadlines and matches are server supplied; there are no fabricated live points, rank, scores, odds or ownership figures.

No database migration, backend edit, credential change, merge, deployment or emulator install is performed. Owner must approve before installing or replacing their existing APK.

### Verified final render evidence

Runtime commit `92f43ec` passed [Phase checks](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51807943149): Flutter analysis (no issues), Flutter widget suite, debug APK, PostgreSQL and SQLite suites, and Windows readiness. This evidence-only commit adds the PNGs captured by `test/premium_render_test.dart`; no Dart changes follow the verified revision. All 12 images were visually inspected at 390×844. **All content in these screenshots is fictional/synthetic**, including the sample account, football names and dates; the test-only header may not appear in every captured frame. These are actual Flutter widget renders, not mockups or live device/OAuth acceptance. The previous V2 renders remain in `previews/` for comparison.

- [splash (synthetic preview)](previews/premium-synthetic/splash.png)
- [sign-in (synthetic preview)](previews/premium-synthetic/sign-in.png)
- [season-picker (synthetic preview)](previews/premium-synthetic/season-picker.png)
- [home (synthetic preview)](previews/premium-synthetic/home.png)
- [players (synthetic preview)](previews/premium-synthetic/players.png)
- [player-detail (synthetic preview)](previews/premium-synthetic/player-detail.png)
- [fixtures (synthetic preview)](previews/premium-synthetic/fixtures.png)
- [profile (synthetic preview)](previews/premium-synthetic/profile.png)
- [no-deadline (synthetic preview)](previews/premium-synthetic/no-deadline.png)
- [empty-players (synthetic preview)](previews/premium-synthetic/empty-players.png)
- [loading (synthetic preview)](previews/premium-synthetic/loading.png)
- [connection-error (synthetic preview)](previews/premium-synthetic/connection-error.png)

Open Phase 3 acceptance gates: live Google sign-in, real Android device usability, and independent schedule API integration when separately approved. No app was installed.

## Isolated premium Phase 4 preview

A separate draft checkpoint builds on this UI and reuses the existing Phase 4B mock rules. See [setup, test cases and guardrails](docs/phase4-premium/README.md). It is debug-only, not linked from the ordinary Phase 3 app, never sends API requests and does not enable squad persistence. Local installation requires explicit owner approval and a separate emulator.


### Premium visual refinement (draft)

See [visual refinement](docs/visual-refinement/README.md). The normal app keeps Phase 3 sign-in + read-only directory; the squad/market preview remains a separate debug-only entrypoint, no real writes. Do not install its APK over the ordinary app.

## Check the local authentication backend

The email/password flow requires the isolated authentication backend from
`docs/AUTH-LOCAL-ACCEPTANCE.md` on port 8002. The existing port 8000 backend
may support Google and football browsing but lacks `POST /api/v1/auth/login`.
From Windows PowerShell 5.1, run `./check-local-auth.ps1 -Port 8002` in `mobile/`
before building. The script sends only an empty validation request and reports
whether football and email routes are available. It does not test a real login.
Use `--dart-define=API_BASE_URL=http://10.0.2.2:8002/api/v1` for that isolated
backend. Email accounts must first complete registration and verification; a
Google account does not acquire a password from Google sign-in. A placeholder
or sample password cannot authenticate. If the script fails, follow the isolated
stack runbook and do not change the existing port 8000 stack or database.
