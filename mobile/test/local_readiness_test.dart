import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nepal_fantasy/api.dart';
import 'package:nepal_fantasy/mobile_config.dart';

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
