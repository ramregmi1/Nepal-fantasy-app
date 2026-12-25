import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nepal_fantasy/main.dart';
import 'render_ui.dart' show sample, now;

void main() {
  testWidgets(
      'Draft works with expired week and survives tabs, excludes selected players and isolates seasons',
      (t) async {
    final api = sample(mode: 'expired');
    addTearDown(api.close);
    await t.binding.setSurfaceSize(const Size(390, 920));
    addTearDown(() => t.binding.setSurfaceSize(null));
    Future<void> tap(Finder f) async {
      await t.ensureVisible(f.last);
      await t.pumpAndSettle();
      await t.tap(f.last);
      await t.pumpAndSettle();
    }

    await t.pumpWidget(MaterialApp(
        theme: fantasyTheme,
        home: BrowsePage(
            showLegacyTeamPreview: true,
            api: api, clock: () => now, onLogout: () {}, onExpired: () {})));
    await t.pumpAndSettle();
    await tap(find.byKey(const Key('season')));
    await tap(find.text('Nepal Super League · 2026/27'));
    await tap(find.text('Team'));
    await tap(find.byKey(const Key('slot1')));
    await tap(find.byKey(const Key('pick3')));
    await tap(find.byKey(const Key('slot2')));
    expect(find.byKey(const Key('pick3')), findsNothing);
    await tap(find.byKey(const Key('pick7')));
    await tap(find.byKey(const Key('slot1')));
    await tap(find.text('Captain'));
    expect(find.text('C'), findsOneWidget);
    await tap(find.text('List'));
    expect(find.text('Samir Rai C'), findsOneWidget);
    await tap(find.text('Home'));
    await tap(find.text('Team'));
    expect(find.textContaining('2/15'), findsOneWidget);
    await tap(find.byKey(const Key('season')));
    await tap(find.text('Kathmandu League · 2026/27'));
    expect(find.textContaining('0/15'), findsOneWidget);
  });
}
