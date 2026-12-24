# Nepal Fantasy — Phase 3 handoff

## Source of truth

The GitHub repository [ramregmi1/Nepal-fantasy-app](https://github.com/ramregmi1/Nepal-fantasy-app) is the shared source of truth; the owner approved public development. The original Phase 3 checkpoint was published to main at commit 9d31cb217c3334421a4647c9cf558ad220141c3b. Both feature branches were created from develop.

- Backend/security branch: feature/phase3-backend-verification (PR #1 merged); follow-up feature/phase3-api-smoke (PR #2 merged); current feature/phase3-google-oauth-setup
- Flutter/UI branch: feature/phase3-flutter-verification (PR #3 merged into develop)
- Integration branch: develop; main retains the reviewed baseline.
- Branch protection is not configured: collaborators must avoid direct main/develop pushes and review pull requests.

## Implemented source

- backend/routes/api.php: six API endpoint declarations; api/v1 JSON exception rendering.
- backend/app/Modules/Auth/GoogleIdTokenVerifier.php: Google JWT signature via pinned firebase/php-jwt and HTTPS JWKS; issuer, audience, expiry, issued-at, subject, authorized parties and verified email checks.
- MobileAuthController and RequireMobileToken: Google subject account lookup, one Sanctum mobile token per installation, 30-day expiry, current-token logout (no staff web-session replacement).
- MobileFootballController and SquadValidator: competitions/seasons, upcoming gameweek in UTC and Nepal time, fixture info, filtered/paginated season players, explicit null form, structural squad checks, 503 for all otherwise valid submissions.
- mobile/: Flutter code, secure storage, Google sign-in, selection and browsing. Android scaffold and pubspec.lock are tracked; bootstrap enforces the lockfile without overwriting authored Dart.
- docs/openapi.yaml and Postman collection: unchanged team API contract and manual smoke checks.
- backend/tests/Feature/MobileApiTest.php and mobile/test/: automated verification cases; consult docs/PHASE3-BACKEND-VERIFICATION.md and the mobile team handoff for observed results.
- GitHub Actions: backend Composer validation, explicit PostgreSQL and SQLite test steps, and a separately configured Flutter analysis/test/debug build job.

## Suggested division for the two accounts

Account 1 (backend/security): reviewed JWT failure handling and tightened mobile token authorization. Expanded PostgreSQL and SQLite CI test steps passed (30 tests / 200 assertions each). Backend PRs #1 and #2 are merged; Account 1 now owns local OAuth setup and backend preflight. See docs/PHASE3-BACKEND-VERIFICATION.md for evidence and remaining checks.

Account 2 (Flutter/UI): Flutter verification PR #3 is merged; pull the latest develop, register approved OAuth IDs, verify an actual Android device and fix application issues. Restrict changes to mobile/ unless an API change is agreed with Account 1.

Owner: supply real roster, OAuth/allowlist and approved squad rules. Share test evidence in pull requests. Do not start Phase 4 until the Phase 3 gate is reviewed.

## Git workflow

For collaborators using a local clone:

    git clone https://github.com/ramregmi1/Nepal-fantasy-app.git
    cd Nepal-fantasy-app
    git fetch origin
    git switch feature/phase3-backend-verification

The mobile collaborator switches to feature/phase3-flutter-verification instead. If a local branch already exists, first inspect its Git status and pull without overwriting unrelated changes. Each contributor uses a pull request targeting develop. Review CI before merge, and coordinate shared docs, workflow and API changes to avoid conflicting edits. When working through ChatGPT, specify the repository and exact branch for every task.

The original checkpoint patch is retained for offline recovery only; do not apply it again to the published repository.

## Next evidence

1. Backend PR #1 merged into develop. Its verification record is in docs/PHASE3-BACKEND-VERIFICATION.md.
2. Flutter PR #3 merged into develop. The [Android job](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51522732397/job/159230112427) built the checked-in scaffold using NDK 27.0.12077973.
3. PR #2 merged; the concurrent HTTP smoke check passed two runs of 14 requests / 17 assertions each. Run Postman with approved staging/test OAuth and a test device token. Verify real device sign-in and player browsing. Never share/export ID or access tokens.
4. Provide hosted CI evidence, actual roster reconciliation and human rule approvals.
5. Review the phase gate. Do not implement Phase 4 while the squad rules are missing.

## Flutter verification handoff — feature/phase3-flutter-verification → develop

Use the existing Git checkout. The earlier ZIP import instructions are historical. No backend or OpenAPI changes are needed for this branch.

- Baseline [mobile CI](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51521105905/job/159224895889) passed, including the debug APK. The build warned that secure storage, Google sign-in and path provider require NDK 27.0.12077973 instead of the default 26.3.11579264.
- [First Flutter update](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51521693204/job/159226775281) passed analysis, tests and APK compilation at 3b7c15a. Consult the PR checks for subsequent changes.
- mobile/lib/api.dart and main.dart preserve Unicode names, show NPT kickoff and deadline times, limit search to the API length and retry the failed player page. mobile/test/phase3_test.dart uses synthetic data. A mocked 401 only verifies callback dispatch, not real device logout.
- Next owner task: confirm the provisional app ID and register signing fingerprints and approved OAuth clients. Engineering should follow mobile/README.md on two installations against approved staging and record redacted evidence. Check server revocation and the Postman collection with the backend engineer.
- HOLD for physical Google sign-in, real roster browsing, earlier external checks and approved rules. No Phase 4 work.
- Local Flutter 3.29.3 analysis found no issues and all 8 tests passed. The Android scaffold and pubspec.lock are tracked. Use [PR #3](https://github.com/ramregmi1/Nepal-fantasy-app/pull/3) for the final hosted build evidence; PR #3 has been merged into develop.

## Account 1 — local OAuth setup

Owner selected local-first development, a new Google Cloud project and approved com.nepalfantasy.nepal_fantasy. Follow docs/PHASE3-GOOGLE-OAUTH-SETUP.md on feature/phase3-google-oauth-setup. The read-only oauth:check command checks configuration without printing credentials. New automated checks are pending hosted CI. Account 2 owns Android signing fingerprint, emulator and later physical HTTPS staging evidence; coordinate shared docs before editing. Google Cloud registration, live OAuth, real roster and rule approval remain pending.
