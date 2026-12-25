# NF-SCORING-v1.0 — approved pilot scoring checkpoint (25 Dec 2026)

Owner approved the recommended Nepal Fantasy proposal in this project conversation ("adopt it and make"). This is the replacement for missing plan section 4.1; it does not activate production scoring. Adopt GK goal +10, no POTM/advanced defensive contributions/chips, verified ordinary saves included. Prior pilot budget, no club cap, fixed prices and transfer/deadline rules remain.

## Match scoring
| Event | Points |
|---|---|
| Zero minutes / 1–59 / 60+ | 0 / +1 / +2 |
| Goal GK / DEF / MID / FWD | +10 / +6 / +5 / +4 |
| Verified assist | +3 |
| Clean sheet GK / DEF / MID / FWD, >=60 minutes | +4 / +4 / +1 / 0 |
| GK every 3 saves (includes saved penalties) | +1 |
| GK penalty saved | +5 |
| GK/DEF every 2 relevant goals conceded | -1 |
| Own goal / penalty missed | -2 / -2 |
| Yellow / dismissal | -1 / -3 (dismissal overrides yellow) |

Stoppage excluded from appearance threshold; regulation-only facts, no shootouts. Relevant conceded goals occur in the playing interval, including after dismissal, excluding goals before entry or after ordinary substitution. Penalty goals count normally. Assist only last intentional teammate touch directly creating goal; minor nonmaterial deflection permitted; no automatic penalty-won, rebound or own-goal assist. One assist per goal. Missing data is not zero. Postponed matches await play in assigned round, abandoned matches await official disposition. A complete official match and facts must be established separately; no assumptions from finalization alone. Corrections require an audited workflow before publication.

## Gameweek
All eight Phase 4 formations, reserve GK only for starting GK, outfield bench priority, deterministic ascending missing-starter ID for equivalent valid replacements. Missing starters with zero minutes and no dismissal may be replaced by positive-minute reserves; do not substitute someone who played or was dismissed. Preserve formation. Captain doubles positive/negative points; a dismissed captain retains multiplier even at zero minutes (approved proposal supersedes earlier positive-minute-only captain rule); vice fallback requires positive minutes. If neither qualifies, no multiplier. Sum all assigned fixtures before substitutions. Subtract the locked snapshot's cumulative four-point-per-extra-transfer deduction once. No changes to transfer rules or snapshot service.

## Pure engine contracts and boundaries
- ScoringRules::pilot() is immutable, versioned and hashed; no database activation or rule-set insertion. PlayerMatchScorer::score(roster, events, context, rules) consumes canonical tuple counts as in Phase 5A, explicit minutes for every captured player (including zeros), explicit GK saves and explicit relevant concessions per player. Context complete=true is an assertion by the future trusted adapter, NOT proof of official completeness. Missing/inconsistent facts fail closed. The event contract cannot yet represent authoritative player entry/exit/concession intervals, match disposition or linked goal-assist attribution. Do not connect existing verified_events directly to scores without a reviewed supplemental evidence contract and independent verification. Extra time or outfield keeper exceptional cases need separate review.
- GameweekScorer::score(snapshot, totals, rules) consumes validated locked squad IDs/positions/starters/ordered bench/captain/vice/transfer_deduction and complete aggregate match totals per selected player (points, minutes_played, dismissed). It does not read the DB, prove snapshot lock, aggregate actual fixture revisions, or publish scores. Caller must establish these later. Pure computations only; no HTTP route, worker, mobile UI, activation or new migration.
- CLI compare: from backend, php tests/Scoring/compare.php tests/Scoring/synthetic-match.json. JSON contains match label, roster list (id, position), canonical events list (event: player_id/type/minute/value, occurrences), context (complete, goals_conceded map), expected map (player ID to independently calculated integer points). Exit 1 for mismatches, 2 for invalid fixture. Included example is synthetic hand arithmetic, not evidence for the 20 real-match acceptance gate.

## Remaining
Phase 3/4 gates still HOLD; owner's divergent local migration remains untouched. 20 independently hand-calculated real matches with zero differences, scoring fact contract/entry UI, linked-event and disposition validation, persistence/versioned ledger/queue and corrections, browser/device acceptance and publication gates remain pending. No owner's local DB, OAuth or deployed changes. Default test-only feature gates unchanged.
