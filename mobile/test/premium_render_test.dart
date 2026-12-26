import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nepal_fantasy/main.dart';
import 'package:nepal_fantasy/team_hub.dart';
import 'squad_contract_test.dart' as f;

import 'render_ui.dart' show sample, now, names;

void main() {
  testWidgets('Phase 3 premium screens render with fictional data', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final boundary = GlobalKey();
    await t.runAsync(() async {
      final root = Platform.environment['FLUTTER_ROOT'];
      final fonts = {
        if (root != null)
          'MaterialIcons': '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        'Manrope': 'assets/Manrope.ttf',
        'Nepali': 'assets/Devanagari.ttf',
      };
      for (final font in fonts.entries) {
        if (!File(font.value).existsSync()) continue;
        final loader = FontLoader(font.key)
          ..addFont(Future.value(
              ByteData.sublistView(File(font.value).readAsBytesSync())));
        await loader.load();
      }
    });

    Future<void> mount(Widget page, {bool settle = true}) async {
      await t.pumpWidget(RepaintBoundary(
          key: boundary,
          child: MaterialApp(
              key: UniqueKey(),
              theme: fantasyTheme,
              debugShowCheckedModeBanner: false,
              builder: (_, child) => Column(children: [
                    Container(
                        height: 22,
                        color: const Color(0xff081426),
                        alignment: Alignment.center,
                        child: const Text('SYNTHETIC UI PREVIEW',
                            style: TextStyle(
                                color: Color(0xff94a3b8),
                                fontFamily: 'Manrope',
                                fontSize: 10,
                                decoration: TextDecoration.none))),
                    Expanded(child: child!)
                  ]),
              home: page)));
      if (settle) {
        await t.pumpAndSettle();
      } else {
        await t.pump();
      }
    }

    Future<void> tap(Finder f) async {
      await t.ensureVisible(f.last);
      await t.pumpAndSettle();
      await t.tap(f.last);
      await t.pumpAndSettle();
    }

    Future<void> capture(String name) async {
      expect(t.takeException(), isNull);
      await t.pump();
      final layer =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await layer.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final png = bytes!.buffer.asUint8List();
        final dir = Directory('build/premium-previews')..createSync(recursive: true);
        File('${dir.path}/$name.png').writeAsBytesSync(png);
        image.dispose();

      });
    }

    Future<void> browse(String mode) async {
      final api = sample(mode: mode);
      addTearDown(api.close);
      await mount(BrowsePage(
          api: api,
          clock: () => now,
          name: 'Demo Supporter',
          email: 'demo@example.invalid',
          onLogout: () {},
          onExpired: () {}));
      expect(find.text('Team'), findsOneWidget);
      if (mode == 'error') return;
      await tap(find.byKey(const Key('season')));
      if (mode == 'normal') await capture('season-picker');
      await tap(find.text('Nepal Super League · 2026/27'));
    }

    await mount(const LaunchPage(), settle: false);
    await t.pump(const Duration(milliseconds: 250));
    await capture('splash');
    await t.pumpWidget(const MaterialApp(home: SizedBox()));
    await t.runAsync(() async {
      for (final asset in ['assets/google.png', 'assets/nepal-login-hero.jpg']) {
        await precacheImage(AssetImage(asset), t.element(find.byType(ScaffoldMessenger)));
      }
    });
    Future<String?> previewAction(String action, Map<String, String> data) async =>
        action == 'register' || action == 'forgot-password' ? 'synthetic-challenge' : '';
    await mount(SignInPage(busy: false, onSignIn: () {}, onEmailAction: previewAction));
    await capture('sign-in');
    await tap(find.byKey(const ValueKey('auth-mode-toggle')));
    await capture('sign-up');
    for (final field in {
      'Full name': 'Demo Supporter', 'Email address': 'demo@example.invalid',
      'Password': 'synthetic-password', 'Confirm password': 'synthetic-password',
    }.entries) {
      final finder = find.byKey(ValueKey(field.key));
      await t.ensureVisible(finder); await t.enterText(finder, field.value); await t.pumpAndSettle();
    }
    await tap(find.text('Create account'));
    await capture('verify-email');
    await mount(SignInPage(busy: false, onSignIn: () {}, onEmailAction: previewAction));
    await tap(find.text('Forgot password?'));
    await capture('forgot-password');
    await t.enterText(find.byKey(const ValueKey('Email address')), 'demo@example.invalid');
    await tap(find.text('Send reset code'));
    await capture('reset-password');
    final guideApi = sample();
    addTearDown(guideApi.close);
    await mount(BrowsePage(api: guideApi, name: 'Demo Supporter', email: 'demo@example.invalid',
      provider: 'email', guidedHome: true, clock: () => now, onLogout: () {}, onExpired: () {}));
    await capture('choose-competition');
    await tap(find.text('Nepal Super League · 2026/27'));
    await capture('guided-home');
    final teamAction = find.text('Create Team');
    expect(teamAction, findsOneWidget);
    await tap(teamAction);
    await capture('guided-team-entry');
    await tap(find.text('Profile'));
    await capture('email-profile');
    await browse('normal');
    await capture('home');
    await tap(find.text('Players'));
    await capture('players');
    await tap(find.text(names.first));
    await capture('player-detail');
    await tap(find.text('Close'));
    await tap(find.text('Fixtures'));
    await capture('fixtures');
    await tap(find.text('Team'));
    await capture('team-hub');
    await tap(find.text('Points & rankings'));
    await capture('points-unavailable');
    await t.pageBack(); await t.pumpAndSettle();
    await tap(find.text('Game rules'));
    await capture('game-rules');
    await t.pageBack(); await t.pumpAndSettle();
    await tap(find.text('Profile'));
    await capture('profile');
    await t.ensureVisible(find.text('Compact cards'));
    await t.pumpAndSettle();
    await capture('profile-preferences');
    final savedApi = f.apiFor((_) async => f.data(f.snapshot(f.selection())));
    addTearDown(savedApi.close);
    await mount(Scaffold(appBar: AppBar(title: const Text('My Team')), body: SafeArea(child: ListView(
      padding: const EdgeInsets.all(16), children: [TeamHub(api: savedApi, seasonId: f.season, onExpired: () {})],
    ))));
    await capture('saved-team-hub');
    await browse('expired');
    expect(find.text('No upcoming deadline'), findsOneWidget);
    await capture('no-deadline');
    await tap(find.text('Fixtures'));
    await tap(find.text('Past kickoff'));
    expect(find.text('Kickoff passed'), findsWidgets);
    t.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await t.pumpAndSettle();
    await capture('historical-fixtures');
    await browse('empty');
    await tap(find.text('Players'));
    await capture('empty-players');
    final slowApi = sample(mode: 'loading');
    addTearDown(slowApi.close);
    await mount(BrowsePage(api: slowApi, clock: () => now,
        onLogout: () {}, onExpired: () {}), settle: false);
    await capture('loading');
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    await browse('error');
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();
    await capture('connection-error');
    await t.binding.setSurfaceSize(const Size(360, 780));
    await mount(SignInPage(busy: false, onSignIn: () {}, onEmailAction: previewAction));
    await tap(find.byKey(const ValueKey('auth-mode-toggle')));
    await capture('compact-sign-up');
    await mount(SignInPage(busy: false, message: 'Unable to connect. Please retry.', onSignIn: () {}, onEmailAction: previewAction));
    await capture('sign-in-error');
    await t.pumpWidget(const SizedBox());
  });
}
