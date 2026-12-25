# Phase 4 premium squad preview — development only

This is an isolated, **fictional** preview on top of the premium UI draft PR #30 (`c8b47e7`). The mock rules and regression scenarios are reused from the existing Phase 4B draft PR #15 (`1c2588c`), rather than rebuilding approved rules or changing the backend. `lib/draft/mock_squad.dart` is copied byte-for-byte. The new preview is separate from the original Phase 4B entrypoint and is not referenced by the ordinary app. No API client, authentication, real data, secure storage, database, migration, configuration or server contract is changed. The entrypoint is debug-only.

## What to review

- Premium navy, crimson and mint visual language shared with Phase 3.
- Pitch and accessible list views of the same 11 starters and four reserves. Change captain/vice and same-position substitutions; reorder outfield bench priority.
- A 15-player squad with 2 GK, 5 DEF, 5 MID, 3 FWD; 100 virtual credit budget, exact half-credit prices, eight formations and injury indicators.
- Search/filter by player, club and position, remove a player before replacing a full position, display balance and selection counts.
- Three distinctly fictional scenarios: Himal League (subsequent round and two free transfers), Valley Cup (initial/empty; unlimited changes), Monsoon Shield (locked).
- Transfer quote, four-point deduction per replacement beyond free allowance, cancel and confirm mock. No server save, money, scoring/ranking API, chips, wagers or live transfer activation.
- Mock loading, empty, offline, expired-session and error states via the portrait demo menu. They do not affect the real session.
- Mock deadline is based on launch clock, not a real match feed. A real server owns the authoritative deadline and validation; never use this demo to establish production readiness.

## Safe verification

From mobile/ (Flutter 3.29.3):
```sh
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter test test/phase4_premium_preview_test.dart
flutter test test/phase4_premium_render_test.dart
flutter build apk --debug --target lib/phase4_premium_preview.dart
```

The last command builds an isolated entrypoint, but its APK shares the ordinary debug application ID. **Do not install it over an existing app.** Obtain owner approval and use a separate emulator for an optional preview run. Launching the normal app still opens Phase 3. No live OAuth or physical Android acceptance is claimed.

CI runs the normal app build and tests. The new widget rendering test captures actual synthetic 412×915 views to `build/phase4-premium-previews/`. Bounded PNG chunks in CI logs provide review evidence without changing the shared Actions workflows. No credentials or real user data are present.

## Gates and coordination

Phase 3 remains HOLD for real Android/OAuth, approved competition roster reconciliation and owner acceptance. The existing #14, #15, #16, #17, #22 and #24 drafts implement or verify the gated Phase 4 backend and Flutter API; #25 is a separate later-phase interface stack. They remain untouched. This PR should target the premium UI feature branch and remain draft until #30 is reviewed. Reconcile the separate preview with the real Phase 4 editor and authoritative API after gate clearance; do not merge, migrate an existing database or activate persistence on the basis of mock checks. Phase 5/6 scoring and ranking gates remain separate.
