import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show debugPrintSynchronously;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nepal_fantasy/phase4_premium_preview.dart';

void main() {
  testWidgets('Render synthetic Phase 4 premium states', (t) async {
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
          ..addFont(Future.value(
              ByteData.sublistView(File(font.value).readAsBytesSync())));
        await loader.load();
      }
    });


    final clock = DateTime.utc(2026, 12, 25, 5);
    await t.pumpWidget(RepaintBoundary(key: boundary, child: DraftApp(now: () => clock)));
    await t.pumpAndSettle();

    Future<void> tap(Finder f) async {
      if (f.last.hitTestable().evaluate().isEmpty) {
        await t.ensureVisible(f.last);
        await t.pumpAndSettle();
      }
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
        final dir = Directory('build/phase4-premium-previews')..createSync(recursive: true);
        File('${dir.path}/$name.png').writeAsBytesSync(png);
        image.dispose();
        // These are mock-only renders. The existing CI workflow cannot be
        // changed in a mobile-only PR; bounded chunks allow visual review.
        if (Platform.environment['CI'] == 'true' && ['pitch', 'list', 'market'].contains(name)) {
          final encoded = base64Encode(png);
          const chunkSize = 2800;
          final count = (encoded.length + chunkSize - 1) ~/ chunkSize;
          for (var i = 0; i < count; i++) {
            final end = (i + 1) * chunkSize;
            debugPrintSynchronously('NF_PHASE4_PREVIEW $name $i/$count ${encoded.substring(i * chunkSize, end > encoded.length ? encoded.length : end)}');
          }
        }
      });
    }


    await capture('pitch');
    await tap(find.text('List'));
    await capture('list');
    await tap(find.text('Players'));
    await capture('market');
    await tap(find.byKey(const ValueKey('pick-Kiran')));
    await tap(find.byKey(const ValueKey('pick-Nima')));
    await tap(find.text('Review changes'));
    await capture('transfer-review');
    await tap(find.text('Cancel'));
    await tap(find.text('Himal League'));
    await tap(find.text('Valley Cup'));
    await tap(find.text('Pitch'));
    await capture('initial-empty');
    await tap(find.text('Valley Cup'));
    await tap(find.text('Monsoon Shield'));
    await capture('deadline-locked');
    await t.pumpWidget(const SizedBox());
  });
}
