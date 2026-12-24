# Phase 4 — Nepal Fantasy pilot rules v1.0

Decision date: 24 December 2026. Issue #7. Owner approved the squad settings and delegated the remaining choices to published standard fantasy-football rules. This is an original Nepal Fantasy pilot specification, not an entire third-party ruleset. No payments, wagering, wallet, prizes, chips or commercial price mechanism.

## Squad and lineup
- One squad per user and season; 15 distinct registered players from that season: 2 GK, 5 DEF, 5 MID, 3 FWD. No club cap.
- Total cost at most 100 virtual credits. Prices are in increments of 0.5 credits; compute and store monetary-like values as integer half-credit units (budget 200 units).
- Exactly 11 distinct starters from the squad: 1 GK, 3–5 DEF, 2–5 MID, 1–3 FWD. Valid formations: 3-4-3, 3-5-2, 4-3-3, 4-4-2, 4-5-1, 5-2-3, 5-3-2, 5-4-1.
- Bench: reserve GK plus three explicitly ordered outfield players. Captain and vice-captain must be different starters.
- Registered injured players may be selected, but display a clear injury warning. No injury-exemption transfer. Invalid/unregistered/cross-season player cannot be newly selected. Preserve historical snapshots.
- Captain receives 2x points if they record positive playing time; otherwise vice receives 2x only if they record positive playing time. When neither plays, no player receives the multiplier.

## Transfers and deadline
- Unlimited squad changes before the user's first applicable gameweek deadline. For a late entrant, no retroactive points or accrued transfers for earlier rounds; their first eligible gameweek is initial selection.
- Each later gameweek: 2 free player replacements, with up to 1 unused free transfer carried forward (maximum 3 free transfers at start of a round). Transfers beyond the available allowance incur a 4 fantasy-point deduction per replacement for that gameweek, not money. No mid-round manual changes or chips.
- Each replacement is same-position, final squad remains valid and within budget, no duplicates. An atomic batch counts outgoing/incoming replacements; lineup or captain adjustments alone do not count. A retry with the same idempotency key must not count twice. Reject stale or concurrent invalid updates; preview before commit. Do not allow a full-squad PUT to bypass transfers once initial selection locks.
- Admin sets deadline 90 minutes before the first scheduled fixture in that gameweek. Store UTC and display Asia/Kathmandu. Accept writes strictly before deadline; reject at or after. Use server time in transactional validation. No silent reopening after postponement or deadline edit. Previous gameweek selection locks; subsequent eligible gameweek selection has its own deadline.
- Record an immutable per-gameweek squad, prices, starters, bench order, captain, vice, transfer balance and deductions for scoring; preserve history and isolate users. Apply rollover once per gameweek.

## Auto substitutions (Phase 5 scoring integration)
- At gameweek finalization, replace zero-minute starters with bench players who recorded positive playing time. Reserve GK can only replace starting GK. For outfield players, process ordered bench priority and only substitute if the result maintains a legal starting formation. Use a deterministic order (starter player ID ascending for equivalent eligible substitutions), no duplicates; never substitute a player who recorded positive minutes. If no legal eligible reserve exists, leave the missing starter with zero appearance. Evaluate the captain fallback using the original captain/vice selection. No mid-round manual substitutions.
- Phase 4 records selection and relevant snapshots; Phase 5 applies verified match events, substitutions, multipliers and penalties. The full scoring table (plan section 4.1) is still a separate missing input. No live points engine implied.

## Prices
Pilot adaptation: fixed player prices throughout the initial pilot. No demand-based repricing or profit/sale discount. Buy/sell at the fixed registered price; changes in later releases require a versioned rules decision.

## Local browsing data
Use only the deliberately fictional roster in phase4-synthetic-roster.csv. Create a local competition and season labeled SYNTHETIC Nepal Fantasy (not a real competition), create a future gameweek and fixture using two synthetic clubs, then preview/import into that season in the staff portal. Reimport and compare counts (4 clubs, 36 players). Browse via mobile, search/filter positions and verify Nepal-time display. Never import into production, or treat this as official roster reconciliation. Actual competition, verified roster, prices and fixtures must still be approved separately.

## References and adaptations
- UEFA official fantasy rules (2022/23 edition): https://www.uefa.com/uefachampionsleague/news/025f-0fd4b42cc0a7-74498b7df63b-1000--uefa-champions-league-fantasy-football-rules-2022-23/ — reference for two free transfers, limited carryover, extra transfer deductions, eligibility and initially fixed prices. Nepal Fantasy freezes prices for the whole pilot and omits manual mid-round changes.
- Premier League: https://www.premierleague.com/en/news/2174907 — transfer/budget concepts; https://www.premierleague.com/en/news/2174899 — deadline, captain fallback and automatic substitutions. Nepal Fantasy differs on transfer allowance, club cap, price policy and pilot exclusions.
- Owner-directed adaptation keeps no club cap and the explicitly approved squad rules. No third-party text, assets or complete scoring rules copied.

## Delivery and acceptance
Phase 3 gate reviewed: prior automated checks passed; PR #6 is still open and its review threads must be addressed, user reported an authenticated emulator view without populated data; physical Android/staging, approved real roster and live staff verification are not established by that screenshot. Gate remains HOLD. This specification and synthetic fixture are preparation, not enabled squad writes or Phase 4 implementation.
Account 1: Laravel persistence, transaction-safe rules/authorization, snapshots, idempotency and OpenAPI after gate clearance. Account 2: PR #6 fixes, local synthetic import browsing evidence, then Flutter selection/bench/transfer UI against agreed API. Separate branches targeting develop. Test exact budget and position boundaries, no club cap, duplicate/foreign players, invalid formation/captain/bench, injured selection, free allowance/rollover and -4 deduction, repeated/concurrent requests, before/at/after deadline, immutable snapshots and no cross-user access. Use disposable DBs. Keep full scoring and legal requirements open.
