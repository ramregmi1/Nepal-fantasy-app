# Nepal Fantasy — Phase 3 handoff

## Source of truth

The GitHub repository [ramregmi1/Nepal-fantasy-app](https://github.com/ramregmi1/Nepal-fantasy-app) is the shared source of truth; the owner approved public development. The original Phase 3 checkpoint was published to main at commit 9d31cb217c3334421a4647c9cf558ad220141c3b. Both feature branches were created from develop.

- Backend/security branch: feature/phase3-backend-verification (PR #1 merged); follow-up feature/phase3-api-smoke (PR #2 merged); feature/phase3-google-oauth-setup (PR #5 merged)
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
3. The [develop HTTP smoke job](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51524597653/job/159236152377) passed both concurrent synthetic runs with 14 requests and 17 assertions each, including gameweek selection. Run Postman with approved staging/test OAuth and a test device token. Verify real device sign-in and player browsing. Never share/export ID or access tokens.
4. Reconcile the approved roster and record human rule approvals.
5. Review the phase gate. Do not implement Phase 4 while the squad rules are missing.

## Flutter verification handoff — feature/phase3-flutter-verification → develop

The Flutter branch fast-forwarded through the [PR #3 merge](https://github.com/ramregmi1/Nepal-fantasy-app/pull/3) to develop at 546fb3c. The [UI follow-up](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51525119265) passed at 512cbb3. The branch then incorporated PR #5 at 354e1ba without changing the API contract.

### Verified

- The [post-merge Android job](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51523913636/job/159233929252) passed dependency resolution, analysis, tests, bootstrap and debug APK compilation. The checked-in Android project uses NDK 27.0.12077973. Keep pubspec.lock under version control.
- From mobile/ with Flutter 3.29.3, run bash bootstrap-android.sh, then flutter analyze --no-pub --no-fatal-infos and flutter test --no-pub --reporter expanded. The sync rerun found no analyzer issues and passed the original eight tests. The UI follow-up passed nine tests, including a 320 × 700 logical-pixel fixture and empty-season check.
- Synthetic tests cover the sign-in payload, unauthorized callback, Nepal date rollover, Unicode names, search filters and pagination retry. The HTTP smoke tests exercise the API separately.

### Device verification still required

The Cloud device list contained only Linux. The compact layout tests use Flutter widgets and synthetic data. Android hardware verification is still pending.

1. Use the approved package com.nepalfantasy.nepal_fantasy. Account 2 obtains the SHA-1 from the test workstation signing report and coordinates registration with the owner. Follow [OAuth setup](PHASE3-GOOGLE-OAUTH-SETUP.md) for local emulator testing before HTTPS staging.
2. Follow the [physical Android checklist](../mobile/README.md#physical-android-verification-record) on two installations. Verify Google login, session restoration, real roster browsing, Nepal times and logout isolation against staging.
3. Record the commit, Android version, build type and redacted outcomes in the PR. Keep tokens, signing material and personal data out of evidence.

Phase 3 remains on hold pending device and staging evidence, roster reconciliation and approved rules. Squad persistence stays disabled.

## Account 1 — local OAuth setup

Owner selected local-first development, a new Google Cloud project and approved com.nepalfantasy.nepal_fantasy. Follow docs/PHASE3-GOOGLE-OAUTH-SETUP.md on feature/phase3-google-oauth-setup. The read-only oauth:check command checks configuration without printing credentials. New automated checks are pending hosted CI. Account 2 owns Android signing fingerprint, emulator and later physical HTTPS staging evidence; coordinate shared docs before editing. Google Cloud registration, live OAuth, real roster and rule approval remain pending.

## Phase 4 requirements preparation — 24 Dec 2026 (Account 1)

Owner approved the core squad choices and delegated remaining defaults to published fantasy football rules in Issue #7. See docs/PHASE4-RULES.md and docs/phase4-synthetic-roster.csv on feature/phase4-rules-and-test-roster. The fixture contains 36 fictional players across four synthetic clubs, with all four positions and half-credit prices; no real data. Rules and data only; no squad writes enabled. Static fixture structure checked; actual CSV import, application tests and hosted CI not yet verified for this branch.

Gate review: PR #6 remains open (mobile review follow-ups); user showed an emulator authenticated browsing view with no competitions. Physical phone/staging, live staff sign-in and actual source roster reconciliation remain unverified. Phase 3 gate HOLD. Account 2: complete PR #6 and browse the imported synthetic roster locally. Account 1: verify local staff sign-in and import, then reconcile approved real competition data. After gate clearance, build Laravel Phase 4 and coordinate the API with Account 2. Phase 5 scoring and legal inputs remain open.

## PR #6 review follow-up — 24 Dec 2026

Single-account workflow (owner decision). Three review findings addressed on feature/phase3-mobile-review-fixes: keep the auth exchange guard until the underlying HTTP response settles after a UI timeout, claim the sign-in operation before secure-storage restoration, and parse/validate the protected host's JSON 401 body. Regression cases added for delayed response, overlapping restore retry and malformed/non-object/empty JSON. The client-side exchange guard covers an outstanding response in the running app; transport loss or app termination can still leave an ambiguous server outcome (server-side idempotency would be a separate API change). No backend or squad changes. Flutter and PowerShell are unavailable in this workspace, so execution is pending hosted CI / local Windows Setup; do not claim passes until results arrive. Previous PR head 7851075 passed CI but is not evidence for these changes. Owner reported successful emulator host response and authenticated empty browse screen; populated data, live staff sign-in, physical Android/staging and approved real roster remain open. PR #6 merged at 7851075 and PR #8 merged separately during the review work. The fixes were moved to a fresh branch based on the merged develop, retaining both PRs. Next: review follow-up CI and merge only after approval, then test a synthetic import.

## Retry-safe OAuth exchange follow-up — 24 Dec 2026

PR #9 was merged while CI was still running. Two further review findings identified indefinite pending guards and discarded late success. This branch adds ordered per-installation attempt + random nonce; the server serializes updates per verified subject, replays the still-active token for an exact retry without storing bearer plaintext, rejects stale (or legacy post-upgrade) attempts and refuses to resurrect logged-out/expired tokens. The Flutter client saves the counter before sending, shows a slow-network message after 15 seconds, performs one exact retry, accepts either successful response, and releases the UI after a bounded 60-second hard timeout. A subsequent new attempt supersedes any old delayed request. An exchange that succeeds after the hard deadline with no usable response can still leave one expiring token until a new login or revocation; no client can guarantee delivery after app termination. Update backend migrations before rebuilding the mobile APK; legacy installations without sequence still work, but do not downgrade upgraded installations. No real data, credentials, scoring or squad writes. Added backend + Flutter regression tests, OpenAPI update and Windows PowerShell 5.1 CI job. Local Flutter, PHP and PowerShell are unavailable; hosted CI pending. Gate remains HOLD until actual populated browsing, physical Android/staging and real roster evidence. Do not merge before all required checks and review findings pass.

## Local synthetic population preparation — 24 Dec 2026

PR #10 merged at 7cb856c after green PostgreSQL, SQLite, Flutter, Android APK, Windows PowerShell and HTTP smoke checks. Owner ran migration 2026_12_26_000001_mobile_auth_attempts and oauth:check successfully on the existing Windows Compose backend. Config check does not establish live OAuth. The branch feature/phase3-synthetic-browsing adds an explicit local-only football:seed-synthetic --confirm command, sharing the staff CSV importer, with verified mirrored 36-player fixture and reproducible two-fixture Gameweek 1 (90-minute deadline). Preserves unrelated competitions and prior schedule on repeat, refuses unexpected IDs. See docs/LOCAL-SYNTHETIC-BROWSING.md. Automated tests cover guards, import/idempotence, protected API browsing and mirrored fixture. No local PHP runtime in this workspace; CI pending. Owner's actual import and populated mobile browsing, staff sign-in, physical/staging and real roster evidence remain unverified. Phase 3 HOLD; no squad writes enabled. Single account now manages all branches.

PR #11 review follow-up: added one-time database challenge from the local Compose db socket, strict effective connection guard, fixture ownership flags (migration), shared season locks, validation of existing fixture pairings/times, consistent one-query competitions API, empty-state refresh, redacted diagnostics and new regression cases. Use scripts/seed-synthetic-local.ps1 after migrating; the bare Artisan command without proof deliberately refuses to write. This is a review follow-up; CI for the updated head pending. No production or user's local rows written by cloud agent.

## Parallel task: approved squad-rule preparation — 24 Dec 2026

PR #11 is merged at b1f1442 and both latest feature checks passed. Owner is using a separate account for local synthetic import and mobile verification; no new branch or PR was visible at inspection. Dedicated branch feature/phase3-approved-squad-rule-validator adds a pure PilotSquadRules class and unit tests against approved Issue #7 / docs/PHASE4-RULES.md (exact squad quotas and budget in half-credit integers, legal formations, partitioned bench, distinct starting captain and vice, injured selection warning, no club cap). No databases, routes, existing SquadValidator, Flutter or migrations changed; PUT /squad still fails closed with 503 for structurally valid requests. No transfers, scoring or persistence implemented. Unit tests pending hosted CI. Phase 3 gate reviewed and remains HOLD: local populated browsing, live staff sign-in, physical/staging and real roster evidence remain pending. After clearance, integrate authoritative server reads, persistence, snapshots, deadline and transfer rules. Do not merge without review and green checks.

## Phase 3: authoritative selection validation — 25 Dec 2026

PR #12 merged into develop at e39f759; both post-merge workflows passed. Its PR CI reported 64 tests / 368 assertions on each database. No newer public GitHub feature work found; the other account's separate local demo/device work is not directly visible. Branch feature/phase3-squad-api-validation completes the Phase 3 approved-rule check on PUT /squad: full selection payload, season-scoped server roster data, exact decimal price text, and 422 validation errors; a legal selection still returns 503. OpenAPI and synthetic HTTP smoke fixture/collection updated. No schema, persistence, mobile, transfer, deadline locking, scoring, OAuth or local database changes. Hosted CI pending; gate remains HOLD pending local populated browsing, live staff verification, physical/staging evidence and approved real roster. Phase 4 must revalidate inside its transaction before any save and must implement the approved deadline/transfer/snapshot rules.


## Premium integrated squad UX — 26 Dec 2026

Review branch feature/mobile-premium-squad-ux starts from PR #34 at dd3cd72. Actual authenticated squad editor: direct captain/vice cards, starter-only picker with opposite role disabled, updated countdown/budget header, position shortcuts and club filter. Existing pitch, transfer preview/confirmation, snapshots, OAuth and backend gates unchanged. Added leadership persistence/locked/empty regression coverage and actual Flutter render test (synthetic HTTP fixtures, 412×915 and 360×780). CI uploads screenshots for review before any installed-app update. Hosted test and visual review pending at this commit; no production or database changes. Points/ranking availability remains dependent on verified backend data.


## Premium app-wide redesign — 26 Dec 2026

Review branch feature/mobile-premium-app-redesign is based on approved-for-design squad UX draft #35 at 349f820. Redesigned Google login/signup, navigation, home match centre, season schedule, player catalogue/details, team hub and profile while preserving squad editor and existing OAuth/secure-storage flow. Fixture tab reads authenticated GET /fixtures independently of current gameweek; supports upcoming/past kickoff, pagination and failure recovery, with no fabricated scores. GET /gameweeks is exercised against pinned schedule-enabled backend 3746ff6. Tests include historical browsing after cutoff and auth UI callbacks, real HTTP schedule checks, existing transfer/squad suite and actual app-wide widget screenshots. CI/visual review pending; no backend, database, credentials, installed emulator, production gate or merge changes. Points/rankings remain honestly unavailable pending the verified API. Next: inspect CI render artifact and obtain device acceptance before update.

## Email authentication and guided mobile experience (draft)
- Separate feature branch based on premium app redesign. Email accounts verified by expiring, single-use codes; recovery revokes existing tokens. No automatic linking with Google accounts or password access to staff grants.
- New migration adds only mobile_email_challenges. Existing Google OAuth paths remain unchanged. API routes are appended via routes/mobile-email.php, so the four module files can also be integrated onto the pinned schedule/squad backend without replacing its routes.
- Local SMTP is an external requirement. For isolated synthetic development only, MAIL_MAILER=log allows reading the code locally from storage/logs; do not share or commit codes/logs. Configure a real authorized mail transport before a real-user pilot. No production activation or local migration performed.
- Cross-stack CI applies the module to the pinned schedule/squad backend and exercises actual registration, verification, token, fixture and recovery paths. Widget render suite captures auth forms and guided home. Evidence pending CI; live OAuth/email delivery/device acceptance remain external.
- Keep draft and do not update emulator until owner approves renders. Existing database and credentials unchanged.

## Auth isolated acceptance
Use docs/AUTH-LOCAL-ACCEPTANCE.md from feature/auth-isolated-acceptance. New worktrees and explicit local project nf-auth-acceptance use the CI-tested pin and email module, with synthetic seed and local log-only mail. The preparation script makes no DB or device changes. Owner must run the new stack and record results. Existing checkout/8000/8001 and emulator are not modified; do not merge or overwrite. Live device, real mail and product gates remain HOLD.

## Auth usability follow-up
Separate draft feature/auth-mobile-usability-fixes. For the isolated acceptance backend only, build with --dart-define=AUTH_LOCAL_LOG_MAIL=true along with API_BASE_URL and GOOGLE_SERVER_CLIENT_ID. On loopback debug builds this explains that verification codes are in the private Laravel mail log, not a real inbox. Production flow and server endpoints unchanged; collect exact device failures, do not share codes/passwords/tokens. Verify tests/renders before updating the emulator.

## Google account password-link proposal

Branch `feature/google-email-password-link` adds a mobile-token and email-code gated password link for an existing Google user. Backend changes require Account 1 review before integration or deployment. See `docs/AUTH-PASSWORD-LINK.md` for endpoints and security behavior. The existing malformed `docs/openapi.yaml` needs coordinated repair; no existing route was removed. Local backend feature suite: 5 passed, 56 assertions on isolated SQLite in Docker with a synthetic application key. Flutter focused email UI suite: 3 passed; password-link widget test: 1 passed. Flutter analysis with `--no-fatal-infos` reported 13 pre-existing info lints and no errors. Live Google, email delivery and device sign-in remain unverified. Next: backend review, schema repair, CI, isolated backend rollout, then owner device acceptance.
Full Flutter widget suite completed: 81 passed, 1 skipped. Backend full SQLite suite completed: 70 passed, 453 assertions. The debug Android APK and live account linking were not tested in this Cloud workspace; CI and owner acceptance are still needed.
