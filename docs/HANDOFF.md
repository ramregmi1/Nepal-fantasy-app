# Nepal Fantasy — Phase 3 handoff

## Source of truth

Phase 2 source in the supplied checkpoint was imported as the baseline. The Phase 3 source and patch are separate from the original attachment. No GitHub repository was connected in this workspace; do not assume any remote branch or PR exists.

## Implemented source

- backend/routes/api.php: six API endpoint declarations; api/v1 JSON exception rendering.
- backend/app/Modules/Auth/GoogleIdTokenVerifier.php: Google JWT signature via pinned firebase/php-jwt and HTTPS JWKS; issuer, audience, expiry, issued-at, subject, authorized parties and verified email checks.
- MobileAuthController and RequireMobileToken: Google subject account lookup, one Sanctum mobile token per installation, 30-day expiry, current-token logout (no staff web-session replacement).
- MobileFootballController and SquadValidator: competitions/seasons, upcoming gameweek in UTC and Nepal time, fixture info, filtered/paginated season players, explicit null form, structural squad checks, 503 for all otherwise valid submissions.
- mobile/: Flutter code, secure storage, Google sign-in, selection and browsing. Android bootstrap script generates native scaffolding without overwriting authored Dart.
- docs/openapi.yaml and Postman collection: team API contract and manual smoke checks.
- backend/tests/Feature/MobileApiTest.php and mobile/test/: unexecuted runtime verification cases.
- GitHub Actions: backend Composer validation and a separately configured Flutter analysis/test/debug build job.

## Suggested division for the two accounts

Account 1 (backend/security): review JWT failure handling and credentials configuration, run backend test suite on SQLite and PostgreSQL, verify API response contract, fix failures, log and commit the results.

Account 2 (Flutter/UI): pull the same Phase 3 source; generate Android platform files, run flutter analyze/test/build, register approved OAuth IDs, verify an actual Android device and fix application issues. Restrict changes to mobile/ unless an API change is agreed with Account 1.

Owner: supply real roster, OAuth/allowlist and approved squad rules. Share test evidence in pull requests. Do not start Phase 4 until the Phase 3 gate is reviewed.

## Git workflow

If the repository already contains Phase 2: start from a clean, reviewed Phase 2 branch, create a new branch, then apply the supplied phase3.patch after checking it:

    git switch -c feature/phase3-mobile-api
    git apply --check /path/to/phase3.patch
    git apply --index /path/to/phase3.patch
    git diff --cached --stat
    git commit -m "Implement Phase 3 mobile API and Flutter source"

If the check fails, do not force the patch. Compare against the existing repo, resolve differences or request help. If there is no repository, initialize Git in the extracted nepal-fantasy/ folder and create a baseline commit. Maintain current work and avoid committing .env, private keys, credentials, build outputs or dependencies.

When a repository is linked, push the feature branch, open a pull request into the agreed integration branch and invite the teammate via the owner's authorized GitHub account. Each account starts its task with the latest commit and reads AGENTS.md, this file and docs/progress.md.

## Next evidence

1. Composer validation/install and both backend test databases; Vite regression build.
2. Flutter dependency resolution (commit pubspec.lock), native scaffold, analysis, widget tests, debug APK.
3. Run Postman with approved staging/test OAuth and a test device token. Verify real device sign-in and player browsing. Never share/export ID or access tokens.
4. Provide hosted CI evidence, actual roster reconciliation and human rule approvals.
5. Review the phase gate. Do not implement Phase 4 while the squad rules are missing.
