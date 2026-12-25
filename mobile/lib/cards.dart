part of 'main.dart';

Widget box(Widget child) => Container(
    padding: const EdgeInsets.all(16),
    decoration: const BoxDecoration(color: panel, borderRadius: radius),
    child: child);
Widget notice(String message, VoidCallback action, [String label = 'Retry']) =>
    box(Column(children: [
      Icon(label == 'Retry' ? Icons.cloud_off : Icons.info_outline,
          color: muted),
      gap,
      Text(message, textAlign: TextAlign.center),
      TextButton(onPressed: action, child: Text(label))
    ]));

class Skeleton extends StatelessWidget {
  const Skeleton({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
      label: 'Loading',
      child: Column(children: [
        for (int i = 0; i < 3; i++)
          Container(
              height: i == 0 ? 120 : 68,
              margin: const EdgeInsets.only(top: 12),
              decoration:
                  const BoxDecoration(color: panel, borderRadius: radius))
      ]));
}

class AppVersion extends StatefulWidget {
  const AppVersion({super.key});
  @override
  State<AppVersion> createState() => _AppVersionState();
}

class _AppVersionState extends State<AppVersion> {
  final version =
      const MethodChannel('nepal_fantasy/app').invokeMethod<String>('version');
  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
      future: version,
      builder: (_, snapshot) => Text(
          'Nepal Fantasy${snapshot.hasData ? '  v${snapshot.data}' : ''}',
          style: type(14, muted)));
}

String dateLabel(String day) {
  final date = DateTime.tryParse(day);
  if (date == null) return day;
  const days = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday'
  ];
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec'
  ];
  return '${days[date.weekday - 1]}, ${date.day} ${months[date.month - 1]} ${date.year}';
}

class WeekBanner extends StatelessWidget {
  const WeekBanner({super.key, required this.week, required this.remaining});
  final Map week;
  final Duration? remaining;
  @override
  Widget build(BuildContext context) {
    final d = remaining;
    return ClipRRect(
        borderRadius: radius,
        child: CustomPaint(
            painter: const Stadium(),
            child: Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                    gradient: LinearGradient(
                        colors: [night, Color(0xe1102440), Color(0x15102440)],
                        stops: [0, .39, 1])),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${week['name']}',
                          style: type(25, Colors.white, 800)),
                      const SizedBox(height: 12),
                      Text('DEADLINE',
                          style: type(11, muted).copyWith(letterSpacing: 1.6)),
                      if (d != null)
                        Text(
                            d.inSeconds <= 0
                                ? 'Deadline passed'
                                : d.inMinutes == 0
                                    ? '< 1 min'
                                    : '${d.inDays}d  ${d.inHours % 24}h  ${d.inMinutes % 60}m',
                            style: type(23, mint, 800)),
                      const SizedBox(height: 4),
                      Text(
                          nepalTime(week['deadline_nepal'] ?? week['deadline']),
                          style: type(13))
                    ]))));
  }
}

class FixtureRow extends StatelessWidget {
  const FixtureRow({super.key, required this.fixture});
  final Map fixture;
  Widget team(String side) {
    final name = '${fixture[side]['name']}';
    final letters = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w.characters.first)
        .join()
        .toUpperCase();
    final color = const [
      mint,
      Color(0xffffc66e),
      Color(0xffa6afff),
      rose,
      Color(0xff71ccff)
    ][name.codeUnits.fold(0, (a, b) => a + b) % 5];
    return Expanded(
        child: Column(children: [
      Stack(alignment: Alignment.center, children: [
        Icon(Icons.shield, color: color, size: 32),
        Text(letters, style: type(10, night, 800))
      ]),
      Text(name, textAlign: TextAlign.center, style: type(12))
    ]));
  }

  @override
  Widget build(BuildContext context) => Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
      decoration: const BoxDecoration(color: panel, borderRadius: radius),
      child: Row(children: [
        team('home'),
        Flexible(
            flex: 1,
            child: Center(
                child: Text(nepalTime(fixture['kickoff']).split(' · ').last,
                    style: type(14, mint), textAlign: TextAlign.center))),
        team('away')
      ]));
}

class Shirt extends CustomPainter {
  const Shirt(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 40, size.height / 40);
    final path = Path()
      ..moveTo(13, 3)
      ..quadraticBezierTo(20, 12, 27, 3)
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
    canvas.drawPath(path, Paint()..color = color);
    canvas.clipPath(path);
    canvas.drawPath(
        Path()
          ..moveTo(0, 39)
          ..lineTo(34, 4)
          ..lineTo(39, 10)
          ..lineTo(8, 42)
          ..close(),
        Paint()..color = Colors.black26);
    canvas.drawCircle(const Offset(25, 13), 2, Paint()..color = night);
  }

  @override
  bool shouldRepaint(Shirt oldDelegate) => color != oldDelegate.color;
}

class PlayerRow extends StatelessWidget {
  const PlayerRow({super.key, required this.player});
  final Map player;
  @override
  Widget build(BuildContext context) {
    final pos = player['position'];
    final color = const {
          'GK': Color(0xfffbbf24),
          'DEF': Color(0xff75caff),
          'MID': mint,
          'FWD': rose
        }[pos] ??
        muted;
    final status = '${player['status']}';
    final active = status == 'active';
    Widget kit(double size) =>
        CustomPaint(size: Size.square(size), painter: Shirt(color));
    void open() => showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        builder: (ctx) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 42),
            child: Column(children: [
              kit(76),
              gap,
              Text('${player['name']}', style: type(24)),
              Text('${player['club']['name']}', style: type(16, muted)),
              gap,
              for (final entry in {
                'Position': pos,
                'Price': player['price'],
                'Status': status,
                if (player['form'] != null) 'Form': player['form']
              }.entries)
                ListTile(
                    title: Text(entry.key),
                    trailing: Text('${entry.value}', style: type(16, mint))),
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close'))
            ])));
    return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
            color: panel,
            borderRadius: radius,
            child: InkWell(
                borderRadius: radius,
                onTap: open,
                child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 12),
                    child: Row(children: [
                      kit(36),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text('${player['name']}', style: type(16)),
                            Text('$pos · ${player['club']['name']}',
                                style: type(12, muted, 500)),
                            Text(status, style: type(11, active ? mint : rose))
                          ])),
                      const SizedBox(width: 4),
                      Column(children: [
                        Text('${player['price']}', style: type(16)),
                        Text('Price', style: type(11, muted))
                      ]),
                      const Icon(Icons.chevron_right, size: 18, color: muted)
                    ])))));
  }
}
