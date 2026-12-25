// Copied into mobile/integration_test only by the isolated CI acceptance job.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:integration_test/integration_test.dart';
import 'package:nepal_fantasy/api.dart';
import 'package:nepal_fantasy/main.dart' as app;
import 'package:nepal_fantasy/squad_contract.dart';

const base = 'http://127.0.0.1:8765/api/v1';
const token = String.fromEnvironment('NF_ANDROID_TOKEN');

Future<void> visible(WidgetTester tester, Finder finder) async {
  // Wait for actual network responses and the subsequent widget tree.
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  expect(finder, findsWidgets);
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await visible(tester, finder);
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}

Future<void> advance(String date) async {
  final result = await http.post(Uri.parse('http://127.0.0.1:8765/__nf_android_clock'),
      headers: {'Authorization': 'Bearer $token', 'Content-Type': 'text/plain'},
      body: date).timeout(const Duration(seconds: 15));
  expect(result.statusCode, 204, reason: 'Guarded test clock did not advance.');
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('Android: authenticated browse, squad selection, captain, transfers and locked state', (tester) async {
    expect(Platform.isAndroid && kDebugMode && const bool.fromEnvironment('NF_ANDROID_ACCEPTANCE'),
        isTrue, reason: 'Run only on the disposable Android acceptance emulator.');
    expect(token.isNotEmpty, isTrue, reason: 'Missing ephemeral test session.');
    expect(app.phase4ApiPreview, isTrue);
    final observer = FantasyApi(baseUrl: base)..token = token;
    addTearDown(observer.close);
    final competitions = await observer.competitions();
    final season = ((competitions.single['seasons'] as List).single as Map)['id'] as int;
    final firstRound = (await observer.currentGameweek(season))!['id'] as int;
    final roster = <SquadRosterPlayer>[];
    for (var page = 1; ; page++) {
      final result = await observer.players(season, '', null, page);
      roster.addAll(result.players.map(SquadRosterPlayer.fromJson));
      if (page == result.lastPage) break;
    }
    expect(roster, hasLength(36));
    expect(await observer.restoreSquad(season), isNull);
    final denied = await http.post(Uri.parse('http://127.0.0.1:8765/__nf_android_clock'),
        body: '2030-01-01T12:15:00Z');
    expect(denied.statusCode, 401);
    expect((await observer.currentGameweek(season))!['id'], firstRound);

    // Exercise the real SessionGate restore seam and real browse navigation;
    // do not sign in to Google or write a persistent token on the test device.
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: app.green),
          scaffoldBackgroundColor: app.background),
      home: app.SessionGate(readStoredToken: () async => token),
    ));
    await visible(tester, find.text('Explore football'));
    await tap(tester, find.byType(DropdownButtonFormField<int>));
    await tap(tester, find.text('SYNTHETIC HTTP Fantasy · Synthetic integration season').last);
    await visible(tester, find.text('Synthetic round 1'));
    // The actual Android viewport may put this control below the first fold.
    final open = find.text('Open squad · Test API');
    if (open.evaluate().isEmpty) {
      await tester.scrollUntilVisible(open, 200, scrollable: find.byType(Scrollable).first);
    }
    await tap(tester, open);
    await visible(tester, find.text('No saved squad yet'));
    expect(find.text('Select 15 players (0/15)'), findsOneWidget);
    await tap(tester, find.text('Players'));

    const quotas = {'GK': 2, 'DEF': 5, 'MID': 5, 'FWD': 3};
    final selected = <int>[];
    for (final quota in quotas.entries) {
      await tap(tester, find.widgetWithText(ChoiceChip, quota.key));
      for (final player in roster.where((p) => p.position == quota.key).take(quota.value)) {
        await tap(tester, find.byKey(ValueKey('select-${player.id}')));
        selected.add(player.id);
      }
    }
    await tap(tester, find.text('My squad'));
    await visible(tester, find.text('15/15 players'));
    expect(find.text('10.0 credits left'), findsOneWidget);
    expect(find.text('Choose captain and vice-captain'), findsOneWidget);
    final keeper = roster.firstWhere((p) => p.position == 'GK').id;
    final defender = roster.firstWhere((p) => p.position == 'DEF').id;
    await tap(tester, find.byKey(ValueKey('slot-$keeper')));
    await tap(tester, find.text('Make captain'));
    await tap(tester, find.byKey(ValueKey('slot-$defender')));
    await tap(tester, find.text('Make vice-captain'));
    await tap(tester, find.text('Review changes'));
    await visible(tester, find.text('Review squad'));
    expect(await observer.restoreSquad(season), isNull);
    await tap(tester, find.text('Save squad'));
    await visible(tester, find.text('Server confirmed the save.'));
    await visible(tester, find.text('Server gameweek $firstRound · v1'));
    final initial = await observer.restoreSquad(season);
    expect(initial!.selection.playerIds.toSet(), selected.toSet());
    expect(initial.selection.captainId, keeper);
    expect(initial.selection.viceCaptainId, defender);

    await tap(tester, find.byKey(ValueKey('slot-$defender')));
    await tap(tester, find.text('Make captain'));
    await tap(tester, find.text('Review changes'));
    await tap(tester, find.text('Save captain choices'));
    await visible(tester, find.text('Server gameweek $firstRound · v2'));
    final changed = await observer.restoreSquad(season);
    expect(changed!.selection.captainId, defender);
    expect(changed.selection.viceCaptainId, keeper);

    await advance('2030-01-01T12:15:00Z');
    final secondRound = (await observer.currentGameweek(season))!['id'] as int;
    await tap(tester, find.byTooltip('Refresh squad'));
    await visible(tester, find.text('Previous saved squad · changes for next gameweek not saved'));
    await tap(tester, find.text('Players'));
    await tap(tester, find.widgetWithText(ChoiceChip, 'MID'));
    final outgoing = roster.where((p) => p.position == 'MID' && selected.contains(p.id)).take(3).toList();
    final incoming = roster.where((p) => p.position == 'MID' && !selected.contains(p.id)).take(3).toList();
    expect(outgoing, hasLength(3));
    expect(incoming, hasLength(3));
    for (final player in outgoing) {
      await tap(tester, find.byKey(ValueKey('select-${player.id}')));
    }
    for (final player in incoming) {
      await tap(tester, find.byKey(ValueKey('select-${player.id}')));
    }
    await tap(tester, find.text('Review changes'));
    await visible(tester, find.text('Points deduction: 4'));
    expect(await observer.restoreSquad(season, gameweekId: secondRound), isNull);
    await tap(tester, find.text('Cancel'));
    expect(await observer.restoreSquad(season, gameweekId: secondRound), isNull);
    await tap(tester, find.text('Review changes'));
    await tap(tester, find.text('Confirm transfers'));
    await visible(tester, find.text('Server confirmed the transfer.'));
    await visible(tester, find.text('Server gameweek $secondRound · v1'));
    final committed = await observer.restoreSquad(season);
    expect(committed!.transferCount, 3);
    expect(committed.transferDeduction, 4);
    expect(committed.freeTransfersRemaining, 0);
    final expected = selected.toSet()..removeAll(outgoing.map((p) => p.id))..addAll(incoming.map((p) => p.id));
    expect(committed.selection.playerIds.toSet(), expected);

    await advance('2030-01-02T12:15:00Z');
    await tap(tester, find.byTooltip('Refresh squad'));
    await visible(tester, find.text('Historical selection is read-only.'));
    final lock = find.widgetWithText(FilledButton, 'Deadline passed · Locked');
    expect(tester.widget<FilledButton>(lock).onPressed, isNull);
    expect((await observer.restoreSquad(season))!.locked, isTrue);
    expect((await observer.restoreSquad(season, gameweekId: firstRound))!.selection.expectedVersion, 2);
    await tester.pumpWidget(const SizedBox());
  }, timeout: const Timeout(Duration(minutes: 8)));
}
