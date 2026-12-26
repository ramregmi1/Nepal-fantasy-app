import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nepal_fantasy/main.dart';

void main() {
  testWidgets('registration verifies code then signs in; reset requests code', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final calls = <String>[];
    final payloads = <Map<String, String>>[];
    await t.pumpWidget(MaterialApp(theme: fantasyTheme, home: SignInPage(
      busy: false, onSignIn: () {}, onEmailAction: (action, data) async {
        calls.add(action); payloads.add(data);
        return action == 'register' || action == 'forgot-password' ? 'challenge-test' : '';
      },
    )));
    await t.pumpAndSettle();
    Future<void> tap(Finder target) async {
      await t.ensureVisible(target); await t.pumpAndSettle(); await t.tap(target); await t.pumpAndSettle();
    }
    Future<void> fill(String label, String value) async {
      final target = find.byKey(ValueKey(label));
      await t.ensureVisible(target); await t.enterText(target, value); await t.pumpAndSettle();
    }
    await tap(find.byKey(const ValueKey('auth-mode-toggle')));
    await fill('Full name', 'Synthetic Fan');
    await fill('Email address', 'demo@example.invalid');
    await fill('Password', 'synthetic-password');
    await fill('Confirm password', 'different-password');
    await tap(find.text('Create account'));
    expect(calls, isEmpty);
    await fill('Confirm password', 'synthetic-password');
    await tap(find.text('Create account'));
    expect(calls, ['register']);
    expect(find.text('Verify your email'), findsOneWidget);
    await fill('8-digit code', '12345678');
    await tap(find.text('Verify email'));
    expect(payloads.last['challenge_id'], 'challenge-test');
    expect(find.text('Welcome back'), findsOneWidget);
    await fill('Password', 'synthetic-password');
    await tap(find.widgetWithText(FilledButton, 'Sign in'));
    expect(calls.last, 'login');
    await tap(find.widgetWithText(TextButton, 'Forgot password?'));
    await tap(find.text('Send reset code'));
    expect(calls.last, 'forgot-password');
    await fill('8-digit code', '12345678');
    await fill('New password', 'new-synthetic-password');
    await fill('Confirm password', 'new-synthetic-password');
    await tap(find.text('Set new password'));
    expect(calls.last, 'reset-password');
    expect(find.text('Welcome back'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
