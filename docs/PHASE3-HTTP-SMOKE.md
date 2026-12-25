# Phase 3: HTTP/Postman smoke verification

## Observed results — 24 Dec 2026

- Branch: feature/phase3-api-smoke (based on develop merge a8e03350f6e3d0cd3ef372b11814410661b207b8).
- Tested code commit: 57898c2ea0dac2bca8002fb081c48fd478ef77a6.
- [GitHub Actions HTTP smoke job](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51522497026/job/159229405032): **PASS — 14 requests, 17 assertions, zero failures**; one collection iteration, 731 ms observed duration.
- The previous backend PR #1 was merged into develop. Its PostgreSQL/SQLite tests passed 30 tests / 200 assertions each.
- This run exercises a real local HTTP Laravel server using Newman 6.2.1. It is not a live Google OAuth or physical Android test.

## What was verified

A fresh disposable SQLite database is migrated, seeded with fictional teams, seasons, players and two short-lived test-device Sanctum tokens. The CLI fixture guards against non-testing environments, unexpected database paths and pre-existing data. No production endpoint or authentication bypass is added.

The Postman collection checks:

1. Unauthenticated mobile route rejects access.
2. Unconfigured Google sign-in returns 503 (not successful Google sign-in).
3. Competition/season selection, nearest upcoming gameweek among past and later competitors, fixture, UTC/Nepal deadlines, player filter, pagination and form. The competing-gameweek fixture is a review follow-up pending new CI evidence.
4. Missing season, duplicate and cross-season player IDs fail validation.
5. Structural squad input returns 503 until approved fantasy constraints exist.
6. Logging out one device revokes only its token; the other device remains authorized and is then revoked independently.

All 14 requests use the actual REST route, and all three data assertion groups passed. The separate full Postman collection for live Google OAuth remains available in docs/nepal-fantasy.postman_collection.json.

## Run locally

Prerequisites: PHP 8.3, Composer, Node 24, Bash, curl, SQLite PHP driver and backend dependencies. On a development checkout:

    cd backend
    composer install --no-interaction --prefer-dist
    bash tests/Smoke/run.sh

The script generates a new temporary SQLite file and environment JSON; selects an OS-assigned loopback port per invocation; confirms its own directly managed PHP server has bound before making requests; runs the pinned Newman CLI via npm; removes the environment file, database and server on exit. A bind collision fails safely with startup diagnostics. The updated CI workflow runs two independent invocations concurrently; the historical results above apply to the original runner until the new CI completes. No real .env is changed; no test token or database should be committed, logged, or exported. The CI smoke workflow is separate from existing Phase checks, avoiding changes to the mobile job.

## Remaining owner/engineering decisions

- Select the initial real competition and provide authorized source files or verified data for clubs, players, prices, fixtures and deadlines.
- Confirm final Android application ID and signing fingerprints; configure mobile Google OAuth server client ID, approved Android authorized parties, staff OAuth/allowlist and appropriate staging URL privately. Never share client secrets or bearer tokens in a public issue or commit.
- Approve squad size, budget and currency/price unit, position quotas, club cap, captain/vice-captain eligibility, deadline rules, transfer allowances/penalties and scoring rules before Phase 4. If available provide the main plan's missing section 4.1 and legal rules L1–L7.
- Perform physical Android and live Postman sign-in/browsing with approved test credentials only.
- Review integration pull requests, then reassess the Phase 3 gate. Do not implement Phase 4 or enable squad writes while approvals are missing.

## Approved selection validation follow-up — 25 Dec 2026

The full 15-player synthetic squad and ordered XI/bench now exercise the approved selection rule validator over HTTP. A duplicate roster, foreign roster, or bench captain returns 422; an otherwise legal roster returns 503 because nothing can be saved. This replaces the historical structural-only smoke case above. All tokens and records remain disposable. Hosted CI evidence for this follow-up is pending.
