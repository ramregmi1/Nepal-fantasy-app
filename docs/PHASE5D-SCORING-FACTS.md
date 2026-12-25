# Phase 5D — supplemental scoring facts (test-only)

This checkpoint adds staff JSON endpoints, not a production scoring switch. Both fantasy.match_event_entry and fantasy.scoring_preview must be true and APP_ENV must be testing. Both flags default false. All requests use the existing staff session/CSRF protections.

After the event verifier seals a fixture, each of its two original operators may independently submit one immutable record. They can see only their own record, and neither sees the other operator's result or the calculated score. A verifier who was not either operator can compare both after submission. A discrepancy returns both original reports with a null preview; no correction or override is implemented here.

Relative to /admin/fixtures/{fixture}/events:

| Method/path | Role | Result |
|---|---|---|
| GET scoring-facts | Original operator | Captured fixture/roster and own submission or null |
| POST scoring-facts | Original operator | Immutable facts, acknowledgement only |
| GET scoring-preview | Independent verifier | Both originals and matching_test_preview or disagreement |

Example JSON (fictional identifiers, not a complete real roster):

```json
{
  "evidence_ref": "SYNTHETIC report A",
  "disposition": "completed_regulation",
  "home_score": 1,
  "away_score": 0,
  "goals": [{"scorer_id": 2, "minute": 20, "own_goal": false, "assist_id": 1}],
  "concessions": [
    {"player_id": 1, "goal_indexes": []},
    {"player_id": 2, "goal_indexes": []},
    {"player_id": 3, "goal_indexes": [0]}
  ]
}
```

Use JSON integer and boolean values. Goals must be chronological (same-minute goals in actual occurrence order); the zero-based index is the match goal reference. An own goal counts for the opposite team and cannot have an assist. An assist must be a distinct same-team player and match a sealed canonical assist at that minute. Every verified goal, own goal and assist must be represented exactly once per recorded occurrence. Final scores must reconcile. Every captured player, including nonparticipants, needs a concession list, even if empty. Include goals in the player's playing interval, including after dismissal, not before entry or after ordinary substitution. All index references must be unique and opposition goals. The service checks the player's explicit minutes, saves, and other consistency requirements using NF-SCORING-v1.0. Missing data is never zero.

Evidence references are human-entered labels (synthetic here); the system does not retrieve reports or establish their authenticity. Player interval and official match disposition are human attestations, not independently verified by the software. The two submissions must agree exactly after canonical ordering of players and their concession indexes. The verifier preview is read-only: no scoring rule activation, score ledger, points publishing, squad totals, leaderboard or job. The migration stores only facts, actor, hash, evidence reference and timestamp. No correction flow for supplemental disagreements exists yet.

Tests: ScoringPreviewTest covers default gates, authentication, operator identity, blind immutable submission, role separation, matching preview, malformed/context-incomplete facts, discrepancy hold and empty-event rejection. Run the existing disposable SQLite and PostgreSQL CI suites. No owner's local database migration or real account is required.

Next: reviewed staff entry/review UI, versioned reconciliation and official evidence workflow, then score ledger and locked-snapshot gameweek integration. The 20-real-match zero-difference gate remains open. Phase 3/4 integration gates and divergent local migration remain on HOLD. Do not merge or activate based on this checkpoint alone.
