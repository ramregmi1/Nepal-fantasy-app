# Phase 5 — offline scoring evidence audit

This draft tool helps prepare the approved 20 distinct independently hand-calculated real-match evidence requirement. It does **not** certify official sources, grant acceptance, publish points or connect to any database. No real-match data is provided or committed. The original single-match comparator remains unchanged.

## Run without a database

From the repository root, using PHP 8.3 with backend Composer dependencies installed:

```powershell
cd backend
php tests/Scoring/audit-batch.php --rule-info
php tests/Scoring/audit-batch.php synthetic tests/Scoring/synthetic-batch.json
php tests/Scoring/audit-batch.php evidence tests/Scoring/synthetic-batch.json
```

The first command returns the required rule version and hash. The second should return 0 for the fictional arithmetic example (player points 6, 6 and 2). The last intentionally returns 3: synthetic matches do not count toward the 20-match target.

## Evidence input

Use the committed synthetic-batch.json as a structural example only. For actual evidence, prepare a private local file **outside the repository**. Never upload real records, confidential source references or personal data to the public Git repository. Match IDs and operator labels should be opaque non-personal identifiers.

Each match has:
- Unique stable match_id and match-specific source_ref.
- kind: synthetic, or official_regulation for a human-attested officially completed regulation match.
- facts_preparer and expected_calculator: separate operator aliases. The calculator must work from source evidence and the approved scoring rules, blind to engine output. calculation_ref identifies their separate independently prepared worksheet. The system checks labels, not identities or independence.
- fixture: distinct numeric home_id and away_id; roster: all relevant registered players from both clubs, each with id, club_id and position.
- events: canonical verified event tuples with occurrences (see Phase 5A/C).
- facts: completed_regulation disposition, official home_score and away_score, chronological goal/assist/own-goal links and per-player relevant concessions as in docs/PHASE5D-SCORING-FACTS.md. Complete player minutes (including nonparticipants) and GK saves must be present in events.
- expected: an array of unique player_id and integer points pairs, covering the entire captured roster. Do not generate expected values from the scoring engine or the verifier preview.

The checker validates the exact approved rule hash, duplicate match IDs and duplicate source locators, both clubs, goal and assist links, relevant concession references, completeness and exact expected/actual player points. It prints mismatch details and the SHA-256 digest of the private input for reproducibility. Duplicate checks cannot establish true match identity, source validity, truthful facts, or independent calculations; an independent human reviewer must verify these.

```powershell
php tests/Scoring/audit-batch.php evidence "C:\private\match-evidence.json"
```

Exit codes: 0 matching synthetic-only run or numerical candidate threshold met; 1 at least one individual points mismatch; 2 invalid or incomplete input; 3 fewer than 20 matching candidate matches. Even exit 0 in evidence mode is **candidate_threshold_met_review_required**, never a gate approval. Check human_review_required=true and acceptance_gate_cleared=false in the report. Discrepancies must be reconciled against the original sources; do not regenerate hand calculations to match software. Keep the report and input private, record review evidence securely, and seek explicit owner approval before clearing any gate.

The included tests are deliberately synthetic, including in-memory simulated candidate labels used only to test the threshold. No real matches have been checked, and Phase 3/4 acceptance, official evidence verification, scoring UI, reconciliation and publication remain separate open tasks.
