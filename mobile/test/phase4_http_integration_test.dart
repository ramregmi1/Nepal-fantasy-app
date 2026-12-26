import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nepal_fantasy/api.dart';
import 'package:nepal_fantasy/squad_editor.dart';
import 'package:nepal_fantasy/squad_session.dart';

const base = 'http://127.0.0.1:8765/api/v1';

// Real network client: deliver the first commit to Laravel and consume its
// successful response, then emulate transport loss. No fabricated HTTP data.
class LostCommitResponse extends http.BaseClient {
  final _real = http.Client();
  bool lost = false;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _real.send(request);
    if (!lost && request.method == 'POST' && request.url.path.endsWith('/transfers') &&
        response.statusCode == 200) {
      await response.stream.drain<void>();
      lost = true;
      throw TimeoutException('Synthetic lost response after server commit');
    }
    return response;
  }

  @override
  void close() => _real.close();
}

Matcher status(int code) => isA<ApiFailure>().having((e) => e.status, 'HTTP status', code);

void main() {
  final env = Platform.environment;
  final enabled = env['NF_PHASE4_HTTP_INTEGRATION'] == '1';
  test('real Laravel HTTP: roster, persistence, leadership, transfer replay and exact deadline', () async {
    expect(env['CI'], 'true');
    final dir = Directory(env['NF_PHASE4_FIXTURE_DIR']!).resolveSymbolicLinksSync();
    final runnerTemp = Directory(env['RUNNER_TEMP']!).resolveSymbolicLinksSync();
    expect(dir.startsWith('$runnerTemp/'), isTrue);
    final manifest = jsonDecode(File('$dir/fixture.json').readAsStringSync()) as Map<String, dynamic>;
    final season = manifest['season'] as int;
    final weeks = List<int>.from(manifest['weeks'] as List);
    var clock = DateTime.parse('2030-01-01T12:00:00Z');
    void advance(String instant) {
      File('$dir/clock').writeAsStringSync(instant, flush: true);
      clock = DateTime.parse(instant);
    }

    final lost = LostCommitResponse();
    final api = FantasyApi(baseUrl: base, client: lost)..token = manifest['token'] as String;
    final anonymous = FantasyApi(baseUrl: base);
    final other = FantasyApi(baseUrl: base)..token = manifest['other_token'] as String;
    final restoredApi = FantasyApi(baseUrl: base)..token = manifest['token'] as String;
    addTearDown(api.close);
    addTearDown(anonymous.close);
    addTearDown(other.close);
    addTearDown(restoredApi.close);

    await expectLater(anonymous.competitions(), throwsA(status(401)));
    final competitions = await api.competitions();
    expect(competitions.single['name'], 'SYNTHETIC HTTP Fantasy');
    final competitionSeasons = competitions.single['seasons'] as List;
    expect((competitionSeasons.single as Map)['id'], season);
    final session = SquadSession(api, season, now: () => clock);
    var workspace = await session.load();
    expect(workspace.roster.length, 36);
    expect(workspace.roster.values.map((p) => p.club).toSet().length, 4);
    expect(workspace.roster.values.any((p) => p.injured), isTrue);
    expect(workspace.saved, isNull);
    expect(workspace.currentRound!.id, weeks.first);
    expect(workspace.currentRound!.deadlineNepal, endsWith('+05:45'));
    expect(workspace.modeAt(clock), SquadEditMode.initial);
    final firstRound = await api.currentGameweek(season);
    expect((firstRound!['fixtures'] as List).length, 1);
    await expectLater(anonymous.fixtures(season), throwsA(status(401)));
    expect((await api.fixtures(season)).fixtures.length, 2);
    expect((await api.gameweeks(season, deadlineStatus: 'open')).length, 2);

    var editor = SquadEditor(workspace);
    for (final quota in positionQuotas.entries) {
      for (final player in workspace.roster.values.where((p) => p.position == quota.key).take(quota.value)) {
        expect(editor.toggle(player.id), isTrue);
      }
    }
    final keeper = editor.line('GK').first;
    final defender = editor.line('DEF').first;
    editor.lead(keeper, true);
    editor.lead(defender, false);
    expect(editor.issue, isNull);
    expect(editor.cost, 180);
    final initial = editor.selection();
    final saved = await session.saveInitial(initial);
    expect(saved.selection.expectedVersion, 1);
    expect(saved.costHalfCredits, 180);
    expect(saved.remainingHalfCredits, 20);
    expect(saved.selection.starterIds, initial.starterIds);
    expect(saved.selection.outfieldBenchIds, initial.outfieldBenchIds);
    expect(await other.restoreSquad(season), isNull);

    // Independent HTTP client/controller restores the same persisted squad.
    final restoredSession = SquadSession(restoredApi, season, now: () => clock);
    final restored = await restoredSession.load();
    expect(restored.saved!.selection.playerIds.toSet(), initial.playerIds.toSet());
    final leaders = await restoredSession.changeCaptain(defender, keeper);
    expect(leaders.selection.expectedVersion, 2);
    expect(leaders.selection.captainId, defender);
    expect(leaders.selection.viceCaptainId, keeper);
    await expectLater(api.saveInitialSquad(initial), throwsA(status(409)));
    final before = await api.restoreSquad(season);
    expect(before!.selection.expectedVersion, 2);

    // Exactly at first cutoff the next round is open; history is locked.
    advance('2030-01-01T12:15:00Z');
    workspace = await session.load();
    expect(workspace.currentRound!.id, weeks.last);
    expect(workspace.saved!.locked, isTrue);
    expect(workspace.modeAt(clock), SquadEditMode.transfer);
    expect(workspace.expectedVersion, 0);
    final secondRound = await api.currentGameweek(season);
    expect((secondRound!['fixtures'] as List).length, 1);
    editor = SquadEditor(workspace);
    final outgoing = editor.group('MID').take(3).toList();
    final incoming = workspace.roster.values.where((p) =>
        p.position == 'MID' && !editor.selected.contains(p.id)).take(3).toList();
    expect(incoming, hasLength(3));
    for (final id in outgoing) {
      expect(editor.toggle(id), isTrue);
    }
    for (final player in incoming) {
      expect(editor.toggle(player.id), isTrue);
    }
    expect(editor.issue, isNull);
    final selection = editor.selection();
    final pairs = editor.replacements();
    final cancelled = await session.reviewTransfer(selection, pairs);
    expect(cancelled.quote.batchCount, 3);
    expect(cancelled.quote.batchDeduction, 4);
    expect(cancelled.quote.freeTransfersRemaining, 0);
    expect(await api.restoreSquad(season, gameweekId: weeks.last), isNull);
    session.cancelReview();
    final review = await session.reviewTransfer(selection, pairs);
    expect(review.quote.freeTransfersStart, 2);
    await expectLater(session.confirmTransfer(review), throwsA(status(0)));
    expect(lost.lost, isTrue);
    expect(session.uncertainTransfer, isTrue);
    final committed = await restoredApi.restoreSquad(season);
    expect(committed!.selection.expectedVersion, 1);
    expect(committed.transferDeduction, 4);
    final replay = await session.confirmTransfer(review);
    expect(replay.selection.expectedVersion, 1);
    expect(replay.transferCount, 3);
    expect(replay.transferDeduction, 4);
    expect(replay.selection.playerIds.toSet(), selection.playerIds.toSet());
    expect(session.uncertainTransfer, isFalse);

    advance('2030-01-02T12:15:00Z');
    final locked = await session.load();
    expect(locked.modeAt(clock), SquadEditMode.locked);
    expect(locked.currentRound, isNull);
    expect((await api.fixtures(season)).fixtures.length, 2);
    expect((await api.gameweeks(season, deadlineStatus: 'locked')).length, 2);
    expect(locked.saved!.locked, isTrue);
    await expectLater(api.updateCaptain(seasonId: season, gameweekId: weeks.last,
        expectedVersion: 1, captainId: keeper, viceCaptainId: defender), throwsA(status(409)));
    final afterCutoffReplay = await api.commitTransfer(selection, pairs,
        previewHash: review.quote.previewHash, idempotencyKey: review.idempotencyKey);
    expect(afterCutoffReplay.selection.expectedVersion, 1);
    expect(afterCutoffReplay.transferDeduction, 4);
    final history = await session.history(weeks.first);
    expect(history!.locked, isTrue);
    expect(history.selection.expectedVersion, 2);
    expect(history.selection.playerIds.toSet(), initial.playerIds.toSet());
    expect(history.selection.captainId, defender);
    expect(await other.restoreSquad(season), isNull);
  }, skip: !enabled, timeout: const Timeout(Duration(minutes: 3)));
}
