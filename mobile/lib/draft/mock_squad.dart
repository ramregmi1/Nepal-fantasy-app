import 'dart:math' as math;

const quota = {'GK': 2, 'DEF': 5, 'MID': 5, 'FWD': 3};
const formations = ['343', '352', '433', '442', '451', '523', '532', '541'];
const teams = ['Koshi Kites', 'Lali Stars', 'Seti Foxes', 'Rapti Owls'];
const competitions = ['Himal League', 'Valley Cup', 'Monsoon Shield'];

enum Scenario { ready, loading, empty, offline, error, expired }

class Player {
  const Player(this.name, this.role, this.club, this.units, this.injured);
  final String name, role;
  final int club, units;
  final bool injured;
}

// Each mock competition has an independent registration list.
List<Player> mockPlayers(int league) {
  const labels = [
    'Kiran',
    'Avi',
    'Nima',
    'Dawa',
    'Ravi',
    'Milan',
    'Aash',
    'Suman',
    'Luka',
    'Rohan',
    'Tenzin',
    'Pran',
    'Bibek',
    'Yuri',
    'Kesh',
    'Nabin',
    'Ari',
    'Sagar',
    'Rin',
    'Prem',
    'Sujal',
    'Hari',
    'Om',
    'Niko',
    'Niraj',
    'Gaurav',
    'Suraj',
    'Nalin',
    'Pemba',
    'Bimal',
    'Amar',
    'Kavi',
    'Jivan',
    'Nuru',
    'Pawan',
    'Arjun'
  ];
  final roles = [
    for (final role in ['GK', 'DEF', 'MID', 'FWD'])
      ...List.filled({'GK': 4, 'DEF': 12, 'MID': 12, 'FWD': 8}[role]!, role)
  ];
  return List.generate(
      36,
      (i) => Player(
          labels[(i + league * 7) % 36],
          roles[i],
          (i + league) % 4,
          {'GK': 8, 'DEF': 9, 'MID': 12, 'FWD': 14}[roles[i]]! + (i % 5),
          [3, 7, 26, 35].contains(i)));
}

String credits(int units) => (units / 2).toStringAsFixed(1);
String two(int n) => n.toString().padLeft(2, '0');
String npt(DateTime utc) {
  final d = utc.toUtc().add(const Duration(hours: 5, minutes: 45));
  return '${two(d.day)}/${two(d.month)} · ${two(d.hour)}:${two(d.minute)} NPT';
}

class MockSquad {
  MockSquad(this.league, DateTime clock, {this.carry = 0})
      : roster = mockPlayers(league),
        deadline = clock.toUtc().add(league == 2
            ? const Duration(minutes: -1)
            : const Duration(hours: 5, minutes: 30)) {
    if (!initial) {
      for (final e in quota.entries) {
        selected.addAll(roster.where((p) => p.role == e.key).take(e.value));
      }
      captain = selected[12];
      vice = selected[8];
      baseline = List.of(selected);
    }
    free = initial ? 0 : 2 + carry;
  }
  final int league, carry;
  final List<Player> roster;
  final DateTime deadline;
  final selected = <Player>[];
  List<Player> baseline = [];
  Player? captain, vice;
  String formation = '442';
  late int free;
  int deductions = 0;
  bool closed = false;
  bool get initial => league == 1;
  bool locked(DateTime now) => closed = closed || !now.isBefore(deadline);
  int get balance => 200 - selected.fold<int>(0, (n, p) => n + p.units);
  List<Player> group(String role) =>
      selected.where((p) => p.role == role).toList();
  int requiredFor(String role) => role == 'GK'
      ? 1
      : int.parse(formation[quota.keys.toList().indexOf(role) - 1]);
  List<Player> line(String role) =>
      group(role).take(requiredFor(role)).toList();
  List<Player> get starters => [for (final r in quota.keys) ...line(r)];
  final _priority = <Player>[];
  List<Player> get bench {
    final out = selected.where((p) => !starters.contains(p)).toList();
    return [
      ...out.where((p) => p.role == 'GK'),
      ..._priority.where(out.contains),
      ...out.where((p) => p.role != 'GK' && !_priority.contains(p))
    ];
  }

  void clean() {
    if (!starters.contains(captain)) captain = null;
    if (!starters.contains(vice)) vice = null;
    _priority.removeWhere((p) => !selected.contains(p));
  }

  void shape(String value) {
    if (!formations.contains(value) || closed) return;
    formation = value;
    clean();
  }

  void toggle(Player p) {
    if (closed || !roster.contains(p)) return;
    if (!selected.remove(p) && group(p.role).length < quota[p.role]!) {
      selected.add(p);
    }
    clean();
  }

  void reorder(Player p, int step) {
    if (closed || p.role == 'GK') return;
    final order = bench.where((x) => x.role != 'GK').toList();
    final i = order.indexOf(p);
    if (i < 0 || i + step < 0 || i + step >= order.length) return;
    order.removeAt(i);
    order.insert(i + step, p);
    _priority
      ..clear()
      ..addAll(order);
  }

  void promote(Player sub, Player starter) {
    if (closed ||
        starter.role != sub.role ||
        !bench.contains(sub) ||
        !starters.contains(starter)) {
      return;
    }
    final i = selected.indexOf(starter), j = selected.indexOf(sub);
    final order = bench
        .where((p) => p.role != 'GK')
        .map((p) => p == sub ? starter : p)
        .toList();
    selected[i] = sub;
    selected[j] = starter;
    _priority
      ..clear()
      ..addAll(order);
    clean();
  }

  void lead(Player p, bool primary) {
    if (closed || !starters.contains(p)) return;
    if (primary) {
      if (p == vice) vice = captain;
      captain = p;
    } else {
      if (p == captain) captain = vice;
      vice = p;
    }
  }

  String? get issue {
    if (selected.length != 15) {
      return selected.length == 14
          ? 'Choose 1 more player'
          : 'Choose ${15 - selected.length} more players';
    }
    if (balance < 0) return 'Over budget by ${credits(-balance)} credits';
    if (captain == null || vice == null) {
      return 'Choose a captain and vice-captain';
    }
    return null;
  }

  List<Player> get outgoing =>
      baseline.where((p) => !selected.contains(p)).toList();
  List<Player> get incoming =>
      selected.where((p) => !baseline.contains(p)).toList();
  int get cost => initial ? 0 : math.max(0, outgoing.length - free) * 4;
  bool confirmMock(DateTime now) {
    if (locked(now) || issue != null) return false;
    deductions += cost;
    free = math.max(0, free - outgoing.length);
    baseline = List.of(selected);
    return true;
  }
}
