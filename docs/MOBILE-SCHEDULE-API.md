# Mobile schedule correction and compatibility audit

Branch: feature/backend-fixture-schedule, based on feature/mobile-fantasy-experience at fcd5193. No Flutter changes, migrations, data edits, credential changes or feature activation.

## Reproduced condition

Owner-provided local evidence: 36 players, four clubs, two fixtures and one synthetic gameweek. On 25 Dec 2026 at 12:41:17 UTC (18:26:17 NPT), the gameweek deadline (10:45 UTC / 16:30 NPT) had passed. Kickoffs were 12:15 and 13:15 UTC (18:00 and 19:00 NPT). The original current endpoint correctly returns data null; one match is still scheduled in the future. An unauthenticated JSON 401 on /competitions indicates HTTP reachability and protected routing, not live Google authentication.

## New endpoints

Use the same mobile Sanctum bearer session and Accept: application/json as /players. Both require a valid season_id; optional page (default 1, max 100000), per_page (default 25, max 100). Response envelope: {data: [...], meta: {current_page, last_page, per_page, total}}. Empty pages return 200 with an empty array. Invalid scope/filter/pagination returns 422; absent or unacceptable token returns 401; existing 120/minute authenticated throttle applies.

- GET /api/v1/gameweeks?season_id=1 — all weeks in the chosen season, ascending deadline then ID. Optional deadline_status=open or locked. Each row: id, season_id, name, deadline (ISO UTC), deadline_nepal (ISO +05:45 for Nepal), deadline_status (open strictly before scheduled deadline, locked at or after).
- GET /api/v1/fixtures?season_id=1 — all fixtures, ascending kickoff then ID, independent of the edit deadline. Optional gameweek_id (must belong to the season) and kickoff_status=upcoming or kickoff_passed. Each row: id, season_id, gameweek_id, kickoff (ISO UTC), kickoff_nepal, kickoff_status, home and away ({id, name}), gameweek (the same metadata as a gameweeks row). A kickoff exactly at server time is kickoff_passed, not inferred live or finished.

Current-gameweek response and semantics are unchanged. Use it for next editable deadline display, not as the sole schedule data source. Account 2 can load fixtures and gameweek history independently from it. Do not present open as authorization to edit a squad: deadline schedule validity, snapshot state, sequence, server locks, feature gates and version checks still govern mutations. No scoring, results or ranking are inferred from kickoff or deadline. All schedule queries are reads (normal Sanctum token-usage bookkeeping may occur), not deadline finalization.

## Google authentication audit

- Mobile exchanges a signed Google ID token, installation UUID and paired monotonic login_attempt/login_nonce. Flutter retries the same pair; the server serializes by Google subject and replays only an active identical token, not a revoked/expired token. Email collision fails 409 rather than merging by email.
- Signature verification uses Google HTTPS JWKS, RS256 and cached validated keys. Issuer, exact configured mobile audience, optional authorized party allowlist, integer expiration/issued-at, subject and verified email are checked. Missing configuration/provider outage returns 503; invalid token returns 401. The five-minute JWKS cache does not refresh immediately on unknown key ID: key rotation can temporarily reject a valid fresh ID token. Consider a bounded, rate-limited refresh in a separate authentication review; no verification bypass or credential changes here.
- Backend GOOGLE_MOBILE_SERVER_CLIENT_ID must equal Flutter GOOGLE_SERVER_CLIENT_ID (Mobile Server Web OAuth client, not Staff Local or Android ID); GOOGLE_MOBILE_AUTHORIZED_PARTIES lists trusted additional Android client IDs where azp differs from aud. Staff web secret is not a mobile credential. Verify package ID, debug/Play signing SHA-1 and Google consent/test user separately. Do not print or share tokens or secrets.
- Protected routes use auth:sanctum plus RequireMobileToken (mobile: token name and explicit mobile ability, not staff cookies or wildcard-only tokens); logout revokes only current token. Existing signed-token, negative claims, device retry, expiry, provider recovery, web-session and logout tests remain part of CI. New schedule tests exercise the same bearer guard. Live Google exchange, device network reachability and the owner's credential values have not been verified from this workspace.

## Transfer contract audit

Base branch Flutter and Laravel agree on GET /squad (optional gameweek_id), PUT /squad for initial selection, PUT /squad/captain, POST /transfers/preview and POST /transfers. The payload is expected_version, season_id, gameweek_id, full player/starter/reserve/ordered bench IDs, captain_id and vice_captain_id. Preview and commit include explicit replacements; commit adds preview_hash and idempotency_key. Preview is read-only; commit revalidates and exact retries return original results, stale/locked/nonsequential requests fail 409. The Flutter parser checks scope and version. The backend remains hard-disabled outside explicit testing configuration, so ordinary local squad persistence/preview/commit are not enabled and 503 is expected by design (initial PUT still validates first). No changes in this PR to those handlers or gates.

The owner's backup/phase4-local-checkpoint at 0e405f6 instead exposed only POST /transfers (preview flag/request_id/revision) and a different squad schema (squad_snapshots versus squad_gameweeks/transfer_batches). A newer mobile build against that local server can encounter 404, 422 or incompatible response shapes. A route alias would not resolve the migration/contract conflict. Do not apply the newer migrations to the owner's existing database or change branches while the live Compose bind mount points there. For acceptance use a separate reviewed checkout and disposable PostgreSQL/Compose project/port; owner database reconciliation and any cutover require approval.

## Verification

New MobileScheduleTest reproduces the owner's clock/data pattern using synthetic fixtures, tests exact cutoff, kickoff status, stable paging, scope isolation, invalid requests, empty results, bearer permissions and no gameweek/fixture/squad/transfer changes. Existing Google/transfer suites and Phase 3/4 HTTP workflows cover unchanged contracts. Android acceptance is also enabled for the new branch; no UI changes. Local PHP/Composer/Flutter not installed in this workspace; hosted CI required. Do not mark real OAuth, physical device, real match evidence or Phase gates as passed from these synthetic checks.
