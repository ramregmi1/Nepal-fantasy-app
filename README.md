# Nepal Fantasy
Phase 1 covers the staff portal. The Flutter Android client starts in Phase 3. Use Docker Compose v2 and Node 24. Run these commands at the repository root on a clean checkout.

```sh
cp backend/.env.example backend/.env
docker compose up -d db redis
docker compose run --rm app composer install
docker compose run --rm app php artisan key:generate
docker compose run --rm app php artisan migrate
npm ci --prefix backend
npm run build --prefix backend
docker compose up -d app
docker compose run --rm app php artisan horizon
```

Open http://localhost:8000 in development. Horizon runs in the foreground in its own terminal. Stop services with docker compose down. Local database defaults are for development only. Use HTTPS, a dedicated application key, unique service credentials, secure cookies and disabled debug mode outside development.

## Staff access
Register a Google OAuth web client with the exact redirect http://localhost:8000/auth/google/callback. Set GOOGLE_CLIENT_ID and GOOGLE_CLIENT_SECRET in backend/.env privately. Keep APP_URL consistent with the browser origin. Restart the app after configuration changes.

```sh
docker compose exec app php artisan staff:grant you@example.com admin
```

Confirm the address and role at the prompt. Use the same command to change a role. Only admin can open /horizon. Operator and verifier have separate event entry and verification permissions reserved for Phase 5. To revoke access, remove the matching lowercase email from staff_access in PostgreSQL. The next protected request checks the grant again.

## Checks
Run docker compose exec app vendor/bin/pest for isolated in-memory SQLite tests. CI overrides the test database with ephemeral PostgreSQL. Never point the test runner at persistent data. Test live Google login with an approved address, visit /admin, sign out and verify a fresh /admin request returns to login. Verify unapproved users see HTTP 403.

See docs/progress.md for the delivery status and Nepal-Fantasy-Prompts.md for later phases.

## Phase 2 — Football setup

For an existing Phase 1 checkout, run npm ci --prefix backend, npm run build --prefix backend and docker compose exec app php artisan migrate. In local development, /demo is a read-only preview with fictional clubs and players. It never loads the staff database.

At /admin, admins can add a competition and a season, then select a season in the top bar. Use Clubs or Players for manual entry or choose Import CSV on the overview. Operators and verifiers can browse and search. Only admins can save changes.

- Download /roster.csv for a fictional example. Replace all rows with the approved roster. Use UTF-8, the exact header, one player per line and at most 1 MB. Use stable season-specific club and player codes, letters, digits, underscores and hyphens only. Repeat club details for teammates. Positions are GK, DEF, MID and FWD. Status is active or injured.
- Preview the counts and rows, then confirm. A matching player code updates the player. A matching club code requires the existing name. Rename clubs in Clubs first. Omitted rows remain unchanged.
- Add a gameweek with a Nepal deadline. Add fixtures with a gameweek, two different clubs and Nepal kickoff time. Stored timestamps are UTC. Edit with the pencil icon on each table.

## Phase 3 — Mobile API and Android client (implementation checkpoint)

API endpoints are under /api/v1. The staff login and football admin routes remain separate. See docs/openapi.yaml for the API contract and docs/nepal-fantasy.postman_collection.json for a Postman collection. Set mobile OAuth variables in backend/.env privately. JWT verification uses the already locked firebase/php-jwt v7.3.1 dependency, now explicitly required.

Backend verification on a clean checkout:

    cd backend
    composer validate --no-check-publish
    composer install --no-interaction --prefer-dist
    cp .env.example .env
    php artisan key:generate
    npm ci
    npm run build
    php artisan route:list --path=api/v1
    vendor/bin/pest

Use disposable SQLite or PostgreSQL test databases. For application data, use the existing Docker setup and run migrations. See mobile/README.md for Flutter SDK, private OAuth configuration and Android platform generation.

**Gate status: HOLD.** This checkpoint was written from the Phase 2 archive; PHP, Composer and Flutter were not installed in the workspace. Backend and mobile runtime validation, hosted CI, live sign-in, real roster reconciliation and approved squad rules remain open. PUT /api/v1/squad validates only structural integrity and always blocks persistence.

See AGENTS.md, docs/HANDOFF.md, docs/INPUTS.md and docs/progress.md before continuing.
