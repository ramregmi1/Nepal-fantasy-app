import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nepal_fantasy/api.dart';
import 'package:nepal_fantasy/squad_builder_page.dart';
import 'package:nepal_fantasy/squad_contract.dart';
import 'package:nepal_fantasy/squad_editor.dart';
import 'package:nepal_fantasy/squad_session.dart';
import 'squad_contract_test.dart' as f;

Future<void> open(WidgetTester tester, FantasyApi api, {VoidCallback? onExpired}) async {
  await tester.binding.setSurfaceSize(const Size(412, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(home: SquadBuilderPage(
    api: api, seasonId: f.season, onExpired: onExpired ?? () {}, now: () => f.clock,
  )));
  await tester.pumpAndSettle();
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

SquadSelection fromBody(Map<String, dynamic> body) => SquadSelection(
  seasonId: body['season_id'] as int, gameweekId: body['gameweek_id'] as int,
  expectedVersion: body['expected_version'] as int,
  playerIds: List<int>.from(body['player_ids'] as List),
  starterIds: List<int>.from(body['starter_ids'] as List),
  reserveKeeperId: body['reserve_keeper_id'] as int,
  outfieldBenchIds: List<int>.from(body['outfield_bench_ids'] as List),
  captainId: body['captain_id'] as int, viceCaptainId: body['vice_captain_id'] as int,
);

void main() {
  test('editor preserves server roles and validates empty, quota and budget', () {
    final roster = [for (var id = 1; id <= 16; id++)
      SquadRosterPlayer(id, 'Synthetic $id', f.position(id), 'Synthetic club', 12, false)];
    final round = SquadRound(f.round, f.season, 'Synthetic round', DateTime.parse(f.cutoff), f.npt);
    final e = SquadEditor(SquadWorkspace(f.season, round, null, roster));
    expect(e.issue, 'Select 15 players (0/15)');
    for (var id = 1; id <= 15; id++) {
      expect(e.toggle(id), isTrue);
    }
    expect(e.toggle(16), isFalse);
    expect(e.issue, 'Choose captain and vice-captain');
    e.lead(1, true);
    e.lead(3, false);
    expect(e.issue, isNull);
    expect(e.remaining, 20);
    expect(e.selection().starterIds.length, 11);
    final restored = SquadEditor(SquadWorkspace(f.season, round,
        SavedSquad.fromJson(f.snapshot(f.selection())), roster));
    expect(restored.starters, f.starters);
    expect(restored.bench, [2, ...f.bench]);
    restored.lead(3, true);
    expect(restored.captainOnly, isTrue);
    expect(restored.vice, 1);
    restored.reorder(12, -1);
    expect(restored.bench, [2, 6, 12, 7]);
    expect(restored.captainOnly, isFalse);
    restored.promote(2, 1);
    expect(restored.starters, contains(2));
    expect(restored.vice, isNull);
  });

  testWidgets('server squad restores, captain confirmation saves and reloads', (tester) async {
    var saved = f.snapshot(f.selection());
    var writes = 0;
    final api = f.apiFor((r) async {
      if (r.url.path.endsWith('/captain')) {
        writes++;
        expect(jsonDecode(r.body), {'season_id': f.season, 'gameweek_id': f.round,
          'expected_version': 1, 'captain_id': 3, 'vice_captain_id': 1});
        saved = {...f.snapshot(f.selection(version: 1)), 'captain_id': 3, 'vice_captain_id': 1};
        return f.data(saved);
      }
      return f.catalog(r, saved);
    });
    await open(tester, api);
    expect(find.text('15/15 players'), findsOneWidget);
    expect(find.text('10.0 credits left'), findsOneWidget);
    expect(find.text('Server gameweek 20 · v1'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('slot-3')));
    await tap(tester, find.text('Make captain'));
    await tap(tester, find.text('Review changes'));
    expect(writes, 0);
    await tap(tester, find.text('Save captain choices'));
    expect(writes, 1);
    expect(find.text('Server confirmed the save.'), findsOneWidget);
    expect(find.text('Server gameweek 20 · v2'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('visible leaders offer only starters, block duplicate roles and save through review', (tester) async {
    var saved = f.snapshot(f.selection());
    var writes = 0;
    final api = f.apiFor((r) async {
      if (r.url.path.endsWith('/captain')) {
        writes++;
        expect(jsonDecode(r.body), {'season_id': f.season, 'gameweek_id': f.round,
          'expected_version': 1, 'captain_id': 4, 'vice_captain_id': 5});
        saved = {...f.snapshot(f.selection(version: 1)), 'captain_id': 4, 'vice_captain_id': 5};
        return f.data(saved);
      }
      return f.catalog(r, saved);
    });
    await open(tester, api);
    final captain = find.byKey(const ValueKey('choose-captain'));
    final vice = find.byKey(const ValueKey('choose-vice-captain'));
    await tap(tester, captain);
    expect(find.byKey(const ValueKey('leader-2')), findsNothing);
    expect(tester.widget<ListTile>(find.byKey(const ValueKey('leader-3'))).enabled, isFalse);
    await tap(tester, find.byKey(const ValueKey('leader-4')));
    expect(find.descendant(of: captain, matching: find.text('Synthetic 4')), findsOneWidget);
    await tap(tester, vice);
    expect(tester.widget<ListTile>(find.byKey(const ValueKey('leader-4'))).enabled, isFalse);
    await tap(tester, find.byKey(const ValueKey('leader-5')));
    expect(find.descendant(of: vice, matching: find.text('Synthetic 5')), findsOneWidget);
    expect(writes, 0);
    await tap(tester, find.text('Review changes'));
    await tap(tester, find.text('Save captain choices'));
    expect(writes, 1);
    expect(find.descendant(of: captain, matching: find.text('Synthetic 4')), findsOneWidget);
    expect(find.descendant(of: vice, matching: find.text('Synthetic 5')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('server quote requires confirmation and uncertain transfer retries identical body', (tester) async {
    var saved = f.snapshot(f.selection());
    final commits = <String>[];
    var previews = 0;
    final api = f.apiFor((r) async {
      if (r.url.path.endsWith('/preview')) {
        previews++;
        final payload = jsonDecode(r.body) as Map<String, dynamic>;
        expect(payload['replacements'], [{'outgoing_player_id': 8, 'incoming_player_id': 16}]);
        return f.quote(fromBody(payload));
      }
      if (r.url.path.endsWith('/transfers')) {
        commits.add(r.body);
        if (commits.length == 1) throw TimeoutException('synthetic failure');
        saved = f.snapshot(fromBody(jsonDecode(r.body) as Map<String, dynamic>), free: 0);
        return f.data(saved);
      }
      return f.catalog(r, saved);
    });
    await open(tester, api);
    await tap(tester, find.text('Players'));
    await tap(tester, find.widgetWithText(ChoiceChip, 'MID'));
    await tap(tester, find.byKey(const ValueKey('select-8')));
    await tap(tester, find.byKey(const ValueKey('select-16')));
    await tap(tester, find.text('Review changes'));
    expect(find.text('Points deduction: 4'), findsOneWidget);
    await tap(tester, find.text('Cancel'));
    expect(commits, isEmpty);
    await tap(tester, find.text('Review changes'));
    await tap(tester, find.text('Confirm transfers'));
    expect(find.text('Retry same transfer'), findsOneWidget);
    expect(commits, hasLength(1));
    await tap(tester, find.text('Retry same transfer'));
    expect(previews, 2);
    expect(commits, hasLength(2));
    expect(commits.first, commits.last);
    expect(find.text('Server confirmed the transfer.'), findsOneWidget);
    expect(find.text('Server gameweek 20 · v2'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('empty, disabled, locked and expired states do not write', (tester) async {
    final empty = f.apiFor((r) async {
      expect(r.method, 'GET');
      return f.catalog(r, null);
    });
    await open(tester, empty);
    expect(find.text('No saved squad yet'), findsOneWidget);
    expect(find.text('Select 15 players (0/15)'), findsOneWidget);
    expect(tester.widget<OutlinedButton>(find.byKey(const ValueKey('choose-captain'))).onPressed, isNull);
    expect(tester.widget<OutlinedButton>(find.byKey(const ValueKey('choose-vice-captain'))).onPressed, isNull);
    await tester.pumpWidget(const SizedBox());
    final disabled = f.apiFor((r) async {
      expect(r.method, 'GET');
      return r.url.path.endsWith('/squad') ? http.Response('disabled', 503) : f.catalog(r, null);
    });
    await open(tester, disabled);
    expect(find.textContaining('not available'), findsOneWidget);
    expect(find.text('Refresh from server'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    final locked = f.apiFor((r) async {
      expect(r.method, 'GET');
      return f.catalog(r, f.snapshot(f.selection(), locked: true));
    });
    await open(tester, locked);
    expect(find.text('Historical selection is read-only.'), findsOneWidget);
    expect(tester.widget<OutlinedButton>(find.byKey(const ValueKey('choose-captain'))).onPressed, isNull);
    expect(tester.widget<OutlinedButton>(find.byKey(const ValueKey('choose-vice-captain'))).onPressed, isNull);
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Deadline passed · Locked')).onPressed, isNull);
    await tester.pumpWidget(const SizedBox());
    var expired = false;
    final unauthorized = f.apiFor((_) async => http.Response('expired', 401));
    await open(tester, unauthorized, onExpired: () => expired = true);
    expect(expired, isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}
