# Nepal Fantasy — shared development instructions

Read Nepal-Fantasy-Prompts.md, docs/progress.md, docs/HANDOFF.md and docs/INPUTS.md before any implementation. Inspect the actual code and Git state; the shared Git repository, not account chat history, is the source of truth.

- Work from the latest reviewed branch; create a dedicated feature branch. Do not push directly to main or overwrite another contributor's changes.
- Backend: Laravel 12/PHP 8.3, PostgreSQL, Redis/Horizon, Inertia/Vue/Tailwind. Mobile: Flutter, Android first; API contract: docs/openapi.yaml.
- Preserve the staff portal and database. UTC storage, Asia/Kathmandu display. No payments, prizes, wallets or wagering during POC/pilot.
- Never invent squad, transfer, scoring or legal rules. Keep the affected function disabled until an approved rule set exists.
- Use synthetic test data only with clear labeling. Never commit any credentials, OAuth secrets, tokens, signing keys, or real users' personal data.
- Run relevant tests and builds with disposable databases. Report actual test results, not intended results. Keep Phase gates separate from source implementation.
- Update docs/progress.md and docs/HANDOFF.md before handing off work. Record what was implemented, test evidence, blockers, files, branch and next task.
- Phase 3 can be worked on in parallel with unresolved external Phase 1/2 checks; do not declare those checks passed or advance to Phase 4 without reviewing the outstanding gate.
