# Phase 5B — staff match-event workspace (test only)

Branch: feature/phase5b-staff-event-dashboard, stacked on Phase 5A PR #18.

- GET /admin/match-events serves only fixture metadata and event types. Server role and test-only feature gate apply; the main dashboard exposes a link only when allowed.
- Operators select a match, add/edit/remove draft rows, and confirm a sealed submission (including zero events). The only submission shown is their own. Draft rows remain in memory on failed requests; refresh before retrying an ambiguous or stale write.
- Verifiers see both independent originals only when available, resolve discrepancies with an existing count and reason, review the versioned audit and confirm finalization. Contradictory totals block finalization in the UI and on the server.
- No points, scoring rules, mobile changes, deployment or live-data use. The feature remains unavailable outside testing. Section 4.1 and 20 independent match calculations remain missing.

## Verification

Local Node 24: 5 helper tests passed. CI runs the Vite build, Node helper tests, Laravel workspace and existing contract tests on PostgreSQL and SQLite, and existing HTTP/concurrency checks. Manual browser keyboard/accessibility and end-to-end workspace acceptance are still required. Test cases: role/gate and fixture metadata; blank vs zero; duplicate totals; repeated occurrences; unresolved/contradictory conflicts; safe error messages. Browser procedure using a disposable testing environment: sign in as two distinct synthetic operators, submit differing rows, verify as a third staff identity, choose counts with reasons, finalize and confirm originals are sealed, then exercise disabled gate, stale resolution and network-error refresh. Do not set the owner's local or production environment to testing.
