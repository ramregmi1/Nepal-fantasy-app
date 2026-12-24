# Nepal Fantasy | Phased coding prompts
Based on the Laravel + Vue POC plan v1.1, 8 December 2026

Save this file in the project root. In a coding agent with repository access, start with the command below. Replace 0 with the next phase number only after reviewing the previous result. Alternatively paste the master prompt and one phase together. Dates are targets. Carry unfinished work forward and shift later dates without overlapping POC weeks.

> Read Nepal-Fantasy-Prompts.md. Apply its master prompt and execute Phase 0 only. Record the evidence and stop at the phase check.

## Master prompt

You are the lead engineer for Nepal Fantasy, a free Android fantasy football app for Nepali competitions. Inspect the repository, project instructions and previous handoff first. Implement the selected phase fully, including working code, migrations where needed, tests and documentation. Preserve unrelated changes. Use existing conventions and compatible pinned dependencies. For operational phases, prepare the tools and run the authorized steps. Never claim external actions, real device tests or human approvals without evidence.

Use a single Laravel application on PHP 8.3 with PostgreSQL, Redis, queues and Horizon. Build the staff UI in Vue 3, Inertia, Vite and Tailwind. Build the mobile client in Flutter for Android. Use Google sign-in, staff web sessions, Sanctum device tokens, JSON REST under /api/v1 and OpenAPI. Keep business validation and authorization in Laravel. Store instants in UTC and display deadlines in Asia/Kathmandu. Use manual match data and two independent operators. Keep all play free. Exclude payment flows, wallets, wagering, prizes and phone verification from the POC and pilot. Defer chips, sponsors and mini-leagues until after G2.

Read approved product rules before implementing them. The supplied plan omits main-plan section 4.1, L1–L7 and precise squad constraints. Never infer scoring values, budget, roster size, position quotas, club caps, captain effects, transfer allowances, penalties or tie rules. Request the relevant missing inputs when needed. Continue independent work within the phase. Isolate clearly labelled synthetic fixtures to tests and local demos. Keep incomplete rules disabled for real users.

For every phase, run relevant automated tests and builds, fix failures and update docs/progress.md. Record changed files, commands, observed results, outstanding inputs, manual steps and evidence links. Report PASS, FAIL or BLOCKED against each check. Only advance on verified success. Keep credentials out of code, logs and reports. Use disposable databases for destructive tests. Obtain authorization before external invitations, spending, store submissions or public rollout.

## Phase 0 — Prepare the project | Before 14 Dec 2026

Create docs/decisions.md, docs/inputs.md and a dated milestone checklist. Inventory the repository and toolchain. For an empty project propose backend/ for Laravel including Vue, mobile/ for Flutter and docs/ for shared contracts. Record actual paths for an existing project.

Prepare a collection sheet with owner, due date, status and evidence for each item.

- Product owner supplies the test competition, roster and fixture sources by 18 Dec, approved squad rules before week 3, section 4.1 and two independent hand calculations for each of 20 real matches before week 5. Request L1–L7 with the Google-login amendment and a Nepali lawyer's review.
- Engineering confirms the Android package ID, Google web and Android clients, redirects, debug/release/Play signing fingerprints, staff allowlist, Firebase, hosting, backup destination and Play Console access. Record configuration names only.
- Operations recruits two operators, assigns verifier and admin responsibilities and prepares 20 internal testers. Track the Sportmonks trial separately from manual POC data.
- Track actual quotes against the planning estimate of NPR 9.1 lakh plus 10% contingency, approximately NPR 10 lakh total.

**Check** — Every dependency has an owner and due phase. Distinguish pending future inputs from week 1 blockers. Provide the exact next command to begin week 1.

## Phase 1 — Foundation and staff login | 14–18 Dec

Scaffold Laravel and the Inertia admin shell. Provide reproducible local setup, environment template, PostgreSQL, Redis, Horizon, Sanctum, Pest, frontend build and GitHub Actions on every push. Organize modules for Auth, Competitions, Players, Fixtures, Squads, Gameweeks, Events, Scoring, Leaderboards, Notifications and Admin.

Create migrations for users, devices and staff access. Document relationships and migration order for the remaining tables introduced below. Implement A1 with Google login, verified email allowlist, explicit admin/operator/verifier policies, session renewal and logout. Deny unassigned staff access. Provide a safe initial admin setup command.

**Check** — Boot from a clean checkout. Run migrations and CI. Test approved login, denied login, role boundaries and logout. Confirm an actual approved staff member can enter the admin site and record CI evidence.

## Phase 2 — Competition setup | 21–25 Dec

Implement competitions, seasons, clubs, players, gameweeks and fixtures with keys, indexes and constraints. Build A2 and A3 for creation, editing, search and CSV import. Include a sample CSV, stable source IDs, preview, row errors and transactional import. Preserve player position, price and active/injured status. Prevent duplicate imports, cross-season references and fixtures where both clubs are identical. Show Nepal time when entering and reviewing deadlines.

**Check** — Import the selected competition twice and reconcile club and player counts against the source. Verify invalid rows cause no partial writes. Confirm 18:00 Kathmandu displays correctly after saving as 12:15 UTC on the same date. A synthetic roster cannot satisfy the real data check.

## Phase 3 — Mobile API and first Android flow | 28 Dec–1 Jan 2027

Implement POST /auth/google and /auth/logout. Verify Google ID tokens with a supported library including signature, issuer, audience and expiry. Identify accounts by Google subject. Issue one Sanctum token per device and revoke only the current token on logout. Store it securely on Android.

Implement GET /competitions, /gameweeks/current and /players with deadline, fixtures, position, club, price and form. Build PUT /squad and a shared server validator using approved constraints. Document authentication, examples, pagination and validation errors in OpenAPI. Publish the spec to the team and provide a runnable Postman collection.

Create Flutter sign-in, competition selection and searchable player list with loading, empty, retry and expired-session states. Configure Android OAuth for each signing environment.

**Check** — Run API, Postman, Flutter analysis and widget tests. Verify invalid tokens, device logout isolation and illegal squad rejection. Demonstrate Google sign-in and player browsing on a physical Android phone.

## Phase 4 — Squad builder and deadlines | 4–8 Jan

Implement squads, squad_players and transfers. Add GET /squad for restoring saved selections, PUT /squad/captain and POST /transfers. Document GET /squad as a proposed addition to the original API. Enforce ownership, distinct eligible captain and vice-captain, budget, positions, club limits and transfer rules on the server. Apply changes atomically, prevent duplicate transfer retries and preserve gameweek snapshots for scoring.

Build Flutter selection, budget and position counters, captain choices, transfer preview, confirmation and locked view. Show remaining free transfers, Nepal deadline and actionable server errors. Refresh after rejected changes.

**Check** — Save and reopen a legal squad on Android. Test each illegal case, simultaneous transfers, retries and writes before, at and after the deadline. Default to locking at the deadline unless approved rules specify otherwise. Verify past snapshots remain unchanged.

## Phase 5 — Double entry and scoring accuracy | 11–15 Jan

Build A4 and A5 using match_events with entered_by and entry_round, event_conflicts and versioned scoring_rule_sets. Support keyboard entry for goals, assists, yellows, reds, own goals, missed and saved penalties, minutes played and saves. Hide the first submission from the second operator. Require distinct identities. Compare normalized submissions including repeated events, missing rows and changed values. Let a verifier resolve every difference with a reason and preserve both originals.

Implement a pure PHP scoring interface receiving one match's event array, required player context and an immutable rule snapshot. Return per-player totals and a rule breakdown. Load versioned rules outside the engine. Map every approved section 4.1 rule to tests. Use the same engine for staff previews. Provide a JSON fixture schema, importer and comparison command that prints match, player, expected and actual values.

**Check** — Verify blind entry, duplicate event handling and conflict resolution. Compare all 20 real matches against independently hand-calculated, reconciled outputs with zero differences. Never generate expected values from the engine. Block user-facing points until this passes.

## Phase 6 — Finalisation and live rankings | 18–22 Jan

Build A6. Require two submissions and zero unresolved conflicts before locking events. Queue scoring after commit. Store separate provisional and final player_match_points, rule versions and revisions. Replace previous results on retries, remove stale rows and prevent old jobs overwriting newer corrections. Recalculate affected gameweek squads from snapshots and persist leaderboards in PostgreSQL. Maintain rebuildable Redis sorted sets. Restrict reopening to admins, record reasons and mark corrected results visibly.

Implement GET /points/live, /points/history and /leaderboards/global. Build Flutter player breakdowns, gameweek history and rankings. Poll every 30 seconds during active matches while the app is foregrounded. Show provisional, final and corrected states with update times.

**Check** — Measure finalisation to visible squad and ranking updates within 60 seconds. Repeat the job twice without changing totals. Correct one event and verify all affected views. Rebuild Redis from database records and compare ranks.

## Phase 7 — Notifications, moderation and offline use | 25–29 Jan

Implement notifications and activity_log. Register and rotate FCM device tokens, handle Android permissions, schedule deduplicated deadline reminders and results, and clean up invalid tokens. Build A7 for user search, suspension, duplicate-device review and announcement preview with recipient count. Enforce suspension on existing sessions. Build A8 with actor, time, before/after values and correction reasons. Protect audit records from ordinary editing.

Cache the last successful account-specific reads, display freshness and disable offline writes. Clear private data on logout or account change. Add redacted error tracking and crash-free session measurement. Instrument entry time, verification time, mismatch count and post-publication corrections per match.

**Check** — Deliver a reminder to test phones. Open the app offline after restart, reconnect and refresh. Verify account isolation, suspension, audit history and a test error in monitoring.

## Phase 8 — Staging and G1 | 1–5 Feb

Prepare staging on a 4 CPU, 8 GB Mumbai or Singapore server with Nginx, TLS, PHP-FPM, PostgreSQL, Redis, supervised Horizon workers and the Laravel scheduler. Document deploy, health checks, migration precautions and rollback. Configure nightly off-server backups and restore one into an isolated database. Verify counts and representative scores.

Build a signed Android App Bundle. Confirm Play signing configuration and Google login from the internal track. Coordinate 20 internal testers, run the full match workflow, triage defects and rerun failed scenarios. Produce docs/G1.md with evidence per check.

**G1** — All eight weekly checks pass, all 20 golden matches have zero errors, no critical bug remains open and one restore has been verified. Record a hold decision for any missing evidence.

## Phase 9 — Invited Android pilot and G2 | By 26 Feb

After G1, prepare a cohort of 100 invited Android testers and run at least two match rounds. If live matches are unavailable, use recorded National League or B-Division matches and label replays. Keep independent double entry. Produce a per-match CSV with fixture ID, entry minutes, verification minutes, mismatch count, corrections after publication and evidence of two distinct operators.

Report unique invited testers who saved a valid squad divided by 100, and crash-free sessions divided by all measured pilot sessions. Include raw counts, telemetry gaps and observation dates. Estimate staffing from observed operator minutes and overlapping fixtures.

**G2** — Require at least 70 of 100 squad completions, at least 99% crash-free sessions, two or more rounds, two operators on every finalised match and recorded operator times. Produce docs/G2.md with pass or hold, fixes and retest plan.

## Phase 10 — MVP expansion | Mar–Jun 2027

After G2, implement the following increments one at a time. Give each its own migration, API contract where relevant, tests and rollback instructions. Stop at missing provider rights, rules or approvals for the affected increment.

1. Compare Sportmonks trial coverage and licensing with requirements. Build an EPL adapter for the selected provider. Replay imports and corrections without duplicates. Preserve manual Nepali workflows.
2. Add NPL cricket using approved sport-specific events, rules and independently reviewed examples. Rerun all football golden tests.
3. Implement POST /mini-leagues, POST /mini-leagues/join and GET /leaderboards/mini/{id}. Test membership privacy and ranks against global totals.
4. Add approved sponsor banners and an iOS Flutter build. Verify sign-in and notifications on iOS. Keep prize entry disabled.
5. Evaluate Reverb against measured polling capacity and user feedback. If justified, implement reconnect and polling fallback.

**Check** — Demonstrate each released feature with regression evidence. Document deferred items and reasons. Require legal review of L1–L7 before launch. Require phone verification for prize entrants before any future sponsor-funded prize contest.

## Phase 11 — Closed beta | 1–25 Jul 2027

Prepare 500 beta users. Agree on measurable latency targets before testing. In an authorized test environment simulate 20,000 users with realistic browsing, deadline writes, 30-second polling and match finalisation. Record percentile latency, error rate, queue lag, rescore duration and resource use. Tune and repeat. Prepare store listings, privacy disclosures and review builds for submission by 26 July.

**Check** — Report measured results against targets, outstanding risks and submission evidence. Consider Rust only if a gameweek rescore exceeds 60 seconds, live queue lag exceeds two minutes or tuned and cached performance misses the 20,000-user target. Port and pass the golden suite before replacement. Split deployments only for measured admin/API contention. Add Next.js only for search-visible public pages or marketing beyond a landing page.

## Phase 12 — Public launch | Target 6 Aug 2027

Review the main product launch plan, legal sign-off, store approval, beta findings, current restore evidence, monitoring and operator coverage. Rehearse rollback and a published-score correction. Assign incident owners, define pause thresholds and prepare a staged release checklist. With explicit release approval, roll out in stages and verify login, squad saves, deadline locks, scoring, leaderboards and notifications after each stage.

**Check** — Publish an internal launch report with actual rollout status, observed metrics, incidents and remaining actions. If any essential approval or release condition is missing, record HOLD and the exact evidence needed to resume.
