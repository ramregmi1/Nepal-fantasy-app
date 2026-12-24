# Local synthetic browsing setup

This is a fictional competition for the local Laravel and Android browsing test only, not approved real competition data. Do not use on production. The original 36-player source is docs/phase4-synthetic-roster.csv; its verified mirror in backend/resources/fixtures is necessary because the Compose service mounts backend/ only.

## Load the fixture

From the Windows backend checkout:

    cd "$env:USERPROFILE\Nepal-fantasy-app"
    git status
    git switch develop
    git pull --ff-only origin develop
    docker compose up -d
    docker compose exec app php artisan migrate
    powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\seed-synthetic-local.ps1

Run only after this feature is merged. The wrapper requires a local Docker endpoint and writes a five-minute random one-time proof directly into the Compose db container using its Unix socket. The command consumes the proof on the effective app connection before writing; absent proof, nonlocal settings, DB_URL overrides and persistent SQLite are refused. The migration marks fixture-owned competition and season rows; reserved names without these markers are rejected. The wrapper cleans up proof on exit. This proves connectivity to the same Compose database, not a general production-safety guarantee if someone deliberately reconfigures or replicates that local database. It validates the exact fixture and calls the same importer as the staff dashboard, transactionally. It creates SYNTHETIC Nepal Fantasy / 2026/27 Test Season, four fictional clubs, 36 players, one synthetic gameweek and two fixtures. First kickoff is tomorrow at 18:00 Nepal time, deadline at 16:30. Rerunning preserves the original schedule and does not duplicate players or fixtures; if the deadline is past, create a new synthetic gameweek manually. No automatic reopening. Unrelated competitions are not modified. It refuses unexpected source IDs and mismatched fixture pairings/times, and shares season locks with staff saves. If you manually created the same reserved names before this change, use the existing dashboard import instead or rename the unrelated records yourself; the command will not claim them. Explicitly seeded fictional rows can be restored to fixture values on rerun.

## Verification

1. Sign in at http://localhost:8000 and see the imported season via the staff dashboard. Counts: 4 clubs, 36 players, 2 fixtures. Confirm the displayed deadline is in Nepal time.
2. From the SAME checkout run Flutter using the approved local OAuth Mobile Server client ID, emulator and the API URL; do not start a second Docker stack. The mobile readme gives setup details.
3. Select the synthetic competition and season. Test GK filter (4), DEF (12), MID (12), FWD (8), search Synthetic A and reset filters, and use Load more to browse all 36. Verify injury label, fixture list and session restore/logout. Keep credentials out of screenshots and logs.
4. Record actual outcome; this does not replace approved real roster reconciliation, live staff verification or two-installation physical Android/staging evidence.

Phase 3 gate remains HOLD until remaining evidence is reviewed. No new squad persistence or scoring enabled.
