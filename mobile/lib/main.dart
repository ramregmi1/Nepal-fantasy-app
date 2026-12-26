import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter/services.dart';
import 'api.dart';
import 'mobile_config.dart';

import 'design.dart';
import 'stadium.dart';
import 'team_hub.dart';
import 'draft/premium_pitch.dart' show ClubKit;
export 'design.dart';
part 'browse.dart';
part 'cards.dart';
part 'team.dart';

const tokenKey = 'mobile_token_v1';
const installationKey = 'installation_uuid_v1';
const loginAttemptKey = 'mobile_login_attempt_v1';

// Phase 3 schedules are modern Nepal time (UTC+05:45), regardless of phone zone.
String nepalTime(Object? timestamp) {
  final instant = DateTime.tryParse(timestamp?.toString() ?? '');
  if (instant == null || !instant.isUtc) return 'Time unavailable';
  final local = instant.add(const Duration(hours: 5, minutes: 45));
  final iso = local.toIso8601String();
  return '${iso.substring(0, 10)} · ${iso.substring(11, 16)} NPT';
}

void main() => runApp(const NepalFantasyApp());

class NepalFantasyApp extends StatelessWidget {
  const NepalFantasyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Nepal Fantasy',
        debugShowCheckedModeBanner: false,
        theme: fantasyTheme,
        home: const SessionGate(),
      );
}

class SessionGate extends StatefulWidget {
  const SessionGate({super.key, this.readStoredToken});
  // Narrow test seam for delayed or failed secure-storage restoration.
  final Future<String?> Function()? readStoredToken;
  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  final storage = const FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true));
  FantasyApi? api;
  GoogleSignIn? google;
  bool booting = true;
  bool busy = false;
  String? message;

  @override
  void initState() {
    super.initState();
    restore();
  }

  Future<void> restore() async {
    setState(() {
      booting = true;
      message = null;
    });
    try {
      final client = api ??= FantasyApi(baseUrl: apiBaseUrl);
      client.token =
          await (widget.readStoredToken?.call() ?? storage.read(key: tokenKey));
    } on ArgumentError {
      message = 'Check API_BASE_URL and rebuild with a valid API address.';
    } on FormatException {
      message = 'Check API_BASE_URL and rebuild with a valid API address.';
    } catch (_) {
      api?.close();
      api = null;
      message = 'Unable to read secure storage. Please retry.';
    } finally {
      if (mounted) setState(() => booting = false);
    }
  }

  Future<void> signIn() async {
    if (busy || booting || !mounted) return;
    // Claim the sign-in operation before any await, including restore().
    setState(() {
      busy = true;
      message = null;
    });
    try {
      if (api == null) await restore();
      final client = api;
      if (client == null || !mounted || client.token != null) return;
      GoogleSignInAccount? account;
      String? idToken;
      try {
        google ??= createGoogleSignIn();
        account = await google!.signIn();
        if (account == null) return;
        idToken = (await account.authentication).idToken;
      } on FormatException {
        message =
            'Set GOOGLE_SERVER_CLIENT_ID to the Mobile Server Web client ID and rebuild.';
        return;
      } on PlatformException catch (e) {
        message = googleFailureMessage(e.code);
        return;
      }
      if (idToken == null || idToken.isEmpty) {
        throw const ApiFailure(
            0, 'Google did not return an ID token. Check OAuth setup.');
      }
      var installation = await storage.read(key: installationKey);
      if (installation == null) {
        installation = const Uuid().v4();
        await storage.write(key: installationKey, value: installation);
      }
      final savedAttempt = await storage.read(key: loginAttemptKey);
      final previous = savedAttempt == null ? 0 : int.tryParse(savedAttempt);
      if (previous == null || previous < 0 || previous >= 2147483647) {
        throw const ApiFailure(
            0, 'Unable to read sign-in attempt state. Contact support.');
      }
      final attempt = previous + 1;
      await storage.write(key: loginAttemptKey, value: '$attempt');
      final value = await client.signIn(idToken, installation,
          attempt: attempt, nonce: const Uuid().v4(), onSlow: () {
        if (mounted) {
          setState(() => message =
              'Sign-in is taking longer than expected. Retrying safely…');
        }
      });
      message = null;
      client.token = value;
      try {
        await storage.write(key: tokenKey, value: value);
      } catch (_) {
        try {
          await client.logout();
        } catch (_) {}
        client.token = null;
        throw const ApiFailure(0, 'Unable to store your session securely.');
      }
    } on ApiFailure catch (e) {
      message =
          e.unauthorized ? 'Google sign-in could not be verified.' : e.message;
    } catch (_) {
      message = 'Sign-in failed. Please try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> endSession({bool expired = false}) async {
    if (busy) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      if (!expired) {
        try {
          await api!.logout();
        } on ApiFailure catch (e) {
          if (!e.unauthorized) rethrow;
        }
      }
      // Delete from storage before changing the screen.
      await storage.delete(key: tokenKey);
      api!.token = null;
      try {
        await (google ??= createGoogleSignIn()).signOut();
      } catch (_) {} // Local/API sessions are already revoked.
      if (expired) message = 'Session expired. Please sign in again.';
    } on ApiFailure catch (e) {
      message = 'Could not sign out: ${e.message}';
    } catch (_) {
      message = 'Could not clear secure storage. Try signing out again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    api?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (booting) return const LaunchPage();
    if (api?.token != null) {
      return BrowsePage(
        api: api!,
        name: google?.currentUser?.displayName,
        email: google?.currentUser?.email,
        onExpired: () {
          unawaited(endSession(expired: true));
        },
        onLogout: () {
          unawaited(endSession());
        },
        signingOut: busy,
        sessionMessage: message,
      );
    }
    return SignInPage(busy: busy, message: message, onSignIn: signIn);
  }
}
