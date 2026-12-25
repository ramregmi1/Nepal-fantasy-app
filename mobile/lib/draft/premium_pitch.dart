import 'package:flutter/material.dart';
import 'mock_squad.dart';
import '../design.dart' as ui;

const navy = ui.night;
const mint = ui.mint;
const coral = Color(0xfffbbf24);
const shirts = [
  Color(0xff73d9ff),
  Color(0xffffcf42),
  Color(0xffb39aff),
  Color(0xfff16a70)
];

class PitchLines extends CustomPainter {
  const PitchLines();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final stripe = Paint()..color = const Color(0x15002014);
    for (int i = 0; i < 8; i += 2) {
      canvas.drawRect(Rect.fromLTWH(0, h * i / 8, w, h / 8), stripe);
    }
    final ink = Paint()
      ..color = const Color(0x80d0ffdc)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(10, 9, w - 20, h - 18), const Radius.circular(6)), ink);
    canvas.drawLine(Offset(10, h / 2), Offset(w - 10, h / 2), ink);
    canvas.drawCircle(Offset(w / 2, h / 2), w * .13, ink);
    final dot = Paint()..color = ink.color;
    canvas.drawCircle(Offset(w / 2, h / 2), 2, dot);
    for (final top in [true, false]) {
      for (final scale in [.52, .25]) {
        final depth = h * scale * .30;
        canvas.drawRect(Rect.fromLTWH(w * (1 - scale) / 2,
            top ? 9 : h - depth - 9, w * scale, depth), ink);
      }
      final penalty = Offset(w / 2, top ? h * .13 : h * .87);
      canvas.drawCircle(penalty, 1.7, dot);
    }
  }
  @override
  bool shouldRepaint(PitchLines oldDelegate) => false;
}

class _Kit extends CustomPainter {
  const _Kit(this.color, this.pattern);
  final Color color;
  final int pattern;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 40, size.height / 40);
    final path = Path()
      ..moveTo(13, 3)
      ..quadraticBezierTo(20, 10, 27, 3)
      ..lineTo(35, 7)
      ..lineTo(40, 17)
      ..lineTo(32, 21)
      ..lineTo(31, 17)
      ..lineTo(31, 37)
      ..lineTo(9, 37)
      ..lineTo(9, 17)
      ..lineTo(8, 21)
      ..lineTo(0, 17)
      ..lineTo(5, 7)
      ..close();
    canvas.drawShadow(path, const Color(0xff001f20), 3, false);
    canvas.save();
    canvas.clipPath(path);
    canvas.drawPath(path, Paint()..shader = LinearGradient(
      begin: Alignment.topLeft, end: Alignment.bottomRight,
      colors: [Color.lerp(color, Colors.white, .15)!, color, Color.lerp(color, Colors.black, .23)!]
    ).createShader(const Rect.fromLTWH(0, 0, 40, 40)));
    final accent = Paint()..color = Colors.white.withAlpha(155);
    final dark = Paint()..color = const Color(0x65203343);
    if (pattern == 0 || pattern == 2) {
      for (var x = 11; x < 31; x += 7) {
        canvas.drawRect(Rect.fromLTWH(x.toDouble(), 4, 2.5, 32), accent);
      }
    } else if (pattern == 1) {
      canvas.drawRect(const Rect.fromLTWH(0, 15, 40, 5), dark);
    } else {
      canvas.drawPath(Path()..moveTo(0, 39)..lineTo(31, 2)..lineTo(38, 8)..lineTo(8, 42)..close(), dark);
    }
    canvas.drawPath(path, Paint()..color = const Color(0x55062735)..style = PaintingStyle.stroke..strokeWidth = 1.3);
    canvas.drawCircle(const Offset(20, 2), 6, Paint()..color = navy);
    canvas.drawCircle(const Offset(25, 13), 1.8, Paint()..color = navy);
    canvas.restore();
  }
  @override
  bool shouldRepaint(_Kit oldDelegate) => color != oldDelegate.color || pattern != oldDelegate.pattern;
}

class ClubKit extends StatelessWidget {
  const ClubKit(this.club, {super.key, this.badge, this.size = 40});
  final String club;
  final String? badge;
  final double size;
  @override
  Widget build(BuildContext context) {
    final index = club.codeUnits.fold<int>(0, (a, b) => (a * 31 + b) % 4);
    return SizedBox(width: size + 6, height: size,
      child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
        CustomPaint(size: Size.square(size), painter: _Kit(shirts[index], index)),
        if (badge != null) Positioned(left: 0, top: 0, child: Container(
          width: 22, height: 22, alignment: Alignment.center,
          decoration: BoxDecoration(color: navy, shape: BoxShape.circle,
              border: Border.all(color: Colors.white60)),
          child: Text(badge!, style: ui.type(10, Colors.white, 800))))
      ]));
  }
}

class Shirt extends StatelessWidget {
  const Shirt(this.player, {super.key, this.badge, this.size = 42});
  final Player player;
  final String? badge;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: size + 6, height: size,
    child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
      CustomPaint(size: Size.square(size), painter: _Kit(shirts[player.club], player.club)),
      if (badge != null)
        Positioned(left: -1, top: -1, child: Container(
          width: 22, height: 22, alignment: Alignment.center,
          decoration: BoxDecoration(color: navy, shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withAlpha(100))),
          child: Text(badge!, style: ui.type(10, Colors.white, 800)))),
    ]));
}

class Lineup extends StatelessWidget {
  const Lineup(this.squad, this.edit, this.pick, {super.key});
  final MockSquad squad;
  final ValueChanged<Player> edit;
  final ValueChanged<String> pick;

  Widget slot(Player? p, String role) => Flexible(
    child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 86),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3),
        child: Material(color: Colors.transparent, borderRadius: BorderRadius.circular(9),
          child: InkWell(
            key: p == null ? null : ValueKey('edit-${p.name}'),
            borderRadius: BorderRadius.circular(9),
            onTap: () => p == null ? pick(role) : edit(p),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(height: 42, width: double.infinity, alignment: Alignment.center,
                decoration: const BoxDecoration(color: Color(0x44051d22),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(9))),
                child: p == null
                    ? const Icon(Icons.add_circle_outline, color: Colors.white, size: 29)
                    : Shirt(p, badge: p == squad.captain ? 'C' : p == squad.vice ? 'VC' : null, size: 38)),
              Container(width: double.infinity, padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
                decoration: const BoxDecoration(color: Color(0xfff6faf9),
                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(7))),
                child: Column(children: [
                  Text(p?.name ?? role, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: ui.type(12, navy, 800)),
                  Text(p == null ? 'Add' : p.injured ? 'Injured' : '${credits(p.units)} cr',
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: ui.type(10, p?.injured == true ? const Color(0xffbe123c) : const Color(0xff244758), 700))
                ]))
            ]))))));

  @override
  Widget build(BuildContext context) {
    final subs = squad.bench.where((p) => p.role != 'GK').toList();
    final gk = squad.bench.where((p) => p.role == 'GK').firstOrNull;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(19),
          gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomRight,
              colors: [Color(0xff13a66b), Color(0xff08794d)])),
        child: CustomPaint(painter: const PitchLines(),
          child: Padding(padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            child: Column(children: [
              for (final role in quota.keys)
                Padding(padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      for (int i = 0; i < squad.requiredFor(role); i++)
                        slot(squad.line(role).elementAtOrNull(i), role)
                    ]))
            ])))),
      const SizedBox(height: 10),
      Container(padding: const EdgeInsets.fromLTRB(5, 8, 5, 8),
        decoration: BoxDecoration(color: ui.surface, borderRadius: BorderRadius.circular(14)),
        child: Column(children: [
          Text('SUBSTITUTES', style: ui.type(11, ui.muted, 800).copyWith(letterSpacing: 1.4)),
          const SizedBox(height: 5),
          Row(children: [
            for (final s in ['Reserve GK', 'Sub 1', 'Sub 2', 'Sub 3'])
              Expanded(child: Center(child: Text(s, style: ui.type(10, ui.muted, 600))))
          ]),
          const SizedBox(height: 4),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            slot(gk, 'GK'),
            for (int i = 0; i < 3; i++) slot(subs.elementAtOrNull(i), 'All')
          ])
        ]))
    ]);
  }
}

class LineupList extends StatelessWidget {
  const LineupList(this.squad, this.edit, {super.key});
  final MockSquad squad;
  final ValueChanged<Player> edit;

  Widget section(String label, List<Player> players, {bool reserve = false}) =>
    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
        child: Text(label, style: ui.type(15, ui.muted, 800))),
      if (players.isEmpty)
        Padding(padding: const EdgeInsets.all(12), child: Text('No players selected', style: ui.type(13, ui.muted))),
      for (var i = 0; i < players.length; i++)
        Material(color: ui.surface,
          child: InkWell(
            key: ValueKey('list-${players[i].name}'),
            onTap: () => edit(players[i]),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: ui.line))),
              child: Row(children: [
                Shirt(players[i], size: 40, badge: players[i] == squad.captain ? 'C' : players[i] == squad.vice ? 'VC' : null),
                const SizedBox(width: 12),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(players[i].name, style: ui.type(16, Colors.white, 800)),
                  const SizedBox(height: 3),
                  Text('${reserve ? (players[i].role == 'GK' ? 'Reserve GK · ' : 'Sub ${players.take(i + 1).where((p) => p.role != 'GK').length} · ') : ''}${players[i].role} · ${teams[players[i].club]}${players[i].injured ? ' · Injured' : ''}',
                    style: ui.type(12, players[i].injured ? coral : ui.muted, 600), maxLines: 2, overflow: TextOverflow.ellipsis)
                ])),
                const SizedBox(width: 7),
                Text(credits(players[i].units), style: ui.type(15, Colors.white, 800)),
                const SizedBox(width: 8),
                const Icon(Icons.chevron_right, color: ui.muted, size: 18)
              ]))))
    ]);

  @override
  Widget build(BuildContext context) => Column(children: [
    section('Starters', squad.starters),
    section('Bench priority', squad.bench, reserve: true)
  ]);
}
