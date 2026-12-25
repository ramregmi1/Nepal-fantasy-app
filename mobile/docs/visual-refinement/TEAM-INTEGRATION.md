# Premium authenticated team integration (draft)

This branch connects the premium design to the existing Phase 4C server contract (GET/PUT squad, PUT squad/captain, POST transfers/preview, POST transfers). The existing strict SquadSelection, SavedSquad, SquadSession and SquadEditor are carried forward from feature/phase4c-http-integration. No mock data is used by the main route. Backend capability is checked by GET squad; 404/503 blocks creation and transfers, no automatic writes. Server preview and explicit confirmation are required; ambiguous transfer responses reuse the same key. A locked squad is read-only. The mock entrypoint still exists separately.

The schedule backend's current gameweek endpoint is compatible; historical fixture browsing and published scoring endpoints are independent tasks. Points & rankings shows an explicit unavailable state because no published mobile scoring/leaderboard API exists. Profile includes team, points availability, rules, season, session security, preferences and logout. No new OAuth fields.

For real local testing use the separately reviewed synthetic-only backend branch, on a separate database/Compose project, with its explicit opt-in. No production gate is changed in this mobile branch. The test-only backend remains compatible. No database migrations are introduced by this branch. Do not overwrite an installed app or merge without owner approval.

The separate cross-stack CI workflow checks out the pinned local-pilot backend commit 3746ff6eb088e3837ee645d8492f87c599af5695 into a disposable runner, then runs the new mobile client's real HTTP tests against PostgreSQL with ephemeral fixture tokens. It does not contact the owner's machine or Google.
