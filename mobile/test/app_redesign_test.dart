import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nepal_fantasy/main.dart';
import 'phase3_test.dart' show testApi, jsonResponse;

void main() {
  testWidgets('historical fixtures load without an open deadline and filter server-side', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final calls = <Map<String, String>>[];
    var expired = false;
    final api = testApi((r) async {
      if (r.url.path.endsWith('/competitions')) return jsonResponse({'data': [
        {'id': 1, 'name': 'Synthetic League', 'seasons': [{'id': 2, 'name': 'Pilot'}]}
      ]});
      if (r.url.path.endsWith('/current')) return jsonResponse({'data': null});
      if (r.url.path.endsWith('/fixtures')) {
        calls.add(r.url.queryParameters);
        expect(r.headers['Authorization'], 'Bearer synthetic-session');
        final filter = r.url.queryParameters['kickoff_status'];
        if (filter == 'upcoming') return http.Response('', 401);
        final page = int.parse(r.url.queryParameters['page']!);
        return jsonResponse({'data': [
          {'id': page, 'home': {'name': 'Home $page'}, 'away': {'name': 'Away $page'},
            'kickoff': '2027-01-01T12:15:00Z', 'kickoff_status': 'kickoff_passed',
            'gameweek': {'name': 'Synthetic week', 'deadline_status': 'locked'}}
        ], 'meta': {'current_page': page, 'last_page': 2}});
      }
      return jsonResponse({'data': [], 'meta': {'current_page': 1, 'last_page': 1}});
    })..token = 'synthetic-session';
    await t.pumpWidget(MaterialApp(theme: fantasyTheme, home: BrowsePage(
      api: api, onExpired: () => expired = true, onLogout: () {})));
    await t.pumpAndSettle();
    Future<void> tap(Finder finder) async {
      await t.ensureVisible(finder.last); await t.pumpAndSettle();
      await t.tap(finder.last); await t.pumpAndSettle();
    }
    await tap(find.byKey(const Key('season')));
    await tap(find.text('Synthetic League · Pilot'));
    expect(find.text('No upcoming deadline'), findsOneWidget);
    await tap(find.text('Fixtures'));
    expect(find.text('Home 1'), findsOneWidget);
    expect(find.text('Synthetic week · Locked'), findsOneWidget);
    await tap(find.text('Past kickoff'));
    expect(calls.last['kickoff_status'], 'kickoff_passed');
    await tap(find.text('More fixtures'));
    expect(calls.last['page'], '2');
    expect(calls.last['season_id'], '2');
    expect(find.text('Home 2'), findsOneWidget);
    await tap(find.text('Upcoming'));
    expect(expired, isTrue);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('signup and login use the same Google callback and prevent busy submissions', (t) async {
    await t.binding.setSurfaceSize(const Size(360, 780));
    addTearDown(() => t.binding.setSurfaceSize(null));
    var calls = 0;
    await t.pumpWidget(MaterialApp(theme: fantasyTheme, home: SignInPage(
      busy: false, onSignIn: () => calls++)));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Continue with Google'));
    await t.tap(find.text('Continue with Google'));
    await t.ensureVisible(find.byKey(const ValueKey('auth-mode-toggle')));
    await t.tap(find.byKey(const ValueKey('auth-mode-toggle')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Sign up with Google'));
    await t.tap(find.text('Sign up with Google'));
    await t.pumpAndSettle();
    expect(calls, 2);
    await t.pumpWidget(MaterialApp(theme: fantasyTheme, home: SignInPage(
      busy: true, onSignIn: () => calls++)));
    await t.pump();
    expect(t.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed, isNull);
    expect(t.widget<TextButton>(find.byKey(const ValueKey('auth-mode-toggle'))).onPressed, isNull);
    await t.pumpWidget(const SizedBox());
  });
}
