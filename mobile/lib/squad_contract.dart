// Phase 4 draft API models. No mock success or floating-point budget arithmetic.
const squadPositions = {'GK', 'DEF', 'MID', 'FWD'};

Never invalidSquadResponse() => throw const FormatException('Invalid squad response.');

Map<String, dynamic> squadObject(Object? value) =>
    value is Map<String, dynamic> ? value : invalidSquadResponse();

int squadInt(Object? value, {int min = 0}) =>
    value is int && value >= min ? value : invalidSquadResponse();

String squadString(Object? value) =>
    value is String && value.isNotEmpty ? value : invalidSquadResponse();

DateTime squadDate(Object? value) {
  final raw = squadString(value);
  if (!RegExp(r'(Z|[+-]\d{2}:\d{2})$').hasMatch(raw)) {
    invalidSquadResponse();
  }
  return DateTime.tryParse(raw)?.toUtc() ?? invalidSquadResponse();
}

List<int> squadIds(Object? value) {
  if (value is! List) invalidSquadResponse();
  final ids = value.map((item) => squadInt(item, min: 1)).toList();
  if (ids.toSet().length != ids.length) invalidSquadResponse();
  return List.unmodifiable(ids);
}

class SquadSelection {
  SquadSelection({
    required this.seasonId,
    required this.gameweekId,
    required this.expectedVersion,
    required Iterable<int> playerIds,
    required Iterable<int> starterIds,
    required this.reserveKeeperId,
    required Iterable<int> outfieldBenchIds,
    required this.captainId,
    required this.viceCaptainId,
  }) : playerIds = List.unmodifiable(playerIds),
       starterIds = List.unmodifiable(starterIds),
       outfieldBenchIds = List.unmodifiable(outfieldBenchIds);

  final int seasonId, gameweekId, expectedVersion, reserveKeeperId, captainId, viceCaptainId;
  final List<int> playerIds, starterIds, outfieldBenchIds;

  Map<String, dynamic> toJson() => {
    'season_id': seasonId, 'gameweek_id': gameweekId,
    'expected_version': expectedVersion, 'player_ids': playerIds,
    'starter_ids': starterIds, 'reserve_keeper_id': reserveKeeperId,
    'outfield_bench_ids': outfieldBenchIds, 'captain_id': captainId,
    'vice_captain_id': viceCaptainId,
  };
}

class SquadRosterPlayer {
  const SquadRosterPlayer(this.id, this.name, this.position, this.club, this.halfCredits, this.injured);
  final int id, halfCredits;
  final String name, position, club;
  final bool injured;
  factory SquadRosterPlayer.fromJson(Map<String, dynamic> json) {
    final position = squadString(json['position']);
    final status = squadString(json['status']);
    final match = RegExp(r'^([0-9]{1,8})(?:\.(0|00|5|50))?$')
        .firstMatch(squadString(json['price']));
    if (!squadPositions.contains(position) || !{'active', 'injured'}.contains(status) || match == null) {
      invalidSquadResponse();
    }
    final units = int.parse(match.group(1)!) * 2 +
        ({'5', '50'}.contains(match.group(2)) ? 1 : 0);
    return SquadRosterPlayer(squadInt(json['id'], min: 1), squadString(json['name']),
        position, squadString(squadObject(json['club'])['name']), units, status == 'injured');
  }
}

class SquadSnapshotPlayer {
  const SquadSnapshotPlayer(this.id, this.position, this.status, this.halfCredits, this.role, this.order);
  final int id, halfCredits, order;
  final String position, status, role;
  factory SquadSnapshotPlayer.fromJson(Map<String, dynamic> json) {
    final position = squadString(json['position']);
    final status = squadString(json['status']);
    final role = squadString(json['role']);
    if (!squadPositions.contains(position) || !{'active', 'injured'}.contains(status) ||
        !{'starter', 'reserve_keeper', 'outfield_bench'}.contains(role)) {
      invalidSquadResponse();
    }
    return SquadSnapshotPlayer(squadInt(json['player_id'], min: 1), position, status,
        squadInt(json['price_half_credits']), role, squadInt(json['selection_order']));
  }
}

class SavedSquad {
  const SavedSquad._(this.id, this.selection, this.rulesVersion, this.deadline, this.deadlineNepal,
      this.locked, this.costHalfCredits, this.remainingHalfCredits, this.freeTransfersStart,
      this.freeTransfersRemaining, this.transferCount, this.transferDeduction, this.players);
  final int id, costHalfCredits, remainingHalfCredits, freeTransfersStart,
      freeTransfersRemaining, transferCount, transferDeduction;
  final SquadSelection selection;
  final String rulesVersion, deadlineNepal;
  final DateTime deadline;
  final bool locked;
  final List<SquadSnapshotPlayer> players;

  factory SavedSquad.fromJson(Map<String, dynamic> json) {
    final selection = SquadSelection(
      seasonId: squadInt(json['season_id'], min: 1),
      gameweekId: squadInt(json['gameweek_id'], min: 1),
      expectedVersion: squadInt(json['version'], min: 1),
      playerIds: squadIds(json['player_ids']), starterIds: squadIds(json['starter_ids']),
      reserveKeeperId: squadInt(json['reserve_keeper_id'], min: 1),
      outfieldBenchIds: squadIds(json['outfield_bench_ids']),
      captainId: squadInt(json['captain_id'], min: 1),
      viceCaptainId: squadInt(json['vice_captain_id'], min: 1),
    );
    final rawPlayers = json['players'];
    if (rawPlayers is! List || json['locked'] is! bool) invalidSquadResponse();
    final players = rawPlayers.map((p) => SquadSnapshotPlayer.fromJson(squadObject(p))).toList();
    final partition = [...selection.starterIds, selection.reserveKeeperId, ...selection.outfieldBenchIds];
    final selected = selection.playerIds.toSet();
    if (selected.length != 15 || selection.starterIds.length != 11 ||
        selection.outfieldBenchIds.length != 3 || partition.toSet().length != 15 ||
        !selected.containsAll(partition) || players.length != 15 ||
        players.map((p) => p.id).toSet().length != 15 ||
        !selected.containsAll(players.map((p) => p.id)) ||
        !selection.starterIds.contains(selection.captainId) ||
        !selection.starterIds.contains(selection.viceCaptainId) ||
        selection.captainId == selection.viceCaptainId) invalidSquadResponse();
    final cost = squadInt(json['cost_half_credits']);
    final remaining = squadInt(json['remaining_half_credits']);
    final start = squadInt(json['free_transfers_start']);
    final free = squadInt(json['free_transfers_remaining']);
    final deadline = squadDate(json['deadline']);
    final nepal = squadString(json['deadline_nepal']);
    if (cost + remaining != 200 || players.fold<int>(0, (sum, p) => sum + p.halfCredits) != cost ||
        start > 3 || free > start || squadDate(nepal) != deadline) invalidSquadResponse();
    for (final p in players) {
      final order = switch (p.role) {
        'starter' => selection.starterIds.indexOf(p.id),
        'reserve_keeper' => selection.reserveKeeperId == p.id ? 0 : -1,
        _ => selection.outfieldBenchIds.indexOf(p.id),
      };
      if (order != p.order) invalidSquadResponse();
    }
    return SavedSquad._(squadInt(json['id'], min: 1), selection, squadString(json['rules_version']),
        deadline, nepal, json['locked'] as bool, cost, remaining, start, free,
        squadInt(json['transfer_count']), squadInt(json['transfer_deduction']), List.unmodifiable(players));
  }
}

class SquadReplacement {
  const SquadReplacement(this.outgoingPlayerId, this.incomingPlayerId);
  final int outgoingPlayerId, incomingPlayerId;
  Map<String, int> toJson() => {
    'outgoing_player_id': outgoingPlayerId, 'incoming_player_id': incomingPlayerId,
  };
}

class TransferQuote {
  const TransferQuote._(this.previewHash, this.gameweekId, this.expectedVersion,
      this.batchCount, this.batchDeduction, this.freeTransfersStart, this.freeTransfersRemaining,
      this.transferCount, this.transferDeduction, this.costHalfCredits);
  final String previewHash;
  final int gameweekId, expectedVersion, batchCount, batchDeduction, freeTransfersStart,
      freeTransfersRemaining, transferCount, transferDeduction, costHalfCredits;

  factory TransferQuote.fromJson(Map<String, dynamic> json) {
    final hash = squadString(json['preview_hash']);
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(hash)) invalidSquadResponse();
    final result = TransferQuote._(hash, squadInt(json['gameweek_id'], min: 1), squadInt(json['expected_version']),
        squadInt(json['batch_count']), squadInt(json['batch_deduction']), squadInt(json['free_transfers_start']),
        squadInt(json['free_transfers_remaining']), squadInt(json['transfer_count']),
        squadInt(json['transfer_deduction']), squadInt(json['cost_half_credits']));
    if (result.freeTransfersStart > 3 || result.freeTransfersRemaining > result.freeTransfersStart ||
        result.costHalfCredits > 200 || result.batchCount > result.transferCount ||
        result.batchDeduction > result.transferDeduction) invalidSquadResponse();
    return result;
  }
}

class SquadRound {
  const SquadRound(this.id, this.seasonId, this.name, this.deadline, this.deadlineNepal);
  final int id, seasonId;
  final String name, deadlineNepal;
  final DateTime deadline;
  factory SquadRound.fromJson(Map<String, dynamic> json) {
    final date = squadDate(json['deadline']);
    final nepal = squadString(json['deadline_nepal']);
    if (squadDate(nepal) != date) invalidSquadResponse();
    return SquadRound(squadInt(json['id'], min: 1), squadInt(json['season_id'], min: 1),
        squadString(json['name']), date, nepal);
  }
}
