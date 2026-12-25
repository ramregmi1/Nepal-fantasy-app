# Premium visual refinement — draft

The owner approved the earlier Nepal Fantasy pitch and list reference (white player plates, green pitch, patterned club kits and clean navy list) and rejected the first premium squad/market/login. This branch is stacked on PR #31 and preserves its mock rules and separate debug-only entrypoint. It also updates the real Phase 3 sign-in presentation and read-only player browsing rows, without changing OAuth or API code. The existing Phase 3 team prototype is preserved.

- Login/sign-up: generated fictional Nepali footballer hero, branded dark gradient, contrasting light account panel, separate sign-in and account creation modes, accessible busy/error state and the original Google action. The backend already creates a local user on first verified Google sign-in. Both screens use the same verified Google subject flow; there is no separate password registration, credential collection or new endpoint.
- Mock squad: grass field, white name/price labels, distinct patterned shirts, ordered reserves, visible captain/vice and injuries, compact budget progress.
- Mock market: clean player/credits grid, search, position filters, selected check, sorting by credits or name. No invented performance stats.
- Phase 3 market: read-only directory with club-pattern kits, player/credits columns, real API prices and status; same pagination, query and detail behavior.

The hero is original AI-generated illustrative football photography, not a real player or club endorsement. No external logos or sports images were copied. No production features activated, no schema or OAuth changes, no emulator install or merge. Phase 3 stays HOLD until owner/device/roster acceptance.

Verification: run `flutter analyze`, `flutter test` and normal debug build. Rendering tests produce actual screenshots in mobile/build/premium-previews and mobile/build/phase4-premium-previews; CI emits only the targeted login, sign-up, read-only players, squad pitch/list, and mock market to avoid log truncation. The source commit `35dd92c240ab3a5b705ad36e4240cfa01d127b2e` passed the [pull request CI run](https://github.com/ramregmi1/Nepal-fantasy-app/actions/runs/51811205706): PostgreSQL/SQLite backend tests, Windows readiness check, Flutter analysis, Flutter tests, and debug APK build. Live OAuth and device acceptance remain unverified.


## Actual Flutter render evidence

All six PNGs below were emitted by the Flutter rendering test in that successful CI run and inspected visually. The player directory and squad data are synthetic; the Phase 4 squad and market are still preview-only. At the captured squad viewport the bottom action remains pinned and the bench continues in the scrolling content.

| Screen | Render |
| --- | --- |
| sign-in | [PNG](renders/sign-in.png) |
| sign-up | [PNG](renders/sign-up.png) |
| players | [PNG](renders/players.png) |
| pitch | [PNG](renders/pitch.png) |
| list | [PNG](renders/list.png) |
| market | [PNG](renders/market.png) |
