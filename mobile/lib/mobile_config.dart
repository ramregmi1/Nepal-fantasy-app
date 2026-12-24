import 'package:google_sign_in/google_sign_in.dart';

const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8000/api/v1',
);
const mobileServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');

// Android, staff and mobile Web IDs can share this format. Only a live exchange
// with the configured backend can establish the correct OAuth audience.
GoogleSignIn createGoogleSignIn([String raw = mobileServerClientId]) {
  final id = raw.trim();
  if (!RegExp(r'^[0-9]+-[A-Za-z0-9_-]+\.apps\.googleusercontent\.com$')
      .hasMatch(id)) {
    throw const FormatException(
        'Set GOOGLE_SERVER_CLIENT_ID to the Mobile Server Web client ID and rebuild.');
  }
  return GoogleSignIn(serverClientId: id, scopes: const ['email']);
}

String? googleFailureMessage(String code) => switch (code) {
      GoogleSignIn.kSignInCanceledError => null,
      GoogleSignIn.kNetworkError =>
        'Google is unreachable. Check the Android internet connection and retry.',
      GoogleSignIn.kSignInFailedError =>
        'Google sign-in failed. Check Play services, the app signing certificate and Mobile Server Web client ID.',
      _ => 'Google sign-in is unavailable. Please retry.',
    };
