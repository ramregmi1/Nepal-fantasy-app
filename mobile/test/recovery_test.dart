import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nepal_fantasy/api.dart';
import 'package:nepal_fantasy/main.dart';

FantasyApi service(MockClientHandler handler) => FantasyApi(
    baseUrl: 'https://example.invalid/api/v1',
    client: MockClient(handler),
    requestTimeout: const Duration(milliseconds: 30));

class _TrackedClient extends http.BaseClient {
  _TrackedClient(this.index);
  final int index;
  bool closed = false;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (index == 1) return Completer<http.StreamedResponse>().future;
    return http.StreamedResponse(Stream.value('{"data":[]}'.codeUnits), 200);
  }

  @override
  void close() {
    closed = true;
  }
}

void main() {
  test(
      'a stalled Android read closes before retry without closing the auth client',
      () async {
    final transports = <_TrackedClient>[];
    await http.runWithClient(() async {
      final api = FantasyApi(
          baseUrl: 'https://example.invalid/api/v1',
          requestTimeout: const Duration(milliseconds: 40));
      expect(await api.competitions(), isEmpty);
      expect(transports.map((c) => c.closed), [false, true, true]);
      api.close();
      expect(transports.first.closed, isTrue);
    }, () {
      if (transports.length == 2) expect(transports[1].closed, isTrue);
      final client = _TrackedClient(transports.length);
      transports.add(client);
      return client;
    });
  });

  test('timed-out read retries once and ignores late response', () async {
    var attempts = 0;
    final late = Completer<http.Response>();
    final api = service((r) async {
      if (++attempts == 1) return late.future;
      return http.Response('{"data":[]}', 200);
    });
    addTearDown(api.close);
    expect(await api.competitions(), isEmpty);
    expect(attempts, 2);
    late.complete(http.Response('', 401));
  });
  test('never retries logout, rejected sessions or rate limits', () async {
    for (final status in [401, 429, 503]) {
      var calls = 0;
      final api = service((r) async {
        calls++;
        return http.Response('', status,
            headers: status == 503 ? {'retry-after': '20'} : {});
      });
      addTearDown(api.close);
      await expectLater(api.competitions(), throwsA(isA<ApiFailure>()));
      await expectLater(api.logout(), throwsA(isA<ApiFailure>()));
      expect(calls, 2);
    }
  });
  testWidgets('recover from timeout and retain last data when refresh fails',
      (t) async {
    var offline = true;
    final api = service((r) async {
      if (offline) throw TimeoutException('timeout');
      if (r.url.path.endsWith('competitions')) {
        return http.Response(
            '{"data":[{"name":"Test","seasons":[{"id":1,"name":"2027"}]}]}',
            200);
      }
      if (r.url.path.endsWith('current')) {
        return http.Response(
            '{"data":{"name":"Test week","fixtures":[]}}', 200);
      }
      return http.Response(
          '{"data":[{"name":"Sample player","position":"GK","club":{"name":"Sample"},"status":"active","price":"7.00"}],"meta":{"current_page":1,"last_page":2}}',
          200);
    });
    addTearDown(api.close);
    await t.binding.setSurfaceSize(const Size(390, 1200));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(MaterialApp(
        theme: fantasyTheme,
        home: BrowsePage(api: api, onExpired: () {}, onLogout: () {})));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    expect(find.text('Connection interrupted'), findsOneWidget);
    offline = false;
    await t.tap(find.text('Retry'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('season')));
    await t.pumpAndSettle();
    await t.tap(find.text('Test · 2027'));
    await t.pumpAndSettle();
    expect(find.text('Sample player'), findsOneWidget);
    offline = true;
    final refresh =
        t.widget<RefreshIndicator>(find.byType(RefreshIndicator)).onRefresh();
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await refresh;
    await t.pumpAndSettle();
    expect(find.text('Test week'), findsOneWidget);
    expect(find.text('Sample player'), findsOneWidget);
    expect(find.textContaining('Showing the last schedule'), findsOneWidget);
  });
}
