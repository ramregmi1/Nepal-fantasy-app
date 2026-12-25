import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nepal_fantasy/api.dart';
import 'package:nepal_fantasy/squad_contract.dart';
import 'package:nepal_fantasy/squad_session.dart';

const season = 7, round = 20;
final clock = DateTime.utc(2027, 1, 2, 11);
const cutoff = '2027-01-02T12:15:00Z';
const npt = '2027-01-02T18:00:00+05:45';
const starters = [1,3,4,5,8,9,10,11,13,14,15];
const bench = [6,7,12];
String position(int id) => id <= 2 ? 'GK' : id <= 7 ? 'DEF' : id <= 12 || id == 16 ? 'MID' : 'FWD';

SquadSelection selection({int version = 0, bool replacement = false}) => SquadSelection(
  seasonId: season, gameweekId: round, expectedVersion: version,
  playerIds: List.generate(15, (i) => replacement && i == 7 ? 16 : i + 1),
  starterIds: starters.map((id) => replacement && id == 8 ? 16 : id),
  reserveKeeperId: 2, outfieldBenchIds: bench, captainId: 1, viceCaptainId: 3,
);

Map<String, dynamic> snapshot(SquadSelection s, {int start = 2, int free = 1, bool locked = false}) => {
  ...s.toJson(), 'id': 1, 'version': s.expectedVersion + 1, 'rules_version': '1.0',
  'deadline': cutoff, 'deadline_nepal': npt, 'locked': locked,
  'cost_half_credits': 180, 'remaining_half_credits': 20,
  'free_transfers_start': start, 'free_transfers_remaining': free,
  'transfer_count': start - free, 'transfer_deduction': 0,
  'players': [
    for (var i = 0; i < s.starterIds.length; i++)
      {'player_id': s.starterIds[i], 'position': position(s.starterIds[i]), 'status': 'active',
        'price_half_credits': 12, 'role': 'starter', 'selection_order': i},
    {'player_id': s.reserveKeeperId, 'position': 'GK', 'status': 'active',
      'price_half_credits': 12, 'role': 'reserve_keeper', 'selection_order': 0},
    for (var i = 0; i < s.outfieldBenchIds.length; i++)
      {'player_id': s.outfieldBenchIds[i], 'position': position(s.outfieldBenchIds[i]), 'status': 'injured',
        'price_half_credits': 12, 'role': 'outfield_bench', 'selection_order': i},
  ],
};
http.Response data(Object? value) => http.Response(jsonEncode({'data': value}), 200);
http.Response quote(SquadSelection s) => data({
  'preview_hash': List.filled(64, 'a').join(), 'gameweek_id': round,
  'expected_version': s.expectedVersion, 'batch_count': 1, 'batch_deduction': 4,
  'free_transfers_start': 2, 'free_transfers_remaining': 0, 'transfer_count': 3,
  'transfer_deduction': 4, 'cost_half_credits': 180,
});

http.Response catalog(http.Request request, Map<String, dynamic>? saved) {
  if (request.url.path.endsWith('/current')) {
    return data({'id': round, 'season_id': season, 'name': 'Synthetic round',
      'deadline': cutoff, 'deadline_nepal': npt, 'fixtures': []});
  }
  if (request.url.path.endsWith('/players')) {
    final page = int.parse(request.url.queryParameters['page']!);
    return http.Response(jsonEncode({'data': [
      for (var id = page == 1 ? 1 : 9; id <= (page == 1 ? 8 : 16); id++)
        {'id': id, 'name': 'Synthetic $id', 'position': position(id), 'price': '6.00',
          'status': 'active', 'club': {'id': 1, 'name': 'Synthetic club'}},
    ], 'meta': {'current_page': page, 'last_page': 2}}), 200);
  }
  if (request.url.path.endsWith('/squad') && request.method == 'GET') return data(saved);
  throw StateError('Unexpected catalog request');
}

FantasyApi apiFor(MockClientHandler handler) {
  final api = FantasyApi(baseUrl: 'https://example.invalid/api/v1', client: MockClient(handler));
  api.token = 'synthetic-session';
  addTearDown(api.close);
  return api;
}

void main() {
  test('loads selected season roster pages, initial save and historical restore with exact payloads', () async {
    final requests = <http.Request>[];
    Map<String, dynamic>? saved;
    final api = apiFor((r) async {
      requests.add(r);
      expect(r.headers['Authorization'], 'Bearer synthetic-session');
      if (r.method == 'PUT') {
        expect(jsonDecode(r.body), selection().toJson());
        saved = snapshot(selection(), start: 0, free: 0);
        return data(saved);
      }
      return catalog(r, saved);
    });
    final session = SquadSession(api, season, now: () => clock);
    final workspace = await session.load();
    expect(workspace.roster.length, 16);
    expect(workspace.roster[1]!.halfCredits, 12);
    expect(workspace.modeAt(clock), SquadEditMode.initial);
    expect(workspace.expectedVersion, 0);
    expect(requests.where((r) => r.url.path.endsWith('/players')).map((r) => r.url.queryParameters['page']), ['1','2']);
    expect((await session.saveInitial(selection())).selection.expectedVersion, 1);
    expect(session.requiresRefresh, isTrue);
    await expectLater(session.saveInitial(selection()), throwsA(isA<ApiFailure>().having((e) => e.status, 'status', 409)));
    final restored = await session.load();
    expect(restored.modeAt(clock), SquadEditMode.initial);
    expect(restored.expectedVersion, 1);
    final history = await session.history(round);
    expect(history!.selection.outfieldBenchIds, bench);
    expect(requests.last.url.queryParameters, {'season_id': '$season', 'gameweek_id': '$round'});
    expect(restored.modeAt(DateTime.parse(cutoff)), SquadEditMode.locked);
  });

  test('transfer review uses server quote and identical retry after uncertain timeout', () async {
    final commits = <String>[];
    final next = selection(version: 1, replacement: true);
    var now = clock;
    final api = apiFor((r) async {
      if (r.url.path.endsWith('/preview')) {
        expect(jsonDecode(r.body), {...next.toJson(), 'replacements': [{'outgoing_player_id': 8, 'incoming_player_id': 16}]});
        return quote(next);
      }
      if (r.url.path.endsWith('/transfers')) {
        commits.add(r.body);
        if (commits.length == 1) throw TimeoutException('private details');
        return data(snapshot(next));
      }
      return catalog(r, snapshot(selection()));
    });
    final session = SquadSession(api, season, now: () => now,
        newKey: () => '00000000-0000-4000-8000-000000000001');
    expect((await session.load()).modeAt(clock), SquadEditMode.transfer);
    final pairs = [const SquadReplacement(8, 16)];
    final review = await session.reviewTransfer(next, pairs);
    pairs.clear();
    expect(review.quote.batchDeduction, 4);
    expect(commits, isEmpty);
    await expectLater(session.confirmTransfer(review), throwsA(isA<ApiFailure>().having((e) => e.status, 'status', 0)));
    expect(session.uncertainTransfer, isTrue);
    await expectLater(session.load(), throwsA(isA<ApiFailure>()));
    expect(session.cancelReview, throwsA(isA<ApiFailure>()));
    now = DateTime.parse(cutoff);
    final saved = await session.confirmTransfer(review);
    expect(saved.selection.expectedVersion, 2);
    expect(commits, hasLength(2));
    expect(commits[0], commits[1]);
    expect(jsonDecode(commits[0])['idempotency_key'], review.idempotencyKey);
    expect(session.uncertainTransfer, isFalse);
    expect(session.pending, isNull);
    expect(session.requiresRefresh, isTrue);
  });

  test('stale transfer rejection forces refresh and does not silently retry', () async {
    var commits = 0;
    final next = selection(version: 1, replacement: true);
    final api = apiFor((r) async {
      if (r.url.path.endsWith('/preview')) return quote(next);
      if (r.url.path.endsWith('/transfers')) {
        commits++;
        return http.Response('private diagnostic', 409);
      }
      return catalog(r, snapshot(selection()));
    });
    final session = SquadSession(api, season, now: () => clock);
    await session.load();
    final review = await session.reviewTransfer(next, [const SquadReplacement(8,16)]);
    await expectLater(session.confirmTransfer(review), throwsA(isA<ApiFailure>()
        .having((e) => e.status, 'status', 409)
        .having((e) => e.message, 'refresh', contains('Refresh'))));
    expect(session.pending, isNull);
    expect(session.requiresRefresh, isTrue);
    await expectLater(session.confirmTransfer(review), throwsA(isA<ApiFailure>()));
    expect(commits, 1);
  });

  test('captain update uses the saved version and rejects bench leader', () async {
    final api = apiFor((r) async {
      if (r.url.path.endsWith('/captain')) {
        expect(jsonDecode(r.body), {'season_id': season, 'gameweek_id': round, 'expected_version': 1,
          'captain_id': 3, 'vice_captain_id': 1});
        return data({...snapshot(selection(version: 1)), 'captain_id': 3, 'vice_captain_id': 1});
      }
      return catalog(r, snapshot(selection()));
    });
    final session = SquadSession(api, season, now: () => clock);
    await session.load();
    await expectLater(session.changeCaptain(2,1), throwsA(isA<ApiFailure>().having((e) => e.status, 'status', 422)));
    expect((await session.changeCaptain(3,1)).selection.captainId, 3);
    expect(session.requiresRefresh, isTrue);
  });

  test('disabled persistence, malformed scope and session changes fail closed', () async {
    final disabled = apiFor((_) async => http.Response('private diagnostics', 503));
    await expectLater(disabled.restoreSquad(season), throwsA(isA<ApiFailure>()
        .having((e) => e.status, 'status', 503).having((e) => e.message, 'safe', contains('not available'))));
    final bad = apiFor((_) async => data({...snapshot(selection()), 'season_id': 999}));
    await expectLater(bad.restoreSquad(season), throwsA(isA<ApiFailure>().having((e) => e.status, 'status', 0)));
    final pending = Completer<http.Response>();
    final api = apiFor((_) => pending.future);
    final session = SquadSession(api, season, now: () => clock);
    final loading = session.load();
    api.token = 'different-synthetic-session';
    pending.complete(data(null));
    await expectLater(loading, throwsA(isA<ApiFailure>().having((e) => e.status, 'status', 401)));
    expect(session.workspace, isNull);
    expect(session.pending, isNull);
  });

  test('model mapping uses exact half credits and rejects missing partition or invalid price', () {
    final valid = SavedSquad.fromJson(snapshot(selection()));
    expect(valid.players.length, 15);
    expect(valid.remainingHalfCredits, 20);
    expect(() => SavedSquad.fromJson({...snapshot(selection()), 'outfield_bench_ids': [6,7,7]}), throwsFormatException);
    expect(() => SquadRosterPlayer.fromJson({'id': 1, 'name': 'Synthetic', 'position': 'GK',
      'status': 'active', 'price': '5.25', 'club': {'name': 'Synthetic club'}}), throwsFormatException);
  });
}
