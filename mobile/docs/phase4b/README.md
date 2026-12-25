# Phase 4B | Flutter squad builder preview

**Draft only.** The owner authorized an isolated Flutter preview while the Phase 3 gate remains open. The normal application has no link to the draft. No OAuth, secure storage, session, Laravel or API code is used by the preview. All players, leagues and balances in this screen are fictional.

From the mobile directory run `flutter run --debug -t lib/phase4b.dart`. Use a separate emulator. The APK uses the normal debug application ID and installing it on a device with an existing debug app can replace that installation. A normal run without the target opens the existing app.

## Walkthrough

- **Himal League** starts in week 2 with 15 players and two free transfers. Tap a shirt to assign captain or vice, swap a reserve of the same position or change reserve priority. The formation selector changes the starting quotas. Reassign any captain moved onto the bench.
- **Valley Cup** starts empty with unlimited initial changes. Pick two keepers, five defenders, five midfielders and three forwards. The budget uses integer half credits. Injured players can be selected.
- **Monsoon Shield** is already locked. The clock and Nepal deadline are demo values derived from launch time. This preview cannot establish an authoritative server lock.
- To preview transfers, deselect players under Players and replace them with others of the same positions. Review changes shows the additional four-point deduction for each replacement beyond the free balance. Confirm mock only changes the in-memory baseline. Cancelling keeps the proposed lineup editable. Restart to discard it.
- In portrait, use the overflow menu for simulated loading, empty, offline, error and expired-session screens. These scenarios do not touch a real session.

## Screenshots

Flutter widget captures at 412 × 915 logical pixels using a fixed clock. These are separate from the Phase 3 Android checks.

| Pitch | Players | Review |
| --- | --- | --- |
| ![Starting lineup](pitch.png) | ![Player picker](players.png) | ![Mock transfer](review.png) |

## Coordination and outstanding checks

Based on develop c24b63d after PR #13. The documented PUT /squad validates only and returns 503 for a legal squad. Wait for Account 1's reviewed restoration, transfer, captain, deadline and persistence contract. Connect only after approval. No shared docs were edited. Carry these notes into the coordinated handoff before release.

Phase 3 remains on hold. The live local staff portal reached the authenticated admin dashboard after the owner's Google sign-in. The synthetic season showed 36 players, four clubs and two fixtures. The previous Android emulator test on e39f759 replayed the two roster pages and fixture response. The mobile sources were unchanged between e39f759 and c24b63d. No physical Android device was attached for this pass. Live Android Google sign-in, physical phone browsing against approved HTTPS staging, and persistence remain unverified.


## Local test evidence — 25 December 2026

Flutter 3.29.3. Run the following commands from mobile.

| Check | Observed result |
| --- | --- |
| flutter analyze --no-pub | No issues |
| flutter test --no-pub --concurrency=2 --reporter expanded | 38 passed, including 15 Phase 4B cases |
| flutter build apk --debug --no-pub | Existing app built before draft implementation |
| flutter build apk --debug --no-pub --target lib/phase4b.dart | Draft APK built successfully |

Widget tests covered 320 × 568, 390 × 844, 800 × 360 and 768 × 1024 logical pixels. Tested formation quotas, bench ordering, keeper swaps, leader eligibility, injuries, exact and over-budget totals, foreign registration, carry, duplicate confirmation, cancellation, deadline crossing, search, filters and demo states. No Phase 4B device install, server write or release build was performed.

## API contract integration checkpoint — 25 December 2026

The owner now works from one account. Backend PR #14 at ce8e78a has 70 tests / 653 assertions per database plus four real PostgreSQL concurrent-request cases passed. In this draft mobile checkpoint `lib/squad_contract.dart`, `lib/squad_session.dart`, and additive methods in `lib/api.dart` implement typed restoration, initial save, captain update, preview and transfer confirmation against that reviewed contract. Load the selected season's current gameweek, latest saved selection and all roster pages, preserving the recorded roles, bench order, integer half-credit prices, server deadline and version. A review captures an immutable payload, quote and UUID; uncertain transfer outcomes keep the identical request for an explicit retry (even after cutoff); definitive 409 invalidates the review and requires refresh. Initial saves/captain updates require restoration before retry. Responses are scoped and a changed login invalidates the session. No automatic save/confirmation or real credential used. New unit tests use HTTP MockClient, not a live Laravel instance. Existing fictional UI entry point and normal browsing remain unchanged and do not invoke these methods yet. Hosted CI pending. Next: connect the guarded authenticated builder UI, including recovery/locked states; run an integrated disposable backend/Flutter test before any release. Phase 3 acceptance HOLD; do not deploy or enable backend persistence.


## Authenticated UI checkpoint

The normal app now contains an additional **debug-only opt-in** squad preview for the selected season. The separate fictional entrypoint remains unchanged. In a debug build, append `--dart-define=PHASE4_API_PREVIEW=true` to the normal authenticated run command (retain your existing API/OAuth defines). Release/profile builds and ordinary debug runs do not show the entry. The Laravel gate remains test-only: on a normal local installation the preview reports unavailable (503), never a simulated successful save. Do not change that gate or the owner's existing database to try it.

The guarded UI restores the server's squad and roster, renders the saved starters/reserve order, lets the user choose legal formations, select players, manage leadership and compare the proposed selection against the saved one. Confirmation uses the authoritative API quote and exact retry payload; the screen does not invent penalties or assume a save. Locked or stale state prevents edits; refresh restores the server state. All new widget tests use a synthetic HTTP client. Real integrated disposable-backend testing and Phase 3 acceptance remain outstanding.
