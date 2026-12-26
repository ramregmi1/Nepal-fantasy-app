import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nepal_fantasy/api.dart';
import 'package:nepal_fantasy/main.dart';

// Synthetic Phase 3 responses. No Google or production credentials.
http.Response jsonResponse(Object body) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      200,
      headers: {'content-type': 'application/json'},
    );

FantasyApi testApi(MockClientHandler handler) {
  final api = FantasyApi(
    baseUrl: 'https://example.invalid/api/v1',
    client: MockClient(handler),
  );
  addTearDown(api.close);
  return api;
}

void main() {
  test('Nepal times handle midnight and already-offset deadlines', () {
    expect(nepalTime('2027-01-01T19:00:00Z'), '2027-01-02 · 00:45 NPT');
    expect(nepalTime('2027-01-01T18:00:00+05:45'), '2027-01-01 · 18:00 NPT');
    expect(nepalTime(null), 'Time unavailable');
  });

  test(
    'installation sign-in and current session logout use the agreed payloads',
    () async {
      final requests = <http.Request>[];
      final api = testApi((r) async {
        requests.add(r);
        return r.url.path.endsWith('/google')
            ? jsonResponse({
                'access_token': 'synthetic-session',
                'token_type': 'Bearer',
              })
            : http.Response('', 204);
      });
      const installation = '00000000-0000-4000-8000-000000000001';
      api.token = await api.signIn('synthetic-id', installation,
          attempt: 1, nonce: 'synthetic-nonce');
      await api.logout();
      expect(requests.map((r) => r.method), ['POST', 'POST']);
      expect(requests.first.url.path, '/api/v1/auth/google');
      expect(requests.first.headers.containsKey('Authorization'), isFalse);
      expect(jsonDecode(requests.first.body), {
        'id_token': 'synthetic-id',
        'installation_id': installation,
        'login_attempt': 1,
        'login_nonce': 'synthetic-nonce',
      });
      expect(requests.last.url.path, '/api/v1/auth/logout');
      expect(
        requests.last.headers['Authorization'],
        'Bearer synthetic-session',
      );
      expect(requests.last.body, isEmpty);
    },
  );

  testWidgets('empty competition state can refresh after population',
      (tester) async {
    var calls = 0;
    final api = testApi((request) async {
      calls++;
      return jsonResponse({
        'data': calls == 1
            ? []
            : [
                {
                  'id': 1,
                  'name': 'Synthetic League',
                  'seasons': [
                    {'id': 2, 'competition_id': 1, 'name': 'Synthetic Season'}
                  ]
                }
              ]
      });
    });
    await tester.pumpWidget(MaterialApp(
        home: BrowsePage(
      api: api,
      onExpired: () {},
      onLogout: () {},
    )));
    await tester.pumpAndSettle();
    expect(find.text('No competitions are available yet.'), findsOneWidget);
    await tester.tap(find.text('Refresh competitions'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.byKey(const Key('season')), findsOneWidget);
  });

  testWidgets('a revoked session requests reauthentication', (tester) async {
    var expired = false;
    final api = testApi((_) async => http.Response('private error', 401));
    await tester.pumpWidget(
      MaterialApp(
        home: BrowsePage(
          api: api,
          onExpired: () => expired = true,
          onLogout: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(expired, isTrue);
    expect(find.text('private error'), findsNothing);
  });

  testWidgets(
    'retry continues the failed player page without losing the roster',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1300);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final pages = <String>[];
      final filters = <Map<String, String>>[];
      final api = testApi((r) async {
        if (r.url.path.endsWith('/competitions')) {
          return jsonResponse({
            'data': [
              {
                'id': 1,
                'name': 'Test League',
                'seasons': [
                  {'id': 2, 'competition_id': 1, 'name': 'Test Season'},
                ],
              },
            ],
          });
        }
        if (r.url.path.endsWith('/current')) {
          return jsonResponse({
            'data': {
              'name': 'Test week',
              'deadline_nepal': '2027-01-01T18:00:00+05:45',
              'fixtures': [
                {
                  'home': {'name': 'A'},
                  'away': {'name': 'B'},
                  'kickoff': '2027-01-01T19:00:00Z',
                },
              ],
            },
          });
        }
        final page = r.url.queryParameters['page']!;
        pages.add(page);
        if (r.url.queryParameters['search'] == 'unlisted') {
          filters.add(r.url.queryParameters);
          return jsonResponse({
            'data': [],
            'meta': {
              'current_page': 1,
              'last_page': 1,
              'total': 0,
              'per_page': 25,
            },
          });
        }
        if (pages.length == 2 || pages.length == 3) {
          return http.Response('', 503);
        }
        return jsonResponse({
          'data': [
            {
              'id': int.parse(page),
              'name': 'Test $page',
              'club': {'id': 1, 'name': 'नेपाल'},
              'price': '5.25',
              'position': 'GK',
              'status': 'active',
              'form': null,
            },
          ],
          'meta': {
            'current_page': int.parse(page),
            'last_page': 2,
            'total': 2,
            'per_page': 1,
          },
        });
      });
      await tester.pumpWidget(
        MaterialApp(
          home: BrowsePage(api: api, onExpired: () {}, onLogout: () {}),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('season')));
      await tester.pumpAndSettle();
      for (final label in [
        'Test League · Test Season',
        'Players',
        'Load more',
        'Retry',
      ]) {
        if (label == 'Retry') {
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pumpAndSettle();
        }
        if (label == 'Players') {
          expect(find.textContaining('00:45 NPT'), findsOneWidget);
        }
        await tester.tap(find.text(label).last);
        await tester.pumpAndSettle();
      }
      expect(pages, ['1', '2', '2', '2']);
      expect(find.text('Test 1'), findsOneWidget);
      expect(find.text('Test 2'), findsOneWidget);
      expect(find.textContaining('नेपाल'), findsNWidgets(2));

      expect(find.text('Load more'), findsNothing);
      await tester.enterText(find.byType(TextField), 'unlisted');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.text('No players match your search.'), findsOneWidget);
      expect(find.text('Test 1'), findsNothing);
      await tester.tap(find.text('DEF'));
      await tester.pumpAndSettle();
      expect(filters.last['position'], 'DEF');
      expect(filters.last['page'], '1');
      expect(filters.last['season_id'], '2');
      await tester.tap(find.text('Reset filters'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text,
          isEmpty);
      expect(
          tester
              .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'All'))
              .selected,
          isTrue);
      expect(find.text('Test 1'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'unlisted');
      await tester.pump();
      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Test 1'), findsOneWidget);
      expect(filters, hasLength(2));
    },
  );

  testWidgets('compact phone can expand the schedule and see an empty season',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final api = testApi((r) async {
      if (r.url.path.endsWith('/competitions')) {
        return jsonResponse({
          'data': [
            {
              'id': 1,
              'name': 'Sample',
              'seasons': [
                {'id': 1, 'name': '2027', 'competition_id': 1}
              ]
            }
          ]
        });
      }
      if (r.url.path.endsWith('/fixtures')) {
        return jsonResponse({'data': List.generate(4, (i) => {
          'id': i + 1, 'home': {'name': 'Club ${i + 1}'}, 'away': {'name': 'Visitors'},
          'kickoff': '2027-01-02T12:15:00Z', 'kickoff_status': 'upcoming',
        }), 'meta': {'current_page': 1, 'last_page': 1}});
      }
      if (r.url.path.endsWith('/current')) {
        return jsonResponse({
          'data': {
            'name': 'Sample week',
            'deadline_nepal': '2027-01-01T18:00:00+05:45',
            'fixtures': List.generate(
                4,
                (i) => {
                      'id': 4 - i,
                      'home': {'name': 'Club ${4 - i}'},
                      'away': {'name': 'Visitors'},
                      'kickoff': '2027-01-02T12:15:00Z'
                    })
          }
        });
      }
      return jsonResponse({
        'data': [],
        'meta': {'current_page': 1, 'last_page': 1, 'total': 0, 'per_page': 25}
      });
    });
    await tester.pumpWidget(MaterialApp(
        home: BrowsePage(api: api, onExpired: () {}, onLogout: () {})));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('season')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sample · 2027').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Club 4'), findsNothing);
    for (final label in ['Fixtures', 'Home']) {
      await tester.ensureVisible(find.text(label));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      if (label == 'Fixtures') {
        await tester.scrollUntilVisible(find.text('Club 4'), 100,
            scrollable: find.byType(Scrollable).first);
      }
      expect(find.textContaining('Club 4'),
          label == 'Fixtures' ? findsOneWidget : findsNothing);
    }
    await tester.scrollUntilVisible(
        find.textContaining('No players available'), 100,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Reset filters'), findsNothing);
  });

  testWidgets(
      'Newest catalogue and resumed gameweek win over pending responses',
      (t) async {
    final catalogue = Completer<http.Response>(),
        week = Completer<http.Response>();
    int reads = 0, weeks = 0;
    final api = testApi((r) async {
      if (r.url.path.endsWith('competitions')) {
        if (++reads == 1) return catalogue.future;
        return jsonResponse({
          'data': [
            {
              'id': 1,
              'name': 'New league',
              'seasons': [
                {'id': 2, 'name': '2027'}
              ]
            }
          ]
        });
      }
      if (r.url.path.endsWith('current')) {
        if (++weeks == 1) return week.future;
        return jsonResponse({
          'data': {'name': 'New week', 'fixtures': []}
        });
      }
      return jsonResponse({
        'data': [],
        'meta': {'current_page': 1, 'last_page': 1}
      });
    });
    addTearDown(api.close);
    await t.pumpWidget(MaterialApp(
        theme: fantasyTheme,
        home: BrowsePage(api: api, onExpired: () {}, onLogout: () {})));
    await t.pump();
    await t.widget<RefreshIndicator>(find.byType(RefreshIndicator)).onRefresh();
    catalogue.complete(jsonResponse({'data': []}));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('season')));
    await t.pumpAndSettle();
    await t.tap(find.text('New league · 2027'));
    await t.pumpAndSettle();
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    week.complete(jsonResponse({'data': null}));
    await t.pumpAndSettle();
    expect(find.text('New week'), findsOneWidget);
  });
}
