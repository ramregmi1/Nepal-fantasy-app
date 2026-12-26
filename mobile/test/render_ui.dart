import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:nepal_fantasy/main.dart';
import 'package:nepal_fantasy/api.dart';

// Test-only fictional data. No persisted sessions or real credentials.
final boundary = GlobalKey();
final now = DateTime.utc(2027, 1, 14, 9, 30);
const clubs = [
  'Kathmandu Peaks',
  'Pokhara Lake',
  'Lalitpur City',
  'Dharan United',
  'Chitwan Reds',
  'Biratnagar FC'
];
const names = [
  'Aayush Gurung',
  'Nabin Shrestha',
  'Samir Rai',
  'Bikash Thapa',
  'Kiran Tamang',
  'Rohan Karki',
  'Sujan Shah',
  'Amrit Lama',
  'Pawan Pariyar',
  'Sanjay Magar',
  'Dipak Joshi',
  'Raj Malla',
  'Suraj Bista',
  'Rupesh Rana',
  'Sudip Oli',
  'Ajay Puri',
  'Kamal Raut',
  'Bimal Dev',
  'Rajan Das',
  'Dev Khatri'
];
FantasyApi sample({String mode = 'normal', VoidCallback? onWeek}) => FantasyApi(
    baseUrl: 'https://example.invalid/api/v1',
    client: MockClient((r) async {
      if (mode == 'error') throw TimeoutException('simulated');
      if (mode == 'loading') {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
      final path = r.url.path;
      if (path.endsWith('current')) onWeek?.call();
      if (path.endsWith('/squad')) return http.Response(jsonEncode({'data': null}), 200);
      if (path.endsWith('/fixtures')) {
        final past = mode == 'expired';
        final filter = r.url.queryParameters['kickoff_status'];
        final fixtures = [for (int i = 0; i < 5; i++) {
          'id': i + 1, 'gameweek': {'name': 'Gameweek 05', 'deadline_status': past ? 'locked' : 'open'},
          'home': {'name': clubs[(i * 2) % 6]}, 'away': {'name': clubs[(i * 2 + 1) % 6]},
          'kickoff': DateTime.utc(2027, 1, past ? 10 : 16 + i ~/ 2, 12, 15).toIso8601String(),
          'kickoff_status': past ? 'kickoff_passed' : 'upcoming',
        }];
        return http.Response(jsonEncode({'data': filter == null || filter == (past ? 'kickoff_passed' : 'upcoming') ? fixtures : [],
          'meta': {'current_page': 1, 'last_page': 1}}), 200);
      }
      final Object data = path.endsWith('competitions')
          ? [
              for (int i = 0; i < 3; i++)
                {
                  'id': i + 1,
                  'name': [
                    'Nepal Super League',
                    'Kathmandu League',
                    'National Cup'
                  ][i],
                  'seasons': [
                    {'id': i + 1, 'competition_id': i + 1, 'name': '2026/27'}
                  ]
                }
            ]
          : path.endsWith('current')
              ? {
                  'name': 'Gameweek 05',
                  'deadline_nepal': '2027-01-16T17:30:00+05:45',
                  'deadline': '2027-01-16T11:45:00Z',
                  'fixtures': [
                    for (int i = 0; i < 5; i++)
                      {
                        'id': i,
                        'home_id': (i * 2 + i ~/ 3) % 6 + 1,
                        'away_id': (i * 2 + 1 + i ~/ 3) % 6 + 1,
                        'home': {'name': clubs[(i * 2 + i ~/ 3) % 6]},
                        'away': {'name': clubs[(i * 2 + 1 + i ~/ 3) % 6]},
                        'kickoff': DateTime.utc(
                                2027, 1, 16 + i ~/ 2, 12 + (i % 2) * 2, 15)
                            .toIso8601String()
                      }
                  ]
                }
              : [
                  if (mode != 'empty')
                    for (int i = 0; i < names.length; i++)
                      {
                        'id': i + 1,
                        'name': names[i],
                        'price': ['8.50', '7.00', '5.50', '5.00'][i % 4],
                        'club': {'id': i % 6 + 1, 'name': clubs[i % 6]},
                        'position': ['FWD', 'MID', 'DEF', 'GK'][i % 4],
                        'status': i == 2 ? 'injured' : 'active',
                        'form': null
                      }
                ];
      return http.Response(
          jsonEncode({
            'data': mode == 'expired' && path.endsWith('current') ? null : data,
            'meta': {'current_page': 1, 'last_page': 1}
          }),
          200);
    }));
Future<void> shot(WidgetTester t, String name) async {
  await t.pump();
  final layer =
      boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await t.runAsync(() async {
    final image = await layer.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    File('previews/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  testWidgets('Render the mobile experience', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 844));
    await t.runAsync(() async {
      for (final font in {
        'Roboto':
            '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
        'MaterialIcons':
            '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        'Manrope': 'assets/Manrope.ttf',
        'Nepali': 'assets/Devanagari.ttf'
      }.entries) {
        final loader = FontLoader(font.key)
          ..addFont(Future.value(
              ByteData.sublistView(File(font.value).readAsBytesSync())));
        await loader.load();
      }
    });
    Future<void> mount(Widget page) async {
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
                        child: const Text('NEPAL FANTASY    /    SAMPLE DATA',
                            style: TextStyle(
                                color: Color(0xff94a3b8),
                                fontSize: 10,
                                fontFamily: 'Roboto',
                                letterSpacing: 1.5,
                                decoration: TextDecoration.none))),
                    Expanded(child: child!)
                  ]),
              home: page)));
      await t.pumpAndSettle();
    }

    Future<void> tap(Finder f) async {
      await t.tap(f.last);
      await t.pumpAndSettle();
    }

    Future<void> browse(String mode) async {
      await mount(BrowsePage(
          api: sample(mode: mode),
          showLegacyTeamPreview: true,
          clock: () => now,
          onLogout: () {},
          onExpired: () {}));
      if (mode == 'error' || mode == 'loading') return;
      if (mode == 'normal') await shot(t, 'welcome');
      await tap(find.byKey(const Key('season')));
      if (mode == 'normal') await shot(t, 'picker');
      await tap(find.text('Nepal Super League · 2026/27'));
    }

    await t.pumpWidget(const MaterialApp(home: SizedBox()));
    await t.runAsync(() => precacheImage(const AssetImage('assets/google.png'),
        t.element(find.byType(ScaffoldMessenger))));
    await mount(SignInPage(busy: false, onSignIn: () {}));
    await shot(t, 'login');
    await browse('normal');
    await shot(t, 'home');
    await tap(find.text('Players'));
    await shot(t, 'players');
    await tap(find.text(names.first));
    await shot(t, 'detail');
    await tap(find.text('Close'));
    await tap(find.text('Fixtures'));
    await shot(t, 'fixtures');
    await tap(find.text('Team'));
    await shot(t, 'pitch-empty');
    for (int i = 0; i < 15; i++) {
      final slot = find.byKey(Key('slot$i'));
      await t.ensureVisible(slot);
      await t.pumpAndSettle();
      await tap(slot);
      await tap(find.byType(ListTile).first);
    }
    for (final item in {9: 'Captain', 0: 'Vice-captain'}.entries) {
      final slot = find.byKey(Key('slot${item.key}'));
      await t.ensureVisible(slot);
      await t.pumpAndSettle();
      await tap(slot);
      await tap(find.text(item.value));
    }
    await t.drag(find.byKey(const Key('slot5')), const Offset(0, 150));
    await t.pumpAndSettle();
    await shot(t, 'pitch');
    await tap(find.text('List'));
    await shot(t, 'team-list');
    await tap(find.text('Profile'));
    await shot(t, 'profile');
    await tap(find.text('Sign out'));
    await shot(t, 'logout');
    await browse('expired');
    await shot(t, 'no-deadline');
    await browse('empty');
    await tap(find.text('Players'));
    await t.enterText(find.byType(TextField), 'abc');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    await shot(t, 'empty');
    await browse('error');
    await t.pump(const Duration(milliseconds: 500));
    await t.pumpAndSettle();
    await shot(t, 'error');
    await browse('loading');
    await shot(t, 'loading');
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    await t.pumpWidget(RepaintBoundary(
        key: boundary,
        child: MaterialApp(
            theme: fantasyTheme,
            debugShowCheckedModeBanner: false,
            home: const LaunchPage())));
    await shot(t, 'splash');
  });
}
