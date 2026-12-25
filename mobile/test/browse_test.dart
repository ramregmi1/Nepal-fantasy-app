import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nepal_fantasy/api.dart';
import 'package:nepal_fantasy/main.dart';

void main() {
  testWidgets('sign-in shows a working action and busy state', (tester) async {
    var pressed = false;
    await tester.pumpWidget(MaterialApp(
        home: SignInPage(busy: false, onSignIn: () => pressed = true)));
    await tester.ensureVisible(find.text('Continue with Google'));
    await tester.tap(find.text('Continue with Google'));
    expect(pressed, isTrue);
    await tester
        .pumpWidget(MaterialApp(home: SignInPage(busy: true, onSignIn: () {})));
    expect(find.text('Signing in…'), findsOneWidget);
  });

  testWidgets('photo sign in preserves actionable errors and one sign-in action', (tester) async {
    var presses = 0;
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(theme: fantasyTheme,
        home: SignInPage(busy: false, message: 'Check connectivity and retry.',
            onSignIn: () => presses++)));
    expect(find.text('Check connectivity and retry.'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    await tester.ensureVisible(find.text('Continue with Google'));
    await tester.tap(find.text('Continue with Google'));
    expect(presses, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sign-up opens Google without a separate password flow', (tester) async {
    int presses = 0;
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Widget page(bool busy) => MaterialApp(theme: fantasyTheme,
        home: SignInPage(busy: busy, onSignIn: () => presses++));
    await tester.pumpWidget(page(false));
    await tester.ensureVisible(find.byKey(const ValueKey('auth-mode-toggle')));
    await tester.tap(find.byKey(const ValueKey('auth-mode-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Create your account'), findsOneWidget);
    expect(find.text('Sign up with Google'), findsOneWidget);
    await tester.ensureVisible(find.text('Sign up with Google'));
    await tester.tap(find.text('Sign up with Google'));
    expect(presses, 1);
    await tester.pumpWidget(page(true));
    expect(find.text('Signing in…'), findsOneWidget);
    final toggle = tester.widget<TextButton>(find.byKey(const ValueKey('auth-mode-toggle')));
    expect(toggle.onPressed, isNull);
    await tester.pumpWidget(page(false));
    await tester.ensureVisible(find.byKey(const ValueKey('auth-mode-toggle')));
    await tester.tap(find.byKey(const ValueKey('auth-mode-toggle')));
    await tester.pumpAndSettle();
    expect(find.text('Continue with Google'), findsOneWidget);
  });

  testWidgets('browse shows competition selection, upcoming state and a player',
      (tester) async {
    final api = FantasyApi(
        baseUrl: 'https://example.com/api/v1',
        client: MockClient((request) async {
          final path = request.url.path;
          final data = path.endsWith('/competitions')
              ? {
                  'data': [
                    {
                      'id': 1,
                      'name': 'Test League',
                      'seasons': [
                        {'id': 2, 'name': '2027'}
                      ]
                    }
                  ]
                }
              : path.endsWith('/gameweeks/current')
                  ? {'data': null}
                  : {
                      'data': [
                        {
                          'name': 'Anil',
                          'position': 'MID',
                          'price': '4.50',
                          'status': 'active',
                          'club': {'name': 'Test Club'}
                        }
                      ],
                      'meta': {'current_page': 1, 'last_page': 1}
                    };
          return http.Response(jsonEncode(data), 200);
        }));
    await tester.pumpWidget(MaterialApp(
        home: BrowsePage(api: api, onExpired: () {}, onLogout: () {})));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('season')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Test League · 2027').last);
    await tester.pumpAndSettle();
    expect(find.text('No upcoming deadline'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Anil'), 100,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Anil'), findsOneWidget);
    api.close();
  });
}
