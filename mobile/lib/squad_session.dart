import 'package:uuid/uuid.dart';
import 'api.dart';
import 'squad_contract.dart';

enum SquadEditMode { initial, transfer, locked }

class SquadWorkspace {
  SquadWorkspace(this.seasonId, this.currentRound, this.saved, Iterable<SquadRosterPlayer> roster)
      : roster = Map.unmodifiable({for (final p in roster) p.id: p});
  final int seasonId;
  final SquadRound? currentRound;
  final SavedSquad? saved;
  final Map<int, SquadRosterPlayer> roster;

  SquadEditMode modeAt(DateTime now) {
    final round = currentRound;
    final previous = saved;
    if (round == null || !now.isBefore(round.deadline)) return SquadEditMode.locked;
    if (previous == null) return SquadEditMode.initial;
    if (previous.selection.gameweekId == round.id) {
      if (previous.locked || previous.deadline != round.deadline) return SquadEditMode.locked;
      // The contract records zero free allowance for unlimited initial changes;
      // each later round starts with two or three.
      return previous.freeTransfersStart == 0 ? SquadEditMode.initial : SquadEditMode.transfer;
    }
    if (!previous.locked || !previous.deadline.isBefore(round.deadline)) return SquadEditMode.locked;
    return SquadEditMode.transfer;
  }

  int get expectedVersion =>
      saved?.selection.gameweekId == currentRound?.id ? saved?.selection.expectedVersion ?? 0 : 0;
}

class PendingTransfer {
  PendingTransfer._(this.selection, Iterable<SquadReplacement> replacements, this.quote, this.idempotencyKey)
      : replacements = List.unmodifiable(replacements);
  final SquadSelection selection;
  final List<SquadReplacement> replacements;
  final TransferQuote quote;
  final String idempotencyKey;
}

/// Draft integration controller. Instantiate only for one authenticated
/// session and one season. Never auto-confirm or silently re-preview.
class SquadSession {
  SquadSession(this.api, this.seasonId, {DateTime Function()? now, String Function()? newKey})
      : _revision = api.sessionRevision, _now = now ?? DateTime.now,
        _newKey = newKey ?? (() => const Uuid().v4());
  final FantasyApi api;
  final int seasonId, _revision;
  final DateTime Function() _now;
  final String Function() _newKey;
  SquadWorkspace? _workspace;
  PendingTransfer? _pending;
  bool _busy = false, _requiresRefresh = true, _uncertain = false;
  bool get _validSession => api.token != null && api.sessionRevision == _revision;
  SquadWorkspace? get workspace => _validSession ? _workspace : null;
  PendingTransfer? get pending => _validSession ? _pending : null;
  bool get busy => _busy;
  bool get requiresRefresh => _requiresRefresh;
  bool get uncertainTransfer => _uncertain;

  void _guard() {
    if (api.token == null || api.sessionRevision != _revision) {
      _workspace = null;
      _pending = null;
      _uncertain = false;
      _requiresRefresh = true;
      throw const ApiFailure(401, 'Your session has expired. Sign in again.');
    }
  }

  Future<T> _exclusive<T>(Future<T> Function() work) async {
    _guard();
    if (_busy) throw const ApiFailure(409, 'A squad request is already in progress.');
    _busy = true;
    try {
      final value = await work();
      _guard();
      return value;
    } on FormatException {
      throw const ApiFailure(0, 'Unexpected squad response. Refresh before continuing.');
    } on TypeError {
      throw const ApiFailure(0, 'Unexpected squad response. Refresh before continuing.');
    } finally {
      _busy = false;
    }
  }

  Future<SquadWorkspace> load() => _exclusive(() async {
    if (_uncertain) {
      throw const ApiFailure(409, 'Resolve the pending transfer with the same retry before refreshing.');
    }
    _requiresRefresh = true;
    _pending = null;
    _workspace = null;
    final raw = await api.currentGameweek(seasonId);
    _guard();
    final round = raw == null ? null : SquadRound.fromJson(raw);
    if (round != null && round.seasonId != seasonId) invalidSquadResponse();
    final saved = await api.restoreSquad(seasonId);
    _guard();
    final roster = <SquadRosterPlayer>[];
    var page = 1;
    while (true) {
      final result = await api.players(seasonId, '', null, page);
      _guard();
      if (result.page != page || result.lastPage < page || result.lastPage > 500) invalidSquadResponse();
      roster.addAll(result.players.map(SquadRosterPlayer.fromJson));
      if (page == result.lastPage) break;
      page++;
    }
    if (roster.map((p) => p.id).toSet().length != roster.length) invalidSquadResponse();
    final data = SquadWorkspace(seasonId, round, saved, roster);
    _workspace = data;
    _requiresRefresh = false;
    return data;
  });

  Future<SavedSquad?> history(int gameweekId) => _exclusive(() =>
      api.restoreSquad(seasonId, gameweekId: gameweekId));

  void _ready(SquadSelection selection, SquadEditMode mode) {
    final data = _workspace;
    if (_requiresRefresh || data == null || data.modeAt(_now()) != mode ||
        data.currentRound?.id != selection.gameweekId || selection.seasonId != seasonId ||
        selection.expectedVersion != data.expectedVersion) {
      throw const ApiFailure(409, 'Refresh the squad and deadline before making changes.');
    }
    if (!data.roster.keys.toSet().containsAll(selection.playerIds)) {
      throw const ApiFailure(422, 'Every selected player must be registered in this season.');
    }
  }

  Future<SavedSquad> saveInitial(SquadSelection selection) => _exclusive(() async {
    _ready(selection, SquadEditMode.initial);
    if (_pending != null) throw const ApiFailure(409, 'Cancel the transfer review first.');
    // Even a timeout may have saved the selection. Require restore before retry.
    _requiresRefresh = true;
    return api.saveInitialSquad(selection);
  });

  Future<PendingTransfer> reviewTransfer(SquadSelection selection, List<SquadReplacement> replacements) =>
      _exclusive(() async {
        if (_uncertain) throw const ApiFailure(409, 'Retry the pending transfer first.');
        _ready(selection, SquadEditMode.transfer);
        _pending = null;
        final immutablePairs = List<SquadReplacement>.unmodifiable(replacements);
        try {
          final quote = await api.previewTransfer(selection, immutablePairs);
          _guard();
          final pending = PendingTransfer._(selection, immutablePairs, quote, _newKey());
          _pending = pending;
          return pending;
        } on ApiFailure catch (e) {
          if (e.status == 409 || e.status == 401 || e.status == 503) _requiresRefresh = true;
          rethrow;
        }
      });

  void cancelReview() {
    _guard();
    if (_busy || _uncertain) {
      throw const ApiFailure(409, 'Resolve the pending transfer before cancelling.');
    }
    _pending = null;
  }

  Future<SavedSquad> confirmTransfer(PendingTransfer review) => _exclusive(() async {
    if (!identical(review, _pending)) throw const ApiFailure(409, 'Review the current transfer first.');
    // An uncertain earlier request can be replayed even after cutoff; it must
    // retain the original key/body. A new confirmation requires a current round.
    final wasUncertain = _uncertain;
    if (!wasUncertain) _ready(review.selection, SquadEditMode.transfer);
    _uncertain = true;
    _requiresRefresh = true;
    try {
      final result = await api.commitTransfer(review.selection, review.replacements,
          previewHash: review.quote.previewHash, idempotencyKey: review.idempotencyKey);
      _guard();
      _pending = null;
      _uncertain = false;
      return result;
    } on ApiFailure catch (e) {
      // Definitive rejection: discard the quote. Timeouts, malformed successes
      // and server errors might have committed; permit only the identical retry.
      if (e.unauthorized || {409, 422}.contains(e.status) ||
          (!wasUncertain && {400, 403, 404, 429}.contains(e.status))) {
        _pending = null;
        _uncertain = false;
      }
      rethrow;
    }
  });

  Future<SavedSquad> changeCaptain(int captainId, int viceCaptainId) => _exclusive(() async {
    if (_pending != null) throw const ApiFailure(409, 'Resolve the transfer review first.');
    final data = _workspace;
    final saved = data?.saved;
    if (_requiresRefresh || data == null || saved == null ||
        data.modeAt(_now()) == SquadEditMode.locked || data.currentRound?.id != saved.selection.gameweekId) {
      throw const ApiFailure(409, 'Restore an open saved squad first.');
    }
    if (captainId == viceCaptainId || !saved.selection.starterIds.contains(captainId) ||
        !saved.selection.starterIds.contains(viceCaptainId)) {
      throw const ApiFailure(422, 'Choose two different starters.');
    }
    _requiresRefresh = true;
    return api.updateCaptain(seasonId: seasonId, gameweekId: saved.selection.gameweekId,
        expectedVersion: saved.selection.expectedVersion, captainId: captainId, viceCaptainId: viceCaptainId);
  });
}
