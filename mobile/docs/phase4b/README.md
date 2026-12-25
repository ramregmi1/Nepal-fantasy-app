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
