# Phase 3 backend verification — 24 December 2026 (Nepal time)

## Status

Backend source and automated test gate: **PASS** on the backend code commit below. Overall Phase 3: **HOLD**. This is not production approval.

- Repository: https://github.com/ramregmi1/Nepal-fantasy-app
- Branch: feature/phase3-backend-verification
- Target: develop
- Phase 3 baseline: 9d31cb217c3334421a4647c9cf558ad220141c3b
- Tested backend commit: 0ed1827c0a07d4bf6025784295cd47e5e0d995e9

## Observed execution

| Check | Result | Evidence |
| --- | --- | --- |
| Baseline backend Actions job | PASS — 23 tests, 151 assertions | [job 159224895611](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51521105905/job/159224895611) |
| Updated Composer validation and install | PASS | [job 159226088505](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51521479868/job/159226088505) |
| Updated Vite build and PostgreSQL migrations | PASS | Same job |
| PostgreSQL 16, disposable fantasy_test database | PASS — 30 tests, 200 assertions | Same job, Backend tests (PostgreSQL), 3.62s |
| SQLite in-memory, disposable database | PASS — 30 tests, 200 assertions | Same job, Backend tests (SQLite in memory), 2.53s |
| Current OpenAPI route contract / Postman request paths | PASS — static comparison only | Six methods/paths matched; no successful live Postman run claimed |
| Local workspace PHP runtime | BLOCKED — no PHP/Composer/Docker installed | Runtime tests executed in GitHub Actions instead |
| Live Google OAuth, approved roster and physical device | BLOCKED | Product/engineering inputs needed |

The CI suite includes a database verification test that confirms the requested driver and disposable database are actually used. All tests include Phase 1/2 regressions, not just the mobile API. Tests use generated RSA keys, simulated Google key responses and synthetic data, not real accounts or a Google production OAuth exchange.

## Changes and security review

- backend/app/Http/Middleware/RequireMobileToken.php: only personal access tokens in the mobile namespace with the explicit mobile ability can access mobile endpoints. Staff sessions, unrelated tokens and wildcard-only tokens are denied. The login-issued Sanctum token response and client API contract are unchanged.
- backend/app/Modules/Auth/GoogleIdTokenVerifier.php: validate signing-use RSA key fields and parse before caching; malformed or unavailable Google JWKS returns a controlled 503. Valid key sets are still cached for five minutes and invalid submitted tokens fail closed.
- backend/tests/Feature/MobileApiTest.php: additional cases for invalid claims, unauthorized tokens including expired tokens and staff sessions, outage recovery, cache reuse, per-subject installation isolation, cross-season gameweek/players, non-list squads, literal player search and the exact deadline boundary.
- backend/tests/Feature/DatabaseVerificationTest.php: assert actual test connection and expected database name in CI.
- .github/workflows/ci.yml: explicit separate PostgreSQL and SQLite runs. Existing Flutter job is untouched.
- No schema migration, dependency version change, mobile source change or new fantasy rule was introduced.

Baseline CI had no backend failures. Hardening closes two defense-in-depth gaps identified during source review; new regression tests pass. No real-world penetration test or deployment was performed.

## Reproduce safely

From a clean backend checkout with installed dependencies and a disposable PostgreSQL test database named fantasy_test:

    composer validate --no-check-publish
    composer install --no-interaction --prefer-dist
    npm ci && npm run build
    DB_CONNECTION=pgsql DB_DATABASE=fantasy_test NEPAL_FANTASY_EXPECT_TEST_DB=pgsql vendor/bin/pest
    DB_CONNECTION=sqlite DB_DATABASE=:memory: NEPAL_FANTASY_EXPECT_TEST_DB=sqlite vendor/bin/pest

Configure PostgreSQL connection environment variables for the disposable instance; never use a production DB or commit secrets.

## Next actions

1. Review the backend pull request into develop. Check the final head workflow status and avoid merging failing jobs. Do not push to main.
2. Flutter account owns mobile analysis, widget tests, native Android scaffold/build, Android credential setup and physical device test on feature/phase3-flutter-verification. Coordinate workflow/API and shared-doc edits before merging.
3. Owner must provide approved squad size/budget/position/club limits and eligibility/deadline rules, competition and reconciled roster, approved staff allowlist, final Google OAuth client IDs (secrets configured privately), and Android ID/signing fingerprints. Run the Postman smoke collection against an approved test backend with a real test login; never share tokens in GitHub.
4. Continue only after human review of the complete Phase 3 gate. Valid-looking squad requests still return 503 by design. No squad persistence, invented scoring or Phase 4 changes.
