# Pending decisions and evidence

| Input / decision | Owner | Required for | Status |
| --- | --- | --- | --- |
| GitHub repository and collaborator access | Project owner | Hosted CI / both accounts | CONNECTED; owner approved public development at ramregmi1/Nepal-fantasy-app |
| Approved staff allowlist and Google web OAuth credentials | Owner + engineering | Phase 1 | BLOCKED |
| Approved competition, season, player roster, fixture source and reconciliation | Product owner | Phase 2 | BLOCKED |
| Approved Android application ID and debug/release/Play SHA-1 fingerprints | Engineering + owner | Phase 3 physical sign-in | Package approved by owner on 24 Dec 2026: com.nepalfantasy.nepal_fantasy; signing fingerprints BLOCKED |
| Mobile OAuth server client ID and trusted Android authorized parties | Engineering | Phase 3 | BLOCKED |
| SDK/Compose setup, successful CI and physical phone evidence | Engineering | Phase 3 | Backend CI passed on PostgreSQL and SQLite (30 tests / 200 assertions each); mobile verification tracked separately; physical phone evidence BLOCKED |
| Approved squad size, budget, position quotas, club caps, player eligibility and deadline rules | Product owner | Phase 3 squad validation / Phase 4 | BLOCKED; no business rules invented |
| Approved captain effects, transfer limits/penalties, squad snapshots | Product owner | Phase 4 | BLOCKED |
| Main-plan section 4.1, versioned scoring rules and 20 independent real-match calculations | Product owner + operators | Phase 5 | BLOCKED |
| Legal rules L1–L7 and Nepali lawyer review | Owner | G1/launch readiness | BLOCKED |

Engineering choices introduced in Phase 3 pending owner review: one per-installation mobile token with 30-day expiry; nearest strictly future deadline defines current selection; pagination default 25/max 100; no scoring form until data exists; Android package ID approved 24 Dec 2026; pinned Flutter/OAuth dependencies. These are technical implementation choices, not final product rules.

Owner selected local development first and a new Google Cloud project for OAuth. See docs/PHASE3-GOOGLE-OAUTH-SETUP.md. Actual Google clients and live credentials are still pending.

Update 24 Dec 2026: Issue #7 records core owner-approved choices and owner-delegated defaults in docs/PHASE4-RULES.md, including selection, budget, captain, bench, transfers, prices and locking. This supersedes the two product-rule BLOCKED rows above; implementation and gate clearance remain pending. Actual competition/roster, physical device evidence, full scoring section 4.1 and legal L1–L7 remain open. Synthetic data is local-only.


25 Dec 2026: Owner adopted NF-SCORING-v1.0 recommended proposal in project chat; see docs/PHASE5C-SCORING.md. This supersedes the missing scoring values blocker, not the independent 20 real-match calculations, validated match fact contract, or legal inputs. Scoring remains non-public.
