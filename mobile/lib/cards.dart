part of 'main.dart';

Widget box(Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: surface, borderRadius: radius, border: Border.all(color: line)),
    child: child);

class Recovery extends StatelessWidget {
  const Recovery({super.key, required this.message, required this.retry});
  final String message;
  final VoidCallback retry;
  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        gap,
        ClipRRect(
            borderRadius: radius,
            child: AspectRatio(
                aspectRatio: 1.52,
                child: Stack(fit: StackFit.expand, children: [
                  const CustomPaint(painter: Stadium()),
                  Align(
                      alignment: const Alignment(0, .86),
                      child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                              color: night,
                              borderRadius: BorderRadius.circular(36)),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.cloud_off_outlined,
                                color: rose, size: 19),
                            const SizedBox(width: 8),
                            Flexible(
                                child: Text('Connection interrupted',
                                    style: type(13)))
                          ])))
                ]))),
        const SizedBox(height: 28),
        Text('Couldn’t load competitions',
            textAlign: TextAlign.center, style: type(24, Colors.white, 800)),
        gap,
        Semantics(
            liveRegion: true,
            child: Text(message,
                style: type(16, muted, 550), textAlign: TextAlign.center)),
        const SizedBox(height: 26),
        FilledButton.icon(
            onPressed: retry,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry')),
        gap,
        Text(
            'You’re still signed in. Your season list will appear when the server responds.',
            style: type(14, muted, 550),
            textAlign: TextAlign.center)
      ]);
}

Widget notice(String message, VoidCallback action, [String label = 'Retry']) =>
    Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: box(Column(children: [
          Icon(
              label == 'Retry' ? Icons.cloud_off : Icons.sports_soccer_outlined,
              color: label == 'Retry' ? rose : mint,
              size: 30),
          const SizedBox(height: 10),
          Text(message, style: type(16), textAlign: TextAlign.center),
          gap,
          FilledButton(onPressed: action, child: Text(label))
        ])));

class Skeleton extends StatelessWidget {
  const Skeleton({super.key});
  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h) => Container(
        width: w,
        height: h,
        decoration: const BoxDecoration(color: line, borderRadius: radius));
    return Semantics(
        label: 'Loading',
        child: Column(children: [
          gap,
          box(Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [bar(135, 14), gap, bar(190, 30), gap, bar(105, 12)])),
          gap,
          for (int i = 0; i < 4; i++)
            Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: box(Row(children: [
                  bar(42, 46),
                  const SizedBox(width: 14),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                        bar(152, 16),
                        const SizedBox(height: 8),
                        bar(98, 12)
                      ])),
                  bar(44, 18)
                ])))
        ]));
  }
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
                padding: const EdgeInsets.all(18),
                decoration: const BoxDecoration(
                    gradient: LinearGradient(
                        colors: [Color(0xff102b36), Color(0xe0081426), Color(0x70102440)],
                        stops: [0, .50, 1])),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        const Icon(Icons.timer_outlined, color: mint, size: 16),
                        const SizedBox(width: 6),
                        Flexible(
                            child: Text('GAMEWEEK DEADLINE',
                                style: type(11, mint, 800)
                                    .copyWith(letterSpacing: 1.5)))
                      ]),
                      const SizedBox(height: 8),
                      Text('${week['name']}',
                          style: type(22, Colors.white, 800)),
                      const SizedBox(height: 12),
                      if (d != null)
                        Text(
                            d.inSeconds <= 0
                                ? 'Deadline passed'
                                : d.inMinutes == 0
                                    ? '< 1 min'
                                    : '${d.inDays}d  ${d.inHours % 24}h  ${d.inMinutes % 60}m',
                            style: type(30, mint, 800).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                      const SizedBox(height: 4),
                      Row(children: [
                        Container(width: 3, height: 18, color: mint),
                        const SizedBox(width: 8),
                        Expanded(child: Text(
                            nepalTime(week['deadline_nepal'] ?? week['deadline']),
                            style: type(13, muted)))
                      ])
                    ]))));
  }
}

class FixtureRow extends StatelessWidget {
  const FixtureRow({super.key, required this.fixture, this.compact = false});
  final bool compact;
  final Map fixture;
  Widget team(String side) {
    final name = '${(fixture[side] as Map?)?['name'] ?? 'Unknown club'}';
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
      if (compact)
        Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
                color: color.withAlpha(24), borderRadius: BorderRadius.circular(6)),
            child: Text(letters, style: type(10, color, 800)))
      else
        Stack(alignment: Alignment.center, children: [
          Icon(Icons.shield, color: color, size: 43),
          const Icon(Icons.shield, color: night, size: 35),
          Text(letters, style: type(12, color, 800))
        ]),
      Text(name, textAlign: TextAlign.center, style: type(13, Colors.white, 750))
    ]));
  }

  @override
  Widget build(BuildContext context) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(color: surface, borderRadius: radius,
          border: Border.all(color: line)),
      child: Column(children: [
        if (fixture['gameweek'] is Map || fixture['kickoff_status'] != null) ...[
          Row(children: [
            Expanded(child: Text('${(fixture['gameweek'] as Map?)?['name'] ?? 'Fixture'}${(fixture['gameweek'] as Map?)?['deadline_status'] == 'locked' ? ' · Locked' : ''}',
              style: type(11, muted, 700), maxLines: 1, overflow: TextOverflow.ellipsis)),
            Text(fixture['kickoff_status'] == 'kickoff_passed' ? 'Kickoff passed' :
              fixture['kickoff_status'] == 'upcoming' ? 'Upcoming' : '',
              style: type(11, fixture['kickoff_status'] == 'upcoming' ? mint : muted, 700)),
          ]),
          const SizedBox(height: 9),
        ],
        Row(children: [
          team('home'),
          Flexible(
              flex: 1,
              child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('KICKOFF',
                    style: type(10, muted, 800).copyWith(letterSpacing: .8)),
                const SizedBox(height: 5),
                Text(nepalTime(fixture['kickoff']).split(' · ').last,
                    style: type(15, mint), textAlign: TextAlign.center)
              ]))),
          team('away')
        ]),
      ]));
}

class Shirt extends CustomPainter {
  const Shirt(this.color, {this.pattern = 0});
  final int pattern;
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
    if (pattern == 1) {
      for (int x = 11; x < 31; x += 7) {
        canvas.drawRect(Rect.fromLTWH(x.toDouble(), 2, 3, 36),
            Paint()..color = Colors.white70);
      }
    } else if (pattern == 2) {
      canvas.drawRect(
          const Rect.fromLTWH(0, 15, 40, 5), Paint()..color = Colors.black38);
    } else {
      canvas.drawPath(
          Path()
            ..moveTo(0, 39)
            ..lineTo(34, 4)
            ..lineTo(39, 10)
            ..lineTo(8, 42)
            ..close(),
          Paint()..color = Colors.black26);
    }
    canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = Colors.black26);
    canvas.drawCircle(const Offset(20, 2), 6, Paint()..color = night);
    canvas.drawCircle(const Offset(25, 13), 2, Paint()..color = night);
  }

  @override
  bool shouldRepaint(Shirt oldDelegate) =>
      color != oldDelegate.color || pattern != oldDelegate.pattern;
}

class PlayerRow extends StatelessWidget {
  const PlayerRow({super.key, required this.player, this.compact = false, this.directory = false});
  final bool compact, directory;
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
              Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                      shape: BoxShape.circle, color: color.withAlpha(32)),
                  child: kit(84)),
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
    if (directory) {
      final clubId = player['club']['id'];
      final clubName = '${player['club']['name']}';
      final kitIndex = clubId is int ? clubId : clubName.codeUnits.fold<int>(0, (a, b) => a + b);
      const colors = [Color(0xfff9c74f), Color(0xff74d5ff), Color(0xffe7edff), Color(0xffb7a0ff), Color(0xff40dfae), Color(0xfff06368)];
      final kitColor = colors[kitIndex.abs() % colors.length];
      return Padding(padding: const EdgeInsets.only(bottom: 7), child: Material(
        color: surface,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: open,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(border: Border.all(color: line), borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              CustomPaint(size: const Size.square(40), painter: Shirt(kitColor, pattern: kitIndex.abs() % 3)),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${player['name']}', style: type(16, Colors.white, 800), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 3),
                Text('$pos · ${player['club']['name']}', style: type(12, muted, 600), maxLines: 1, overflow: TextOverflow.ellipsis),
                if (!active) Text(status, style: type(11, const Color(0xfffbbf24), 800)),
              ])),
              const SizedBox(width: 8),
              SizedBox(width: 58, child: Text('${player['price']}', textAlign: TextAlign.end, style: type(16, Colors.white, 800))),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right, size: 19, color: muted)
            ])))));
    }
    return Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Material(
            color: surface,
            shape: const RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: line)),
            child: InkWell(
                borderRadius: radius,
                onTap: open,
                child: Padding(
                    padding: EdgeInsets.symmetric(
                        horizontal: 12, vertical: compact ? 8 : 10),
                    child: Row(children: [
                      if (!compact)
                        Container(
                            decoration: BoxDecoration(
                                borderRadius: radius,
                                color: color.withAlpha(24)),
                            padding: const EdgeInsets.all(7),
                            child: kit(34)),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Text('${player['name']}', style: type(16)),
                            Text('${player['club']['name']}',
                                style: type(13, muted, 550)),
                            const SizedBox(height: 5),
                            Wrap(spacing: 6, children: [
                              Text('$pos', style: type(12, color, 800)),
                              Text('•  $status',
                                  style: type(12, active ? mint : const Color(0xfffbbf24)))
                            ])
                          ])),
                      const SizedBox(width: 4),
                      Column(children: [
                        Text('${player['price']}', style: type(18, mint, 800)),
                        Text('Price', style: type(11, muted))
                      ]),
                      const Icon(Icons.chevron_right, size: 18, color: muted)
                    ])))));
  }
}
