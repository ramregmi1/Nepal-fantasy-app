# Nepal Fantasy — Phase 3 handoff

## Source of truth

The GitHub repository [ramregmi1/Nepal-fantasy-app](https://github.com/ramregmi1/Nepal-fantasy-app) is the shared source of truth; the owner approved public development. The original Phase 3 checkpoint was published to main at commit 9d31cb217c3334421a4647c9cf558ad220141c3b. Both feature branches were created from develop.

- Backend/security branch: feature/phase3-backend-verification (PR #1 merged); follow-up feature/phase3-api-smoke
- Flutter/UI branch: feature/phase3-flutter-verification
- Integration branch: develop; main retains the reviewed baseline.
- Branch protection is not configured: collaborators must avoid direct main/develop pushes and review pull requests.

## Implemented source

- backend/routes/api.php: six API endpoint declarations; api/v1 JSON exception rendering.
- backend/app/Modules/Auth/GoogleIdTokenVerifier.php: Google JWT signature via pinned firebase/php-jwt and HTTPS JWKS; issuer, audience, expiry, issued-at, subject, authorized parties and verified email checks.
- MobileAuthController and RequireMobileToken: Google subject account lookup, one Sanctum mobile token per installation, 30-day expiry, current-token logout (no staff web-session replacement).
- MobileFootballController and SquadValidator: competitions/seasons, upcoming gameweek in UTC and Nepal time, fixture info, filtered/paginated season players, explicit null form, structural squad checks, 503 for all otherwise valid submissions.
- mobile/: Flutter code, secure storage, Google sign-in, selection and browsing. Android bootstrap script generates native scaffolding without overwriting authored Dart.
- docs/openapi.yaml and Postman collection: unchanged team API contract and manual smoke checks.
- backend/tests/Feature/MobileApiTest.php and mobile/test/: automated verification cases; consult docs/PHASE3-BACKEND-VERIFICATION.md and the mobile team handoff for observed results.
- GitHub Actions: backend Composer validation, explicit PostgreSQL and SQLite test steps, and a separately configured Flutter analysis/test/debug build job.

## Suggested division for the two accounts

Account 1 (backend/security): reviewed JWT failure handling and tightened mobile token authorization. Expanded PostgreSQL and SQLite CI test steps passed (30 tests / 200 assertions each). Review the backend pull request and its final head checks before merge. See docs/PHASE3-BACKEND-VERIFICATION.md for evidence and remaining checks.

Account 2 (Flutter/UI): pull the same Phase 3 source; generate Android platform files, run flutter analyze/test/build, register approved OAuth IDs, verify an actual Android device and fix application issues. Restrict changes to mobile/ unless an API change is agreed with Account 1.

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

1. Review backend PR and final head CI; the code commit passed 30 tests and 200 assertions on each database.
2. Flutter dependency resolution (commit pubspec.lock), native scaffold, analysis, widget tests, debug APK.
3. Synthetic HTTP/Postman smoke passed 14 requests / 17 assertions (see docs/PHASE3-HTTP-SMOKE.md). Run the live Postman collection with approved staging/test OAuth and a test device token. Verify real device sign-in and player browsing. Never share/export ID or access tokens.
4. Provide hosted CI evidence, actual roster reconciliation and human rule approvals.
5. Review the phase gate. Do not implement Phase 4 while the squad rules are missing.
