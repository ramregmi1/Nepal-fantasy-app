import 'package:flutter/foundation.dart';
import 'squad_contract.dart';
import 'squad_session.dart';

const positionQuotas = {'GK': 2, 'DEF': 5, 'MID': 5, 'FWD': 3};
const squadFormations = ['343', '352', '433', '442', '451', '523', '532', '541'];

/// Editable local projection of the server squad. No network calls or mock data.
class SquadEditor {
  SquadEditor(this.workspace) {
    final saved = workspace.saved;
    if (saved != null) {
      final s = saved.selection;
      _selected.addAll([...s.starterIds, s.reserveKeeperId, ...s.outfieldBenchIds]);
      _priority.addAll(s.outfieldBenchIds);
      _captain = s.captainId;
      _vice = s.viceCaptainId;
      _savedPlayers.addEntries(saved.players.map((p) => MapEntry(p.id, p)));
      final shape = ['DEF', 'MID', 'FWD'].map((role) =>
          s.starterIds.where((id) => _savedPlayers[id]?.position == role).length).join();
      if (squadFormations.contains(shape)) _formation = shape;
    }
  }

  final SquadWorkspace workspace;
  final _selected = <int>[];
  final _priority = <int>[];
  final _savedPlayers = <int, SquadSnapshotPlayer>{};
  String _formation = '442';
  int? _captain, _vice;
  String get formation => _formation;
  int? get captain => _captain;
  int? get vice => _vice;
  List<int> get selected => List.unmodifiable(_selected);

  String name(int id) => workspace.roster[id]?.name ?? 'Player #$id';
  String club(int id) => workspace.roster[id]?.club ?? 'Not in current roster';
  String? position(int id) => _savedPlayers[id]?.position ?? workspace.roster[id]?.position;
  bool injured(int id, {bool recorded = false}) => recorded && _savedPlayers.containsKey(id)
      ? _savedPlayers[id]!.status == 'injured'
      : workspace.roster[id]?.injured ?? (_savedPlayers[id]?.status == 'injured');
  int units(int id, {bool recorded = false}) => recorded && _savedPlayers.containsKey(id)
      ? _savedPlayers[id]!.halfCredits
      : workspace.roster[id]?.halfCredits ?? _savedPlayers[id]?.halfCredits ?? 0;
  int get cost => _selected.fold(0, (sum, id) => sum + units(id));
  int get remaining => 200 - cost;
  List<int> group(String role) => _selected.where((id) => position(id) == role).toList();
  int requiredFor(String role) => role == 'GK' ? 1 :
      int.parse(_formation[positionQuotas.keys.toList().indexOf(role) - 1]);
  List<int> line(String role) => group(role).take(requiredFor(role)).toList();

  List<int> get starters {
    final result = [for (final role in positionQuotas.keys) ...line(role)];
    final original = workspace.saved?.selection.starterIds;
    if (original != null && result.length == original.length && result.toSet().containsAll(original)) {
      return List.of(original);
    }
    return result;
  }

  List<int> get bench {
    final out = _selected.where((id) => !starters.contains(id)).toList();
    return [...out.where((id) => position(id) == 'GK'),
      ..._priority.where(out.contains),
      ...out.where((id) => position(id) != 'GK' && !_priority.contains(id))];
  }

  void _clean() {
    if (!starters.contains(_captain)) _captain = null;
    if (!starters.contains(_vice)) _vice = null;
    _priority.removeWhere((id) => !_selected.contains(id));
  }

  bool toggle(int id) {
    if (_selected.remove(id)) {
      _clean();
      return true;
    }
    final player = workspace.roster[id];
    if (player == null || group(player.position).length >= positionQuotas[player.position]!) return false;
    _selected.add(id);
    _clean();
    return true;
  }

  void shape(String value) {
    if (!squadFormations.contains(value)) return;
    _formation = value;
    _clean();
  }

  void lead(int id, bool primary) {
    if (!starters.contains(id)) return;
    if (primary) {
      if (id == _vice) _vice = _captain;
      _captain = id;
    } else {
      if (id == _captain) _captain = _vice;
      _vice = id;
    }
  }

  void promote(int reserve, int starter) {
    if (!bench.contains(reserve) || !starters.contains(starter) ||
        position(reserve) != position(starter)) return;
    final order = bench.where((id) => position(id) != 'GK')
        .map((id) => id == reserve ? starter : id).toList();
    final i = _selected.indexOf(starter), j = _selected.indexOf(reserve);
    _selected[i] = reserve;
    _selected[j] = starter;
    _priority..clear()..addAll(order);
    _clean();
  }

  void reorder(int id, int step) {
    final out = bench.where((id) => position(id) != 'GK').toList();
    final i = out.indexOf(id);
    if (i < 0 || i + step < 0 || i + step >= out.length) return;
    out.removeAt(i);
    out.insert(i + step, id);
    _priority..clear()..addAll(out);
  }

  String? get issue {
    if (_selected.length != 15) return 'Select 15 players (${_selected.length}/15)';
    if (positionQuotas.entries.any((e) => group(e.key).length != e.value)) return 'Check position quotas';
    if (_selected.any((id) => !workspace.roster.containsKey(id) ||
        workspace.roster[id]!.position != position(id))) return 'Replace players with changed or missing registration';
    if (_selected.any((id) => _savedPlayers.containsKey(id) &&
        _savedPlayers[id]!.halfCredits != units(id))) return 'Registered price changed; refresh or contact staff';
    if (remaining < 0) return 'Squad exceeds 100 credits';
    if (starters.length != 11 || bench.length != 4 || bench.where((id) => position(id) == 'GK').length != 1) {
      return 'Choose a legal starting XI and reserves';
    }
    if (_captain == null || _vice == null || _captain == _vice ||
        !starters.contains(_captain) || !starters.contains(_vice)) return 'Choose captain and vice-captain';
    return null;
  }

  SquadSelection selection() {
    if (issue != null || workspace.currentRound == null) throw StateError('Incomplete squad selection.');
    return SquadSelection(seasonId: workspace.seasonId, gameweekId: workspace.currentRound!.id,
        expectedVersion: workspace.expectedVersion, playerIds: _selected,
        starterIds: starters, reserveKeeperId: bench.first,
        outfieldBenchIds: bench.sublist(1), captainId: _captain!, viceCaptainId: _vice!);
  }

  List<SquadReplacement> replacements() {
    final original = workspace.saved?.selection.playerIds ?? const <int>[];
    final removed = original.where((id) => !_selected.contains(id)).toList();
    final added = _selected.where((id) => !original.contains(id)).toList();
    final result = <SquadReplacement>[];
    for (final role in positionQuotas.keys) {
      final out = removed.where((id) => position(id) == role).toList()..sort();
      final incoming = added.where((id) => position(id) == role).toList()..sort();
      if (out.length != incoming.length) throw StateError('Replacement positions differ.');
      for (var i = 0; i < out.length; i++) {
        result.add(SquadReplacement(out[i], incoming[i]));
      }
    }
    return result;
  }

  bool get captainOnly {
    final original = workspace.saved?.selection;
    if (original == null || issue != null || workspace.currentRound?.id != original.gameweekId) return false;
    final current = selection();
    return setEquals(current.playerIds.toSet(), original.playerIds.toSet()) &&
        listEquals(current.starterIds, original.starterIds) &&
        current.reserveKeeperId == original.reserveKeeperId &&
        listEquals(current.outfieldBenchIds, original.outfieldBenchIds) &&
        (current.captainId != original.captainId || current.viceCaptainId != original.viceCaptainId);
  }
}
