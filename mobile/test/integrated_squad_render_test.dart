import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nepal_fantasy/design.dart';
import 'package:nepal_fantasy/squad_builder_page.dart';
import 'squad_contract_test.dart' as f;

void main() {
  testWidgets('Render actual squad editor with synthetic HTTP fixtures', (t) async {
    await t.binding.setSurfaceSize(const Size(412, 915));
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
          ..addFont(Future.value(ByteData.sublistView(File(font.value).readAsBytesSync())));
        await loader.load();
      }
    });

    const names = ['Aarav Thapa', 'Suman Lama', 'Nima Rai', 'Kiran Shah',
      'Dipak Joshi', 'Sudip Oli', 'Biren Tamang', 'Nabin Shrestha', 'Rohan Karki',
      'Sujan Magar', 'Anish Rana', 'Prakash Das', 'Bikash Gurung', 'Amrit Dev',
      'Rajan Pariyar', 'Roshan Bista'];
    const clubs = ['Synthetic Peaks', 'Synthetic Lakes', 'Synthetic Valley', 'Synthetic Reds'];

    Future<void> mount({bool empty = false, bool locked = false}) async {
      final api = f.apiFor((r) async {
        if (r.url.path.endsWith('/players')) {
          final page = int.parse(r.url.queryParameters['page']!);
          return http.Response(jsonEncode({'data': [
            for (var id = page == 1 ? 1 : 9; id <= (page == 1 ? 8 : 16); id++)
              {'id': id, 'name': names[id - 1], 'position': f.position(id),
                'price': '6.00', 'status': id == 6 ? 'injured' : 'active',
                'club': {'id': id % 4 + 1, 'name': clubs[id % 4]}},
          ], 'meta': {'current_page': page, 'last_page': 2}}), 200);
        }
        if (r.url.path.endsWith('/preview')) return f.quote(f.selection(version: 1, replacement: true));
        return f.catalog(r, empty ? null : f.snapshot(f.selection(), locked: locked));
      });
      await t.pumpWidget(RepaintBoundary(key: boundary, child: MaterialApp(
        key: UniqueKey(), theme: fantasyTheme, debugShowCheckedModeBanner: false,
        home: SquadBuilderPage(api: api, seasonId: f.season, onExpired: () {}, now: () => f.clock),
      )));
      await t.pumpAndSettle();
    }

    Future<void> tap(Finder finder) async {
      await t.ensureVisible(finder);
      await t.pumpAndSettle();
      await t.tap(finder);
      await t.pumpAndSettle();
    }

    Future<void> capture(String name) async {
      expect(t.takeException(), isNull);
      await t.pump();
      final layer = boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await t.runAsync(() async {
        final image = await layer.toImage(pixelRatio: 1);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final dir = Directory('build/integrated-squad-renders')..createSync(recursive: true);
        File('${dir.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        image.dispose();
      });
    }

    await mount(empty: true);
    await capture('01-empty');
    await mount();
    await capture('02-team');
    await tap(find.byKey(const ValueKey('choose-captain')));
    await capture('03-captain');
    await tap(find.byKey(const ValueKey('leader-4')));
    await tap(find.byKey(const ValueKey('choose-vice-captain')));
    await capture('04-vice-captain');
    await tap(find.byKey(const ValueKey('leader-5')));
    await t.ensureVisible(find.byKey(const ValueKey('slot-12')));
    await t.pumpAndSettle();
    await capture('05-pitch-bench');
    await tap(find.text('Players'));
    await capture('06-market');
    await tap(find.widgetWithText(ChoiceChip, 'MID'));
    await tap(find.byKey(const ValueKey('select-8')));
    await tap(find.byKey(const ValueKey('select-16')));
    await tap(find.text('Review changes'));
    await capture('07-transfer-review');
    await tap(find.text('Cancel'));
    await mount(locked: true);
    await capture('08-locked');
    await t.binding.setSurfaceSize(const Size(360, 780));
    await mount();
    await capture('09-compact');
    await t.pumpWidget(const SizedBox());
  });
}
