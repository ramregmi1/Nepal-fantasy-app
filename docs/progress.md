# Phase 1 — Staff access and application foundation

The Laravel application is in backend/. Phase 1 uses web routes for staff authentication, user and device models/tables for identity, Laravel gates for admin permissions and Sanctum for future device authentication. Keep future domain code under app/Modules as each feature arrives. PostgreSQL stores durable data. Redis handles caches and Horizon jobs.

## Migration order and ownership

- Auth and Admin own users, devices linked to users, Sanctum tokens and staff_access keyed by approved email.
- Competitions owns competitions → seasons and clubs. Players links players to clubs. Gameweeks belongs to seasons. Fixtures references gameweeks and both clubs.
- Squads links users and gameweeks. Squad players and transfers reference squads and players.
- Events links match_events to fixtures, players, staff and entry rounds. Conflicts link conflicting submissions.
- Scoring versions rule sets and links player_match_points to player, fixture, revision and rule version. Leaderboards references gameweek and squad.
- Notifications links notification deliveries to users and devices. Admin records actors and affected entities in activity_log.

## External checks

BLOCKED — no connected GitHub repository or hosted Actions run. The workflow runs on pushes and pull requests.
BLOCKED — Google web client credentials and an approved staff account are pending. Simulated Google profiles cannot establish live OAuth success.

## Local verification

- PASS — Composer install and platform requirements on PHP 8.3.38. Five migrations applied on PostgreSQL 16, including Sanctum tokens.
- PASS — vendor/bin/pest on SQLite and on a separate fantasy_test PostgreSQL database. Each run passed 8 tests and 54 assertions with mocked Google profiles.
- PASS — npm run build. Chromium rendered the staff sign-in heading at widths 390 and 1280 without horizontal overflow. GET / returned HTTP 200.
- PASS — Redis PING returned PONG and php artisan horizon:status reported running.
- Pending — clean hosted checkout and live Google sign-in. Phase 2 has not started.

## Phase 2 — Football management

Started on request while Phase 1 external checks remain pending. Setup writes are admin-only by default. Season selection scopes clubs, player registrations, gameweeks and fixtures. The dashboard fetches all setup rows for client-side search at POC scale.

PASS — PostgreSQL migrations and Vite build. SQLite and separate PostgreSQL tests passed 11 tests with 85 assertions each. Covered preview without writes, importing twice, invalid rows, permissions, editing, cross-season and same-club rejection, and Kathmandu 18:00 → UTC 12:15 → Kathmandu 18:00.

PASS — Chromium /demo navigation and player search at 1280 and 390 pixels. Sample data is fictional. Staff writes were tested through Laravel requests with test identities.

PENDING — obtain the selected competition and approved roster, import twice and reconcile counts with the source. Live staff sign-in and hosted CI remain unverified.

## Phase 3 — Mobile API and first Android flow (source checkpoint)

Built from the Phase 2 source ZIP, on a local feature branch. Phase 1/2 reported results above are historical; not rerun in this environment.

- SOURCE IMPLEMENTED / NOT VERIFIED — six mobile API routes and JWT verifier using locked firebase/php-jwt v7.3.1; Sanctum token rotation per installation, device isolation, verified subject accounts. A 30-day token lifespan is a provisional engineering choice and requires review.
- SOURCE IMPLEMENTED / NOT VERIFIED — season-scoped competitions, current gameweek based on nearest strictly future deadline, fixtures, UTC/Nepal-time fields, filtered player pagination and explicit null form.
- SOURCE IMPLEMENTED / NOT VERIFIED — structural squad request validator (season membership, uniqueness). Valid structural requests return 503 until approved squad constraints and persistence are available. No squad writes are possible.
- SOURCE IMPLEMENTED / NOT VERIFIED — Flutter application source for sign-in, selection, browsing, loading, empty, retry and expired states. Native Android scaffolding and pubspec.lock require Flutter SDK generation.
- SOURCE IMPLEMENTED / NOT VERIFIED — OpenAPI draft, Postman smoke collection, backend JWT/auth/device/season/squad tests, Flutter API and widget tests, CI configuration.
- BLOCKED — PHP/Composer/Flutter/Android SDK not installed in this workspace. Runtime commands, builds, real OAuth, Postman run and Android verification not executed.
- BLOCKED — existing hosted GitHub CI and actual approved staff sign-in evidence, roster source reconciliation, approved squad rules, final OAuth configuration and physical phone test.
- Gate: HOLD. Do not report production readiness or advance to Phase 4 before review.

See docs/HANDOFF.md and docs/INPUTS.md for exact next steps.

### Observed static checks for this checkpoint

PASS — git diff --cached --check and bash -n mobile/bootstrap-android.sh.
PASS — JSON parsing (Composer manifest/lock and Postman collection) and YAML parsing (OpenAPI, Flutter pubspec/lints and CI).
PASS — all OpenAPI local reference targets resolve; all six documented HTTP methods/paths match routes/api.php; all Postman requests match declared routes; Postman test scripts pass node --check.
PASS — Composer lock content hash independently recalculated and locked JWT v7.3.1 confirmed without changing package versions. This is not a Composer install/validate result.

No PHP runtime, Flutter runtime, external service or device test has been executed.

### Phase 3 backend verification on shared GitHub (24 Dec 2026)

Source of truth: https://github.com/ramregmi1/Nepal-fantasy-app — owner-approved public repository. Phase 3 baseline published at 9d31cb217c3334421a4647c9cf558ad220141c3b; develop and independent backend/Flutter feature branches created. The original uploaded 97-file tree matched the local Git tree exactly.

PASS — hosted backend baseline CI: [job 159224895611](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51521105905/job/159224895611), Composer validate/install, Vite build, PostgreSQL migrations, and 23 Pest tests with 151 assertions. This supersedes the historical hosted-CI blocker for the baseline. It does not establish actual OAuth, real roster or physical device success.

Backend follow-up on feature/phase3-backend-verification: tightened mobile-token namespace/explicit ability checks and Google JWKS failure/cache handling; added regression tests and explicitly separated PostgreSQL and SQLite in CI. PASS — [updated backend job 159226088505](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51521479868/job/159226088505): Composer, Vite, migrations, PostgreSQL 30 tests / 200 assertions and SQLite 30 tests / 200 assertions. See docs/PHASE3-BACKEND-VERIFICATION.md for full evidence and handoff. API shape and mobile source remain unchanged.

Gate remains HOLD: real Google sign-in/Android device, approved competition data and squad rules are still blocked. Squad persistence remains disabled. Do not advance to Phase 4.

### Phase 3 Flutter verification — feature/phase3-flutter-verification

- PASS — initial mobile [Actions run](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51521693204) at 3b7c15a completed Flutter analysis, tests and Android debug APK compilation. This is separate from device sign-in.
- PASS — generated the provisional Android project with Flutter 3.29.3 / Dart 3.7.2, locked dependencies and reran bash bootstrap-android.sh with --enforce-lockfile. Android NDK 27.0.12077973 matches the version requested in the baseline log. No Google configuration or signing keys are included.
- Mobile changes cover Unicode player data, Nepal fixture times, search limits and pagination retry. See mobile/test/phase3_test.dart and the mobile README device checklist. No backend or OpenAPI edits.
- HOLD — local flutter doctor -v found no Android SDK or Android device. Use hosted CI for the debug APK. Live Google and staging verification, roster reconciliation and business approvals remain pending. Stay in Phase 3.
- PASS locally — flutter analyze --no-fatal-infos reported no issues. flutter test --no-pub --reporter expanded passed all 8 tests without hit-test warnings after targeting the season dropdown directly. The Flutter tests use synthetic responses and do not verify the live backend.
- PASS — [Android scaffold CI](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51522732397/job/159230112427) at af7ae5b installed NDK 27.0.12077973 and built the debug APK without the previous NDK mismatch warning.

### Phase 3 integration smoke checkpoint

PASS — backend PR #1 merged into develop at a8e03350f6e3d0cd3ef372b11814410661b207b8. The new feature/phase3-api-smoke branch adds an isolated synthetic SQLite HTTP/Newman workflow. [HTTP smoke run 51522497026](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51522497026/job/159229405032): 14 requests and 17 assertions, zero failures. See docs/PHASE3-HTTP-SMOKE.md. No production OAuth bypass, real data, credentials or new fantasy rules were introduced.

The live Google login Postman collection still needs approved test OAuth and approved data. Flutter PR #3 is merged into develop; PR #2 integrates its changes and preserves both handoffs. Full Phase 3 gate remains HOLD pending real phone/OAuth, real competition data and approved rules.

PR #2 review follow-up: select an OS-assigned loopback port per run, launch the directly managed PHP process, verify server startup ownership, report startup logs on failure, and seed competing past/future gameweeks. Hosted CI will exercise two concurrent isolated runners. The prior smoke pass is not evidence of the updated runner until the new checks complete.

### Phase 3 Google OAuth setup — Account 1 (24 Dec 2026)

PR #2 merged into develop at 546fb3cd2b2d09c9e874443f72453cb1094f0817. Its [HTTP smoke job](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51524482412/job/159235767411) passed two concurrent runs (28 requests / 34 assertions total; zero failures). [Backend job](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51524482440/job/159235767542) passed 30 tests / 200 assertions each on PostgreSQL and SQLite.

Owner chose local development first, a new Google Cloud project and approved Android package com.nepalfantasy.nepal_fantasy. Added the credential-safe read-only oauth:check command, normalized staff callback URL, synthetic preflight regression tests and docs/PHASE3-GOOGLE-OAUTH-SETUP.md. Hosted CI for this follow-up is pending; local workspace does not contain PHP or Composer. Cloud clients, staff grant, live OAuth, Android signing fingerprint and physical HTTPS staging evidence remain open. Gate HOLD.

### Phase 3 mobile synchronization — feature/phase3-flutter-verification

Fast-forwarded through PR #3 and PR #2 to develop at 546fb3c. The original Flutter commits remain in history. No changes to mobile source, backend or docs/openapi.yaml in this follow-up.

PASS — flutter test --no-pub --reporter expanded (8 tests), flutter analyze --no-pub --no-fatal-infos (no issues), [post-merge Android build](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51523913636/job/159233929252), [two concurrent synthetic HTTP runs](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51524597653/job/159236152377) (14 requests and 17 assertions per run, zero failures). These results supersede the earlier pending synthetic checks.

HOLD — see docs/HANDOFF.md for the remaining live OAuth, staging, physical device and product inputs. No Phase 4 work.

### Phase 3 mobile UI follow-up — Account 2

- mobile/lib/main.dart now expands the full gameweek schedule, resets expansion on season change, dismisses the keyboard on scroll and distinguishes empty rosters from empty searches. Clear search keeps the position filter. Reset filters clears both.
- PASS — flutter test --no-pub --reporter expanded passed 9 tests. mobile/test/phase3_test.dart exercises search recovery and a 320 × 700 logical-pixel schedule using synthetic data.
- BLOCKED — flutter devices detected only Linux. The physical Android steps in mobile/README.md require an attached phone and approved staging OAuth configuration.
- PASS — local analysis reported no issues. [UI verification](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51525119265) passed at 512cbb3, including the Android debug APK. The mobile guide now reflects the approved package in PR #5.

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

## Phase 4A initial squad persistence draft — 25 Dec 2026

PR #13 merged at c24b63d; latest post-merge checks passed. Owner assigned Account 1 backend, Account 2 Flutter. Phase 3 still HOLD; isolated draft feature/phase4-backend-squad-management only. Added squads, squad_gameweeks, squad_players with season foreign keys; initial save/restore, version conflicts, server roster revalidation under shared season lock, cutoff protection, immutable-at-deadline initial snapshot and protected staff deadline edit. Feature hard-disabled except explicitly configured tests, no live app behavior change for PUT. See docs/PHASE4-BACKEND-CONTRACT.md for mobile coordination. Tests cover disabled mode, initial save/edit, ownership, budget, stale requests and deadline boundaries. Hosted CI pending; no actual DB or device work by cloud agent. Later-round transfers, captain endpoint, 90-minute schedule governance and real concurrent-request evidence remain open. Do not merge or run migrations locally until gate clearance and owner review.

## Phase 4A transfer checkpoint — 25 Dec 2026

PR #14 initial checkpoint passed 66 tests / 450 assertions per database and full CI. Account 2 PR #15 changes only mobile files; no overlapping paths. This checkpoint stays on the Account 1 draft branch; no Flutter edits. Adds sequential later-round transfer preview/commit, explicit same-position replacement pairs, 2 free replacements plus maximum 1 carried, -4 points per excess replacement (stored as positive deduction), version and preview checks, idempotency replay, historical GET and captain-only update. Rollover with zero replacements is supported while the immediate subsequent gameweek is open. Skipped closed rounds deliberately fail closed: automatic catch-up/finalization, fixture deadline governance, fixed-price staff policy and real concurrent PostgreSQL evidence still needed. All writes hard-disabled outside tests. Hosted CI for this checkpoint pending. Phase 3 remains HOLD and no deployment/migration on the owner's local DB is permitted before approval. Account 2 should consume the additive contract on this branch with mock data only.

## Phase 4A deadline finalization checkpoint — 25 Dec 2026

Account 1 PR #14 adds a test-only deadline finalizer on the same season lock as squad writes. An every-minute scheduler entry invokes a guarded command; only explicitly enabled Laravel tests can run it. At or after cutoff it materializes missed closed rounds from the preceding saved selection, preserving recorded player price/status, roles, ordered bench and captain/vice. Each rollover starts at 2 + min(1, previous remaining), zero replacements and zero deduction; existing snapshots are untouched and reruns are idempotent. Late entrants never receive earlier snapshots. Open rounds are never created by this job; GET and preview remain read-only, and skipped-round preview rejects until catch-up runs. Schedule drift or a gap before an already saved round fails closed for reconciliation. Hosted CI pending; no local DB changes or scheduler activated for real users. Remaining: 90-minute fixture deadline governance, pilot price freeze policy, actual concurrent PostgreSQL requests and integration verification. Phase 3 acceptance remains HOLD. No Flutter edits, no merge or release.

## Phase 4A fixture deadline governance checkpoint — 25 Dec 2026

Previous rollover checkpoint e0fcc213 passed full hosted CI, including 68 tests / 561 assertions per database. Account 1 PR #14 remains isolated from PR #15. This test-gated checkpoint derives the deadline from the earliest scheduled fixture minus 90 minutes in UTC. Staff may create a provisional future gameweek; fixture edits recalculate an open unsaved round in the same transaction. A saved or closed cutoff never moves, even after postponement; existing fixtures may be rescheduled in place only if no kickoff violates the original cutoff. Changes to membership in protected rounds, leaving a gameweek empty by moving fixtures, creating past rounds and reordering an entered season fail closed. New selections/transfer/captain writes and missed-round finalization require a valid fixture schedule. Existing tests use synthetic scheduled fixtures. These are conservative implementation choices for the pilot; exceptional fixture corrections need a separate approved workflow. Default Phase 2 scheduling behavior remains unchanged outside explicitly enabled testing. Hosted CI pending; no owner's DB, secrets, mobile or release actions. Next: fixed-price staff/CSV enforcement, true concurrency testing and integration. Phase 3 HOLD.

## Phase 4A fixed pilot price checkpoint — 25 Dec 2026

Prior deadline checkpoint a27e5b1 passed 69 tests / 602 assertions on each DB, HTTP smoke and Windows readiness. Account 1 PR #14 adds shared price validation for staff player writes and roster CSV preview/confirmation. In explicitly enabled testing, every existing registered season-scoped price is frozen (not just players selected by a squad); newly registered prices must use exact nonnegative half-credit increments and freeze once written. The policy reuses the squad's exact decimal parser, compares integer units, reloads under the shared season lock and rejects mixed CSV batches before any write. Equivalent formatting and status/name edits are allowed; reimport is idempotent, different seasons independent, confirmation rechecks new registrations since preview. Ordinary Phase 2 setup outside the test gate remains unchanged. Treat enabling the draft gate as pilot activation for this checkpoint; final activation/correction workflow needs explicit review, and raw DB changes are not protected by this application-level policy. Hosted CI pending. No local DB/production/mobile changes; PR #15 separate. Next: true concurrent PostgreSQL transfer tests and integration. Phase 3 HOLD.

## Phase 4A real PostgreSQL concurrency checkpoint — 25 Dec 2026

Owner returned to one account; retain both separate draft branches until release review. Previous price checkpoint 3534cdb passed 70 tests / 653 assertions on each DB, HTTP smoke and Windows readiness. New CI-only PostgreSQL scenario uses committed synthetic fixtures, separate PHP HTTP-kernel workers authenticated with synthetic Sanctum token and a parent season lock; pg_stat_activity must confirm both workers waiting on the real SEASONS lock before release. Checks concurrent exact idempotency replay, competing same-version transfers (one 200/one 409), actual stored roster/version/allowance/deduction and audit consistency, invalid budget, and requests waiting through a real cutoff (both 409, no partial writes). Guard requires explicit CI opt-in, testing env and loopback fantasy_test PostgreSQL. Cleans only created rows; no owner database, no test gate changes. Hosted CI pending. Next: mobile contract integration and acceptance evidence, Phase 3 HOLD.

## Phase 4B mobile API adapter checkpoint — 25 Dec 2026

Backend ce8e78a passed 70 tests/653 assertions per DB and four standalone PostgreSQL race checks (same-key replay, competing versions, budget rejection, real cutoff wait), HTTP smoke and Windows readiness. Single owner now maintains both draft branches. Mobile PR #15 commit 40b1796 adds typed squad contract models, FantasyApi methods for GET/PUT squad, captain, transfer preview/commit, and a season/session-scoped controller that loads current round, full paginated roster and saved selection. It preserves versions, bench order, integer half-credit values, server quote/hash and one UUID for exact retries after uncertain transfer outcomes; stale rejection requires refresh. Existing fictional preview and normal browsing unchanged; no UI calls yet, no real persistence. [Mobile CI](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51735543577/job/159934219923): Flutter analysis and Flutter test steps passed; Android debug build running at checkpoint. Base mobile branch PHP and Windows checks passed. Evidence uses MockClient only, no real backend/device integration. Next: wire guarded authenticated squad UI and run disposable integrated tests. Phase 3 remains HOLD; no merge/deployment or owner database changes. Shared handoff updated only on PR #14 to avoid overlap with mobile PR #15.


## Phase 4B authenticated squad screen checkpoint — 25 Dec 2026

Single-owner workflow; draft PR #15 at 1c2588c connects the API adapter to a debug-only opt-in screen for the selected authenticated season (PHASE4_API_PREVIEW=true). Ordinary debug, profile and release navigation remains unchanged; the fictional preview is still separate. The editor restores server player IDs, prices, starting formation, bench order and leadership; validates position quotas and half-credit budget; supports selection/search, formation changes, same-position swaps and bench order, and submits initial or captain saves only after confirmation. Transfers show the server quote before confirmation; cancellation does not commit; timeout recovery retains the exact request and UUID, and locked/stale/expired state fails closed. Status and retry controls remain visible above the scrolling roster. No mock success or real credentials. New files: mobile/lib/squad_editor.dart, mobile/lib/squad_builder_page.dart, mobile/test/squad_builder_page_test.dart; additive navigation and mobile README. No path overlap with PR #14.

[CI run 51737062140](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51737062140): Flutter analysis and complete Flutter test suite passed after fixing a compile issue and scroll visibility regression; both DB suites and Windows readiness passed. Android debug build running at recording. New tests use synthetic MockClient data (restoration, captain confirmation, transfer quote/cancellation/exact retry, locked, unavailable and expired states). Previous mobile checkpoint 40b1796 completed all checks including APK. Backend docs checkpoint 4cca4e6 passed DB/Windows checks but its unchanged Android build failed resolving Kotlin 1.9.24 artifacts from Gradle repositories; do not mark full CI green for that commit. No live Laravel/Flutter integration yet, no local database, OAuth, gate or production changes. Next: disposable backend + Flutter HTTP contract integration, then device acceptance and Phase 3 gate review. Phase 3 remains HOLD; do not merge/deploy or enable persistence.


## Phase 4C disposable combined HTTP integration — 25 Dec 2026

Branch feature/phase4c-http-integration snapshots backend PR #14 (024ed3c) and exact mobile blobs from PR #15 (1c2588c), without merging either PR or changing their heads or develop. New isolated workflow starts PostgreSQL fantasy_integration, seeds two synthetic Sanctum users and 36 players / four clubs / two fixtures, runs a loopback-only PHP HTTP router, and uses the actual Flutter FantasyApi, SquadSession and SquadEditor against Laravel routes. A restricted test-clock file advances both client and server to exact deadlines (no production route/config changes); lost-response injection consumes a real successful server response before throwing, then retries the identical UUID. Audit verifies snapshot counts, versions, deductions and single transfer batch in PostgreSQL. Job cleanup deletes the ephemeral fixture/token directory; database is a disposable CI service. Normal flutter test skips the HTTP scenario unless explicitly enabled. No owner DB/OAuth/device work, no production persistence and no Phase 3 acceptance. Hosted CI evidence pending. Phase 5 scoring table and L1–L7 remain unavailable.

## Observed hosted verification — 25 Dec 2026

Code checkpoint bf0c0fc: [Phase 4 real HTTP integration run 51737740285](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51737740285) completed successfully, job 159941235851. Logs confirmed 36 synthetic registrations, 4 clubs, 2 fixtures, 2 ephemeral users; real Flutter HTTP scenario passed (1 integration test), PostgreSQL audit passed for exactly two complete 15-player snapshots and one transfer batch with no duplicate deduction. [Combined Phase checks run 51737740062](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51737740062): PostgreSQL and SQLite Pest suites, four concurrent PostgreSQL cases, Flutter analysis and standard Flutter tests, and Windows readiness passed; Android debug APK build still running at recording. Both source PRs remain unmerged; PR #16 draft is mergeable into the unchanged develop base, but not approved for merge. This evidence is host-side real HTTP with synthetic authentication and a deterministic test clock, not physical device or Google OAuth verification. No runtime gate changes or owner database changes; next task: isolated emulator UI verification and Phase 3 acceptance review, with scoring rule input still required before Phase 5.


## Phase 5A double-entry foundation — 25 Dec 2026

Owner requested preparation of next phase. Based on fully green combined draft PR #16 at 1f8743f, not the failed Android acceptance branch, and no earlier draft merged. Phase 4D PR #17 run 51738676456 failed during flutter test loading with VM service connection disposed; emulator scenario did not execute successfully and physical Google OAuth/approved roster remain unverified. Phase 3/4 acceptance HOLD. This Phase 5A draft implements test-only fixture-scoped operator entry and verifier reconciliation; disabled by default and hard-disabled outside Laravel testing. Distinct staff identities, roster/fixture snapshot, originals including explicit empty entries, order-independent multiset comparison preserving repeated events, versioned conflict resolutions with required reasons and immutable verified event counts. Reject cross-club/unregistered players, repeated totals and malformed occurrences, inconsistent total selections, missing resolutions, drift, self-verification after role changes, and stale or post-finalization edits. No staff Vue UI, live point calculation or publication, real match data or production migration run. A versioned scoring_rule_sets table is empty, with no approval/activation or scoring implementation. Section 4.1, 20 independent real match calculations and legal L1–L7 are still required; owner asked to supply or approve a separate proposal. CI pending. See docs/PHASE5-EVENT-CONTRACT.md. Next: verify CI, repair Android acceptance separately, staff keyboard UI and approved scoring interface after rules are supplied. No owner's database/OAuth changes.

## Observed CI evidence — 25 Dec 2026

Code revision d345e24: [Phase checks run 51740231620](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51740231620), backend job 159949182099: 75 passed / 746 assertions on PostgreSQL and on SQLite, including all five new MatchEventEntryTest cases; all four real PostgreSQL transfer race cases passed. Windows readiness, Flutter analysis and tests passed; unchanged Android debug APK build running at recording. [Phase 3 HTTP smoke](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51740231588) and [Phase 4 real HTTP integration](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51740231599) both passed. Draft PR #18 targets the PR #16 integration branch and is mergeable without conflicts, but not approved for merge. Device acceptance PR #17 remains failed (Flutter VM service disconnected before test load). Section 4.1 scoring points and independent 20-match evidence are still missing. No live scores, staff entry UI, physical device/OAuth verification or production changes.


## Phase 5B — staff event workspace (draft)

Added role-gated fixture selector, blind operator draft/seal screen, verifier originals, resolution audit, and finalization controls. See docs/PHASE5B-STAFF-WORKSPACE.md. Test-only gate remains intact; no scoring or live database changes. Local Node helper tests: 5 passed; CI and manual browser acceptance pending at implementation; Phase 3/4 acceptance and approved Section 4.1 scoring rules/20-match evidence remain outstanding. Next: review CI and browser acceptance before scoring work.


## Phase 5C — Approved scoring foundation (draft)

Owner adopted NF-SCORING-v1.0 recommended proposal (GK +10, regular saves, defer POTM/advanced defensive metrics/chips). Pure immutable rule snapshot, player match and gameweek calculators, unit tests and independent synthetic comparator; no activation, persistence, staff/mobile endpoint or publication. See docs/PHASE5C-SCORING.md. Explicit complete context required: existing match event tuples alone cannot establish relevant concessions or match completeness. CI pending at implementation (PHP unavailable locally). Phase 3/4 gates and reconciliation, 20 real-match evidence, supplemental facts and scoring acceptance remain outstanding. Branch feature/phase5c-scoring-engine stacked on PR #19. No local owner data or OAuth changes.

## Phase 5D — supplemental scoring facts (draft checkpoint)
- Branch: feature/phase5d-scoring-facts, stacked on feature/phase5c-scoring-engine. New migration only for independent fact records; no user's local DB changes.
- Test-only JSON entry/preview, role separation, immutable two-report agreement, verified goal/assist reconciliation, explicit concessions and regulation disposition. No publication or persistent calculated points; disagreement holds.
- See docs/PHASE5D-SCORING-FACTS.md and ScoringPreviewTest.php. Phase 5C CI observed 82 backend tests / 891 assertions per database; this checkpoint's CI must pass independently. Local PHP/Docker not available in agent workspace.
- Outstanding: UI, official-source evidence, versioned disagreement reconciliation, 20 real matches, ledger and gameweek integration. Phase 3/4 gates remain HOLD. Do not merge or enable production.

## Phase 5 scoring evidence audit — independent draft checkpoint

Branch feature/phase5-scoring-evidence-audit is stacked on PR #21. Adds offline CLI batch comparison, a synthetic sample, and unit/CLI regression tests; no scoring engine, API, staff UI, database, deployment or Android workflow changes. Checks approved rule hash, linked goals and concessions via SupplementalFacts, full per-player expected values, distinct match IDs and source locators, and evidence metadata separation. Candidate arithmetic target requires 20 matching official-labelled cases with zero discrepancies, but does not establish actual source validity/independence, so acceptance_gate_cleared is always false. See docs/PHASE5-SCORING-EVIDENCE-AUDIT.md. Synthetic data only; zero real-match evidence obtained. PHP unavailable in current workspace; existing hosted Pest suites must verify the new tests. No merge or production activation; prior phase gates remain HOLD.


## Phase 4D Android acceptance draft — 25 Dec 2026

Dedicated branch feature/phase4d-android-acceptance based on PR #16 at 1f8743f (host HTTP and Phase checks both passed). The test-only Android job provisions an API 35 x86_64 emulator and isolated PostgreSQL fantasy_integration, uses adb reverse to reach the loopback CI-only Laravel router, and launches the actual SessionGate, BrowsePage, and SquadBuilderPage using the existing session-restore seam with an ephemeral synthetic Sanctum token. UI taps select a season, 15 players, captain/vice, save and restore, update leadership, review/cancel/confirm three transfers, and lock after exact server deadlines; PostgreSQL audit checks two complete snapshots and exactly one batch. The Android clock control path is restricted to the test router (not Laravel routes), explicit CI Android opt-in, loopback and ephemeral primary token, with two fixed forward-only transitions. The SDK integration_test dependency and target are copied only into the disposable runner checkout, not the production pubspec or lockfile; test defines/token are private temporary data and no APK is uploaded. No actual Google sign-in, physical phone, production or owner's DB changes. Hosted emulator execution pending; do not claim device acceptance or merge. Phase 3 HOLD; scoring section 4.1 and legal L1–L7 remain missing.

## Phase 4D Android instrumentation recovery — 25 Dec 2026

Original [Android acceptance run 51738676456](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51738676456) built and installed the debug APK but failed before any test ran: Dart VM getVersion (-32000), Service connection disposed. Root cause of transport loss is not established. PR #21's latest Phase checks, Phase 3 HTTP and Phase 4 HTTP workflows passed independently. To avoid overlapping scoring work, feature/phase4d-android-instrumentation-fix is stacked on PR #17 only; the original Dart scenario, emulator, guarded database, clock, API and PostgreSQL audit are preserved. CI-only setup uses AndroidJUnitRunner/FlutterTestRunner to avoid reliance on the host Dart VM service connection (Flutter 3.29 SDK documentation: https://flutter.googlesource.com/mirrors/flutter/+/refs/heads/3.29/packages/integration_test/). Fresh JUnit results must identify the full scenario, and the database audit must still pass. On failure, report a bounded crash buffer with the synthetic token redacted. No test APK upload or production app dependency/configuration change. Android and Flutter tooling unavailable in agent workspace; hosted execution pending. Do not merge or claim acceptance until evidence passes; real Google OAuth, physical device, and Phase 3/4 gates remain HOLD.

Local checks passed: Bash syntax, disposable setup safety guards (missing CI, opt-in or DB), generation of instrumentation runner, and report checker rejection of absent/failure/error/skipped results with acceptance of the expected successful scenario. Hosted Android execution remains pending.

## Android instrumentation dependency alignment — 25 Dec 2026

[Run 51773221340](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51773221340) on PR #22 built the application but failed at :app:checkDebugAndroidTestAarMetadata before UI execution. Gradle's consistent resolution pinned JUnit 4.12, AndroidX runner 1.2.0 and AndroidX rules 1.2.0 via Flutter 3.29.3 integration_test, conflicting with our newer test-only requested versions. Align the ephemeral instrumentation dependencies to those exact resolved versions; no normal app or lockfile changes. The original UI assertions, guarded clock, result checker and PostgreSQL audit remain intact. Backend 70 tests / 653 assertions passed independently on each database, four concurrency checks passed, Windows readiness and Phase 4 real HTTP passed on the prior commit. New hosted Android job required; original VM transport failure and Android acceptance still unresolved. No merge or runtime activation.

Local verification passed: exact dependency pins, Bash syntax, generated instrumentation class, and non-CI/incorrect DB guards. Full Gradle resolution and emulator execution require the hosted workflow.


## Combined Phase 4D / Phase 5 verification checkpoint

Branch feature/phase5-verified-integration combines exact reviewed draft heads PR #22 (ec9a906) and PR #23 (5b2b78b) without merging either into develop. Preserves both histories; only the overlapping handoff/progress appendices were reconciled, and the Android workflow now targets this integration branch too.

- PR #22: [Android acceptance run 51774921081](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51774921081) passed the native instrumentation UI scenario with synthetic authentication and the isolated PostgreSQL audit (36 registrations, four clubs, two fixtures, two users, two complete snapshots and exactly one transfer batch). This supersedes earlier pending/failed emulator entries, not the real-device or Google OAuth gates. Previous independent Phase checks passed 70 tests / 653 assertions per DB.
- PR #23: [Phase checks run 51776041851](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51776041851) passed 93 tests / 987 assertions on each SQLite and PostgreSQL, four transfer concurrency cases, mobile checks/debug APK, and Windows readiness; Phase 3 and Phase 4 HTTP workflows also passed. Evidence audit remains synthetic; zero of 20 real-match cases accepted.
- Combined head: fresh hosted Phase checks, Phase 3/4 HTTP, and Android acceptance required. Results pending; prior individual green runs do not prove combined acceptance. No runtime gate changes, local owner database actions, credentials, deployment, or main/develop changes. Real Google OAuth/device acceptance, divergent local Phase 4 migration reconciliation, official match evidence, and publication remain HOLD. Next: check combined CI and review before any merge.


## Mobile interface refresh (draft) — 25 Dec 2026

Branch feature/mobile-ui-refresh, based on the combined verification checkpoint PR #24 (3ad91d2), whose four hosted workflows passed. Owner requested a more engaging football-first interface. Reference: official Fantasy Premier League squad and matchweek navigation patterns (https://www.premierleague.com/en/news/4680259/whats-new-in-202627-fantasy-more-ways-to-view-your-squad). Nepal Fantasy uses an original navy/teal/amber palette and generic jersey icons rather than copying proprietary artwork or layout. Overview, Matches and Roster destinations reuse the same season and requests; Squad destination and existing entry button remain available only under the existing authenticated debug preview. No deadline is manufactured; empty schedule has explicit refresh. Search, filters, paging, retry and session guards preserved. Improved fixture cards, player cards, sign-in hero and pitch presentation. Added a compact-phone navigation regression test, preserving original Android instrumentation selectors, and added the branch to guarded Android CI. No dependencies, API, schema, rules, owner data, real assets, deployment or production gate changes. Hosted validation and actual visual review pending (Flutter/Android SDK unavailable locally). Future scoring, ranks and leagues omitted until implemented and approved. Next: review CI, test emulator appearance and verify visual accessibility before merging.


## Football-first mobile experience (draft) — 25 Dec 2026

Branch feature/mobile-fantasy-experience is stacked on UI draft PR #25 (e22c069); no other branch overwritten. Owner asked for comparison with Team11 Nepal, FPL and other fantasy apps. References: Team11 match-first steps https://team11nepal.com/how ; FPL pitch/list and squad context https://www.premierleague.com/en/news/4680259/whats-new-in-202627-fantasy-more-ways-to-view-your-squad ; UEFA matchday and squad management https://www.uefa.com/uefachampionsleague/news/025f-0fd4b42cc0a7-74498b7df63b-1000--uefa-champions-league-fantasy-football-rules-2022-23/ . These inform navigation, not imported assets, visual copies, contest mechanics or business rules.
- Distinct overview with matchweek, compact fixture preview, season roster count from existing API metadata, real navigation cards, and authenticated debug-only squad CTA; separate Match schedule and Player market. New generic monogram team tiles and read-only player details with matching club fixture IDs, no fake points/form/rank. Squad editor gains actual budget/selection progress, position quota chips and roster icons; preserves existing keys, captain, bench, transfer review and lock safeguards. No changes to backend, API wire contract, pricing or rules. No owner DB/credential changes.
- Updated prior browse tests for explicit navigation and player details. Added opt-in visual-preview test rendering five PNGs from actual Flutter widgets and fictional mock HTTP; separate CI uploads only these synthetic PNGs (no credentials, app builds or tokens). Existing Android integration workflow also targets this branch. At implementation prior PR #25 HTTP and backend/Windows jobs passed, mobile build and Android acceptance still running. New CI and visual output pending; no SDK available locally. Review images and check all tests prior to merge. Physical device, live OAuth and scoring evidence gates unchanged.


UI verification follow-up: first hosted run 51780077508 passed backend and Windows, Flutter analysis, and 48 widget/unit tests; one old browse test failed because it still scrolled the overview for a player after the roster moved into its own destination (two opt-in tests skipped). Update that test to navigate to Roster before asserting the same player; no behavior or assertions removed. Independent visual preview run 51780077557 passed and published five synthetic PNGs; Phase 4 HTTP passed. Fresh combined checks pending after this test-only fix.


## Backend schedule correction — 25 Dec 2026 (draft)

Branch feature/backend-fixture-schedule from feature/mobile-fantasy-experience (fcd5193). Added authenticated read-only GET /gameweeks and GET /fixtures with season scope, pagination and explicit cutoff/kickoff classifications. Locked weeks and their upcoming fixtures remain visible without reopening deadlines; /gameweeks/current unchanged. New MobileScheduleController, routes, MobileScheduleTest, OpenAPI entries and docs/MOBILE-SCHEDULE-API.md cover the owner-observed failure, UI handoff, OAuth/transfer audit and divergent local schema. Added branch to existing Android acceptance workflow. No Flutter, migrations, credentials, source data or feature-gate changes. Local PHP/Composer/Flutter unavailable; hosted tests pending at implementation. Keep draft until CI/review. Account 2 can consume the additive reads in a separate UI change; real OAuth/device evidence and local schema reconciliation remain HOLD. No merge or local cutover without owner approval.
