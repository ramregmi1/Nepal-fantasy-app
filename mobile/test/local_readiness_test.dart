import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nepal_fantasy/api.dart';
import 'package:nepal_fantasy/mobile_config.dart';
import 'package:nepal_fantasy/main.dart';

void main() {
  const synthetic = '000000000000-synthetic.apps.googleusercontent.com';
  test('server audience is passed to GoogleSignIn as serverClientId', () {
    final google = createGoogleSignIn(' $synthetic ');
    expect(google.serverClientId, synthetic);
    expect(google.clientId, isNull);
    expect(google.scopes, contains('email'));
    if (mobileServerClientId == synthetic) {
      expect(createGoogleSignIn().serverClientId, synthetic);
    }
  });
  test('invalid build settings never enter the Google chooser', () {
    for (final value in [
      '',
      'example.invalid',
      'bad value',
      '$synthetic.invalid'
    ]) {
      expect(() => createGoogleSignIn(value), throwsFormatException);
    }
  });
  test('Google cancellation stays silent and errors have actionable hints', () {
    expect(googleFailureMessage(GoogleSignIn.kSignInCanceledError), isNull);
    expect(
        googleFailureMessage(GoogleSignIn.kNetworkError), contains('internet'));
    expect(googleFailureMessage(GoogleSignIn.kSignInFailedError),
        contains('signing certificate'));
    expect(
        googleFailureMessage('private diagnostic'), isNot(contains('private')));
  });
  test('emulator uses the expected API path without sending a prior session',
      () async {
    late http.Request sent;
    final api = FantasyApi(
        baseUrl: 'http://10.0.2.2:8000/api/v1/',
        client: MockClient((request) async {
          sent = request;
          return http.Response('{"access_token":"synthetic"}', 200);
        }));
    addTearDown(api.close);
    await api.signIn('synthetic', '00000000-0000-4000-8000-000000000001',
        attempt: 1, nonce: 'synthetic-nonce');
    expect(sent.url.toString(), 'http://10.0.2.2:8000/api/v1/auth/google');
    expect(sent.headers.containsKey('Authorization'), isFalse);
  });
  testWidgets('slow and retried exchange preserves the late successful token',
      (tester) async {
    final lateResponse = Completer<http.Response>();
    final retryResponse = Completer<http.Response>();
    final requests = <Map<String, dynamic>>[];
    var slowNotices = 0;
    final api = FantasyApi(
      baseUrl: 'https://example.invalid/api/v1',
      requestTimeout: const Duration(seconds: 1),
      client: MockClient((r) async {
        requests.add(jsonDecode(r.body) as Map<String, dynamic>);
        return requests.length == 1 ? lateResponse.future : retryResponse.future;
      }),
    );
    addTearDown(api.close);
    final first = api.signIn('synthetic', 'installation',
        attempt: 1, nonce: 'attempt-one', onSlow: () => slowNotices++);
    await tester.pump(const Duration(seconds: 2));
    expect(slowNotices, 1);
    expect(requests, hasLength(2));
    expect(requests.first, requests.last);
    await expectLater(api.signIn('synthetic', 'installation',
        attempt: 2, nonce: 'attempt-two'),
        throwsA(isA<ApiFailure>().having((e) => e.message, 'hint',
            contains('already in progress'))));
    lateResponse.complete(http.Response('{"access_token":"same-session"}', 200));
    await tester.pump();
    expect(await first, 'same-session');
    retryResponse.complete(http.Response('{"access_token":"same-session"}', 200));
    await tester.pump();
  });

  testWidgets('hard timeout releases the guard for a newer attempt',
      (tester) async {
    final firstResponse = Completer<http.Response>();
    final replayResponse = Completer<http.Response>();
    final requests = <Map<String, dynamic>>[];
    final api = FantasyApi(
      baseUrl: 'https://example.invalid/api/v1',
      requestTimeout: const Duration(seconds: 1),
      client: MockClient((r) async {
        requests.add(jsonDecode(r.body) as Map<String, dynamic>);
        if (requests.length == 1) return firstResponse.future;
        if (requests.length == 2) return replayResponse.future;
        return http.Response('{"access_token":"fresh-session"}', 200);
      }),
    );
    addTearDown(api.close);
    final first = expectLater(
        api.signIn('synthetic', 'installation', attempt: 1, nonce: 'attempt-one'),
        throwsA(isA<ApiFailure>().having((e) => e.message, 'hint',
            contains('timed out'))));
    await tester.pump(const Duration(seconds: 5));
    await first;
    expect(requests, hasLength(2));
    final next = api.signIn('synthetic', 'installation',
        attempt: 2, nonce: 'attempt-two');
    await tester.pump();
    expect(await next, 'fresh-session');
    expect(requests.last['login_attempt'], 2);
    firstResponse.complete(http.Response('{"access_token":"late-session"}', 200));
    replayResponse.complete(http.Response('', 409));
    await tester.pump();
    expect(api.token, isNull);
  });

  testWidgets('concurrent retry cannot re-enter secure storage restore',
      (tester) async {
    var reads = 0;
    final delayed = Completer<String?>();
    await tester.pumpWidget(MaterialApp(home: SessionGate(
      readStoredToken: () {
        reads++;
        if (reads == 1) return Future<String?>.error(StateError('synthetic'));
        return delayed.future;
      },
    )));
    await tester.pumpAndSettle();
    expect(find.text('Unable to read secure storage. Please retry.'), findsOneWidget);
    final callback = tester.widget<SignInPage>(find.byType(SignInPage)).onSignIn;
    callback();
    callback();
    await tester.pump();
    expect(reads, 2);
    delayed.completeError(StateError('synthetic retry'));
    await tester.pumpAndSettle();
    expect(find.text('Unable to read secure storage. Please retry.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('rejects nonlocal cleartext and wrong API paths', () {
    for (final url in [
      'http://example.invalid/api/v1',
      'https://example.invalid/api/v2',
      'http://10.0.2.2:8000'
    ]) {
      expect(() => FantasyApi(baseUrl: url), throwsArgumentError);
    }
  });
  for (final entry in {
    404: 'route',
    503: 'OAuth',
    0: 'port 8000',
    408: 'timed out',
    200: 'Unexpected'
  }.entries) {
    test('safe sign-in error for simulated ${entry.key}', () async {
      final api = FantasyApi(
          baseUrl: 'http://10.0.2.2:8000/api/v1',
          client: MockClient((_) async {
            if (entry.key == 0) {
              throw http.ClientException('private diagnostic');
            }
            if (entry.key == 408) throw TimeoutException('private diagnostic');
            return http.Response('private diagnostic', entry.key);
          }));
      addTearDown(api.close);
      await expectLater(
          api.signIn('synthetic', 'synthetic', attempt: 1, nonce: 'test-nonce'),
          throwsA(isA<ApiFailure>()
              .having((e) => e.message, 'hint', contains(entry.value))
              .having((e) => e.message, 'redacted',
                  isNot(contains('private diagnostic')))));
    });
  }
  test('connection hint follows configured local API port without exposing diagnostics', () async {
    final api = FantasyApi(baseUrl: 'http://10.0.2.2:8002/api/v1',
      client: MockClient((_) async => throw http.ClientException('private diagnostic')));
    addTearDown(api.close);
    await expectLater(api.emailAction('login', {}), throwsA(isA<ApiFailure>()
      .having((e) => e.message, 'port', contains('8002'))
      .having((e) => e.message, 'redaction', isNot(contains('private diagnostic')))));
  });

  testWidgets('email request tolerates slow response without replaying writes', (tester) async {
    final response = Completer<http.Response>();
    var calls = 0;
    final api = FantasyApi(baseUrl: 'http://10.0.2.2:8002/api/v1',
      requestTimeout: const Duration(seconds: 1),
      emailRequestTimeout: const Duration(seconds: 3),
      client: MockClient((_) { calls++; return response.future; }));
    addTearDown(api.close);
    final result = api.emailAction('register', {});
    await tester.pump(const Duration(seconds: 2));
    expect(calls, 1);
    response.complete(http.Response('{"challenge_id":"synthetic"}', 202));
    await tester.pump();
    expect((await result)['challenge_id'], 'synthetic');
    expect(calls, 1);
  });

}
