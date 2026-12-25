import 'package:flutter/material.dart';
import 'mock_squad.dart';
import '../design.dart' as ui;

const navy = ui.night;
const mint = ui.mint;
const coral = Color(0xfffbbf24);
const shirts = [
  Color(0xff8edcff),
  Color(0xffffc65c),
  Color(0xffeadcff),
  Color(0xffff987c)
];

class PitchLines extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final brush = Paint()..color = const Color(0x0dffffff);
    for (int i = 0; i < 10; i += 2) {
      canvas.drawRect(Rect.fromLTWH(0, h * i / 10, w, h / 10), brush);
    }
    brush
      ..color = const Color(0x40d6ffe8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;
    canvas.drawRect(Rect.fromLTWH(9, 9, w - 18, h - 18), brush);
    canvas.drawLine(Offset(9, h / 2), Offset(w - 9, h / 2), brush);
    canvas.drawCircle(Offset(w / 2, h / 2), w * .13, brush);
    for (final top in [true, false]) {
      for (final scale in [.46, .23]) {
        final depth = h * scale * .30;
        canvas.drawRect(
            Rect.fromLTWH(
                w * (1 - scale) / 2, top ? 9 : h - depth - 9, w * scale, depth),
            brush);
      }
    }
  }

  @override
  bool shouldRepaint(PitchLines oldDelegate) => false;
}

class _Kit extends CustomPainter {
  const _Kit(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(1, 11)
      ..lineTo(8, 4)
      ..lineTo(15, 2)
      ..quadraticBezierTo(20, 10, 25, 2)
      ..lineTo(32, 4)
      ..lineTo(39, 11)
      ..lineTo(34, 18)
      ..lineTo(31, 16)
      ..lineTo(31, 34)
      ..lineTo(9, 34)
      ..lineTo(9, 16)
      ..lineTo(6, 18)
      ..close();
    canvas.drawShadow(path, Colors.black, 2, false);
    canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(
        Path()
          ..moveTo(10, 7)
          ..lineTo(20, 12)
          ..lineTo(30, 7),
        Paint()
          ..color = const Color(0x55082e49)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(_Kit oldDelegate) => color != oldDelegate.color;
}

class Shirt extends StatelessWidget {
  const Shirt(this.player, {super.key, this.badge});
  final Player player;
  final String? badge;
  @override
  Widget build(BuildContext context) => SizedBox(
      width: 48,
      height: 36,
      child: Stack(alignment: Alignment.center, children: [
        CustomPaint(
            size: const Size(40, 36), painter: _Kit(shirts[player.club])),
        Positioned(
            bottom: 0,
            child: Container(
                width: 24,
                height: 22,
                alignment: Alignment.center,
                child: Text(player.name.substring(0, 2).toUpperCase(),
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: navy)))),
        if (badge != null)
          Positioned(
              right: 0,
              top: 0,
              child: CircleAvatar(
                  radius: 9,
                  backgroundColor: mint,
                  child: Text(badge!,
                      style: const TextStyle(
                          fontSize: 10,
                          color: navy,
                          fontWeight: FontWeight.w900)))),
        if (player.injured)
          const Positioned(
              left: 0,
              top: 0,
              child: Tooltip(
                  message: 'Injured',
                  child: Icon(Icons.add_box_rounded, color: coral, size: 17)))
      ]));
}

class Lineup extends StatelessWidget {
  const Lineup(this.squad, this.edit, this.pick, {super.key});
  final MockSquad squad;
  final ValueChanged<Player> edit;
  final ValueChanged<String> pick;
  Widget slot(Player? p, String role, {bool bench = false}) {
    const color = Colors.white;
    return Expanded(
        child: TextButton(
            key: p == null ? null : ValueKey('edit-${p.name}'),
            style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
                foregroundColor: color,
                minimumSize: const Size(0, 48)),
            onPressed: () => p == null ? pick(role) : edit(p),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (p == null)
                const SizedBox(
                    height: 36, child: Icon(Icons.add_circle_outline))
              else
                Shirt(p,
                    badge: p == squad.captain
                        ? 'C'
                        : p == squad.vice
                            ? 'VC'
                            : null),
              const SizedBox(height: 3),
              FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(p?.name ?? role,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.bold))),
              if (bench)
                Text(p?.role ?? '—', style: const TextStyle(fontSize: 10))
            ])));
  }

  @override
  Widget build(BuildContext context) {
    final subs = squad.bench.where((p) => p.role != 'GK').toList();
    final gk = squad.bench.where((p) => p.role == 'GK').firstOrNull;
    return Column(children: [
      Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xff116c5b), Color(0xff0b3b46)])),
          child: CustomPaint(
              painter: PitchLines(),
              child: Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                  child: Column(children: [
                    for (final role in quota.keys)
                      Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(children: [
                            for (int i = 0; i < squad.requiredFor(role); i++)
                              slot(squad.line(role).elementAtOrNull(i), role)
                          ]))
                  ])))),
      const SizedBox(height: 12),
      Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
              color: ui.surface, border: Border.all(color: ui.line),
              borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            Row(children: [
              for (final s in ['Reserve GK', 'Sub 1', 'Sub 2', 'Sub 3'])
                Expanded(
                    child: Center(
                        child: Text(s,
                            style: const TextStyle(
                                fontSize: 11, color: ui.muted, fontWeight: FontWeight.w600))))
            ]),
            Row(children: [
              slot(gk, 'GK', bench: true),
              for (int i = 0; i < 3; i++)
                slot(subs.elementAtOrNull(i), 'All', bench: true)
            ])
          ]))
    ]);
  }
}


/// Accessible alternative to pitch geometry; uses the same mock state and roles.
class LineupList extends StatelessWidget {
  const LineupList(this.squad, this.edit, {super.key});
  final MockSquad squad;
  final ValueChanged<Player> edit;

  Widget section(String label, List<Player> players, {bool reserve = false}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 6),
            child: Text(label, style: ui.type(16))),
        if (players.isEmpty)
          Padding(
              padding: const EdgeInsets.all(12),
              child: Text('No players selected', style: ui.type(13, ui.muted))),
        for (var i = 0; i < players.length; i++)
          Card(
              color: ui.surface,
              margin: const EdgeInsets.only(bottom: 5),
              shape: RoundedRectangleBorder(
                  side: const BorderSide(color: ui.line),
                  borderRadius: BorderRadius.circular(12)),
              elevation: 0,
              child: ListTile(
                  key: ValueKey('list-${players[i].name}'),
                  leading: Shirt(players[i],
                      badge: players[i] == squad.captain
                          ? 'C'
                          : players[i] == squad.vice ? 'VC' : null),
                  title: Text(players[i].name, style: ui.type(14)),
                  subtitle: Text(
                      '${reserve ? (players[i].role == 'GK' ? 'Reserve GK · ' : 'Sub ${players.take(i + 1).where((p) => p.role != 'GK').length} · ') : ''}${players[i].role} · ${teams[players[i].club]}${players[i].injured ? ' · Injured' : ''}',
                      style: ui.type(12, players[i].injured ? coral : ui.muted)),
                  trailing: Text(credits(players[i].units),
                      style: ui.type(15, mint)),
                  onTap: () => edit(players[i])))
      ]);

  @override
  Widget build(BuildContext context) => Column(children: [
        section('Starters', squad.starters),
        section('Bench priority', squad.bench, reserve: true)
      ]);
}
