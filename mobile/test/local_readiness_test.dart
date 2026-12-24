import 'dart:async';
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
    await api.signIn('synthetic', '00000000-0000-4000-8000-000000000001');
    expect(sent.url.toString(), 'http://10.0.2.2:8000/api/v1/auth/google');
    expect(sent.headers.containsKey('Authorization'), isFalse);
  });
  testWidgets('timed-out sign-in prevents another exchange until settled',
      (tester) async {
    final lateResponse = Completer<http.Response>();
    var calls = 0;
    final api = FantasyApi(
      baseUrl: 'https://example.invalid/api/v1',
      requestTimeout: const Duration(seconds: 1),
      client: MockClient((_) async {
        calls++;
        if (calls == 1) return lateResponse.future;
        return http.Response('{"access_token":"fresh-session"}', 200);
      }),
    );
    addTearDown(api.close);
    final first = expectLater(api.signIn('synthetic', 'installation'),
        throwsA(isA<ApiFailure>().having((e) => e.message, 'hint',
            contains('timed out'))));
    await tester.pump(const Duration(seconds: 2));
    await first;
    await expectLater(api.signIn('synthetic', 'installation'),
        throwsA(isA<ApiFailure>().having((e) => e.message, 'hint',
            contains('still finishing'))));
    expect(calls, 1);
    lateResponse.complete(http.Response('{"access_token":"late-session"}', 200));
    await tester.pump();
    expect(api.token, isNull);
    final retry = api.signIn('synthetic', 'installation');
    await tester.pump();
    expect(await retry, 'fresh-session');
    expect(calls, 2);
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
          api.signIn('synthetic', 'synthetic'),
          throwsA(isA<ApiFailure>()
              .having((e) => e.message, 'hint', contains(entry.value))
              .having((e) => e.message, 'redacted',
                  isNot(contains('private diagnostic')))));
    });
  }
}
