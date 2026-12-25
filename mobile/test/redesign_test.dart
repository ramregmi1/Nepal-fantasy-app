import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nepal_fantasy/main.dart';
import 'render_ui.dart' show sample, now, names;

void main() {
  testWidgets(
      'Read-only details, search persistence, Android back and confirmed logout',
      (t) async {
    final api = sample();
    addTearDown(api.close);
    var count = 0;
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    Future<void> tap(String text) async {
      await t.tap(find.text(text).last);
      await t.pumpAndSettle();
    }

    await t.pumpWidget(MaterialApp(
        theme: fantasyTheme,
        home: BrowsePage(
            api: api,
            clock: () => now,
            onExpired: () {},
            onLogout: () {
              count++;
            })));
    await t.pumpAndSettle();
    await tap('Choose season');
    await tap('Nepal Super League · 2026/27');
    expect(find.text('2d  2h  15m'), findsOneWidget);
    await tap('Players');
    await t.enterText(find.byType(TextField), 'आयुष');
    await t.pump(const Duration(milliseconds: 350));
    await t.pumpAndSettle();
    await tap(names.first);
    expect(find.text('Position'), findsOneWidget);
    expect(find.text('Form'), findsNothing);
    await tap('Close');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Upcoming fixtures'), findsOneWidget);
    await tap('Players');
    expect(find.text('आयुष'), findsOneWidget);
    await tap('Profile');
    await tap('Sign out');
    await tap('Cancel');
    expect(count, 0);
    await tap('Sign out');
    await tap('Sign out');
    expect(count, 1);
  });
  testWidgets(
      'Deadline re-fetches once even when server still has the old week',
      (t) async {
    var clock = DateTime.utc(2027, 1, 16, 11, 44, 55);
    var calls = 0;
    final api = sample(onWeek: () {
      calls++;
    });
    addTearDown(api.close);
    await t.pumpWidget(MaterialApp(
        theme: fantasyTheme,
        home: BrowsePage(
            api: api, clock: () => clock, onExpired: () {}, onLogout: () {})));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('season')));
    await t.pumpAndSettle();
    await t.tap(find.text('Nepal Super League · 2026/27'));
    await t.pumpAndSettle();
    expect(calls, 1);
    clock = clock.add(const Duration(seconds: 6));
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    expect(find.text('Deadline passed'), findsOneWidget);
    await t.pump(const Duration(minutes: 3));
    expect(calls, 2);
  });
  for (final size in [
    const Size(320, 700),
    const Size(360, 800),
    const Size(412, 915),
    const Size(800, 360),
    const Size(900, 1200)
  ]) {
    testWidgets('Responsive screens $size', (t) async {
      final api = sample();
      addTearDown(api.close);
      await t.binding.setSurfaceSize(size);
      addTearDown(() => t.binding.setSurfaceSize(null));
      Widget shell(Widget child) => MaterialApp(
          theme: fantasyTheme,
          builder: (context, page) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(size.width == 320 ? 1.5 : 1),
                  disableAnimations: true),
              child: page!),
          home: child);
      await t.pumpWidget(shell(SignInPage(busy: false, onSignIn: () {})));
      await t.pumpAndSettle();
      await t.pumpWidget(shell(BrowsePage(
          api: api, clock: () => now, onExpired: () {}, onLogout: () {})));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('season')));
      await t.pumpAndSettle();
      await t.tap(find.text('Nepal Super League · 2026/27'));
      await t.pumpAndSettle();
      for (final name in ['Players', 'Fixtures', 'Team', 'Profile']) {
        await t.tap(find.text(name).last);
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }
    });
  }
}
