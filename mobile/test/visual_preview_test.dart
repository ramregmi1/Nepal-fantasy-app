// Opt-in screenshots from real Flutter widgets and fictional HTTP responses only.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nepal_fantasy/api.dart';
import 'package:nepal_fantasy/main.dart';

const enabled = bool.fromEnvironment('NF_UI_PREVIEW');

http.Response response(Object body) => http.Response(
  jsonEncode(body), 200, headers: {'content-type': 'application/json'});

void main() {
  testWidgets('export fictional mobile UI previews', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final boundaryKey = GlobalKey();
    final api = FantasyApi(baseUrl: 'https://example.invalid/api/v1',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/competitions')) {
          return response({'data': [
            {'id': 1, 'name': 'SYNTHETIC Nepal Fantasy', 'seasons': [
              {'id': 2, 'competition_id': 1, 'name': 'Demo season'}
            ]}
          ]});
        }
        if (request.url.path.endsWith('/current')) {
          return response({'data': {
            'name': 'Synthetic Gameweek 2', 'deadline_nepal': '2027-01-02T16:30:00+05:45',
            'fixtures': [
              {'id': 1, 'home': {'id': 1, 'name': 'Demo City'},
                'away': {'id': 2, 'name': 'Demo United'}, 'kickoff': '2027-01-02T12:15:00Z'},
              {'id': 2, 'home': {'id': 3, 'name': 'Demo Rovers'},
                'away': {'id': 4, 'name': 'Demo Athletic'}, 'kickoff': '2027-01-02T13:15:00Z'}
            ],
          }});
        }
        return response({'data': [
          for (var i = 0; i < 8; i++) {
            'id': i + 1, 'name': 'Demo Player ${i + 1}',
            'position': ['GK', 'DEF', 'MID', 'FWD'][i % 4],
            'club': {'id': 1, 'name': 'Demo City'},
            'price': '6.50', 'status': i == 3 ? 'injured' : 'active', 'form': null,
          }
        ], 'meta': {'current_page': 1, 'last_page': 1, 'total': 8, 'per_page': 25}});
      }));
    addTearDown(api.close);

    Future<void> capture(String name) async {
      await tester.pumpAndSettle();
      final boundary = boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        final dir = Directory('build/ui-preview')..createSync(recursive: true);
        await File('${dir.path}/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      });
      expect(tester.takeException(), isNull);
    }

    await tester.pumpWidget(RepaintBoundary(key: boundaryKey,
      child: NepalFantasyApp(home: SignInPage(busy: false, onSignIn: () {}))));
    await capture('01-sign-in');
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(RepaintBoundary(key: boundaryKey,
      child: NepalFantasyApp(home: BrowsePage(api: api, onExpired: () {},
        onLogout: () {}, showSquadPreview: false))));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('SYNTHETIC Nepal Fantasy · Demo season').last);
    await capture('02-overview');
    await tester.tap(find.text('Matches'));
    await capture('03-matches');
    await tester.tap(find.text('Roster'));
    await capture('04-player-market');
    await tester.tap(find.text('Demo Player 1'));
    await capture('05-player-details');
  }, skip: !enabled);
}
