part of 'main.dart';

// A formation preview only. Nothing here submits or persists a squad.
typedef _Player = Map<String, dynamic>;

class _TeamDraft {
  static const slots = [
    'GK',
    'DEF',
    'DEF',
    'DEF',
    'DEF',
    'MID',
    'MID',
    'MID',
    'MID',
    'FWD',
    'FWD',
    'GK',
    'DEF',
    'MID',
    'FWD'
  ];
  final picks = <int, _Player>{};
  int? captain, vice;
  bool list = false;
  int get cents => picks.values.fold(0,
      (sum, p) => sum + int.parse((p['price'] as String).replaceAll('.', '')));
  void assign(int slot, _Player? player) {
    if (captain == slot) captain = null;
    if (vice == slot) vice = null;
    if (player == null) {
      picks.remove(slot);
    } else {
      picks[slot] = player;
    }
  }
}

class _TeamPitch extends StatefulWidget {
  const _TeamPitch(
      {super.key,
      required this.draft,
      required this.api,
      required this.season,
      required this.week,
      required this.expired,
      required this.weekError,
      required this.refresh});
  final _TeamDraft draft;
  final FantasyApi api;
  final int season;
  final Map? week;
  final String? weekError;
  final VoidCallback expired, refresh;
  @override
  State<_TeamPitch> createState() => _TeamPitchState();
}

class _TeamPitchState extends State<_TeamPitch> {
  _TeamDraft get d => widget.draft;
  Future<void> edit(int slot) async {
    final position = _TeamDraft.slots[slot];
    final old = d.picks[slot];
    final taken = d.picks.values.map((p) => p['id']).toSet();
    await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (ctx) => FractionallySizedBox(
            heightFactor: .76,
            child: _Picker(
                api: widget.api,
                season: widget.season,
                position: position,
                taken: taken,
                expired: widget.expired,
                header: old == null
                    ? null
                    : Column(children: [
                        Text('${old['name']}', style: type(20)),
                        Wrap(alignment: WrapAlignment.center, children: [
                          if (slot < 11) ...[
                            TextButton(
                                onPressed: () {
                                  setState(() {
                                    if (d.vice == slot) d.vice = null;
                                    d.captain = slot;
                                  });
                                  Navigator.pop(ctx);
                                },
                                child: const Text('Captain')),
                            TextButton(
                                onPressed: () {
                                  setState(() {
                                    if (d.captain == slot) d.captain = null;
                                    d.vice = slot;
                                  });
                                  Navigator.pop(ctx);
                                },
                                child: const Text('Vice-captain'))
                          ],
                          TextButton(
                              onPressed: () {
                                setState(() => d.assign(slot, null));
                                Navigator.pop(ctx);
                              },
                              child: Text('Remove', style: type(14, rose)))
                        ])
                      ]),
                pick: (p) {
                  setState(() => d.assign(slot, p));
                  Navigator.pop(ctx);
                })));
  }

  String info(_Player player) {
    if (player['status'] == 'injured') return 'Injured';
    final id = player['club']['id'];
    if (id != null) {
      for (final f in widget.week?['fixtures'] ?? []) {
        for (final home in [true, false]) {
          if (f[home ? 'home_id' : 'away_id'] == id) {
            final opponent = f[home ? 'away' : 'home']['name'].toString();
            return '${opponent.characters.take(3).toString().toUpperCase()} (${home ? 'H' : 'A'})';
          }
        }
      }
    }
    return '${player['price']} cr';
  }

  Widget tile(int i) {
    final p = d.picks[i];
    final pos = _TeamDraft.slots[i];
    final role = d.captain == i
        ? 'C'
        : d.vice == i
            ? 'V'
            : '';
    final name = p == null
        ? pos
        : p['name'].toString().trim().split(RegExp(r'\s+')).last;
    final note = p == null ? 'Add' : info(p);
    final club = p?['club']['id'] as int? ?? 0;
    final color = p == null
        ? mint
        : const [
            Color(0xffef515a),
            Color(0xff78d9ff),
            Color(0xffffcf42),
            Color(0xffe4eeff),
            Color(0xffaa93ff),
            Color(0xff45edb9)
          ][club % 6];
    final kit = p == null
        ? const Icon(Icons.add_circle_outline, color: Colors.white, size: 34)
        : CustomPaint(
            size: const Size.square(39),
            painter: Shirt(color, pattern: club % 3));
    if (d.list) {
      return ListTile(
          key: Key('slot$i'),
          onTap: () => edit(i),
          leading: kit,
          title: Text(p == null ? 'Add $pos' : '${p['name']} $role',
              style: type(15)),
          subtitle:
              Text(p == null ? pos : "$pos · ${p['club']['name']} · $note"),
          trailing: const Icon(Icons.chevron_right));
    }
    return Semantics(
        button: true,
        label: p == null ? 'Add $pos' : "${p['name']} $role $note",
        excludeSemantics: true,
        child: Material(
            color: Colors.transparent,
            child: InkWell(
                key: Key('slot$i'),
                onTap: () => edit(i),
                child: Container(
                    width: 76,
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Column(children: [
                      Stack(alignment: Alignment.center, children: [
                        Container(
                            height: 42,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                                color: Color(0x55042123),
                                borderRadius: BorderRadius.vertical(
                                    top: Radius.circular(9))),
                            child: kit),
                        if (role.isNotEmpty)
                          Positioned(
                              top: 0,
                              left: 0,
                              child: CircleAvatar(
                                  radius: 10,
                                  backgroundColor: night,
                                  child: Text(role, style: type(11))))
                      ]),
                      Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          decoration: const BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.vertical(
                                  bottom: Radius.circular(6))),
                          child: Column(children: [
                            Text(name,
                                style: type(12, night, 800),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis),
                            Text(note,
                                style: type(
                                    10,
                                    note == 'Injured'
                                        ? const Color(0xffb00026)
                                        : night),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis)
                          ]))
                    ])))));
  }

  Widget row(int first, int count) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        for (int i = first; i < first + count; i++) Flexible(child: tile(i))
      ]));
  @override
  Widget build(BuildContext context) {
    final week = widget.week;
    final cost = d.cents;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 10),
      if (widget.weekError != null)
        notice(widget.weekError!, widget.refresh)
      else
        Text(
            week == null
                ? 'No upcoming deadline'
                : '${week['name']} · ${nepalTime(week['deadline_nepal'] ?? week['deadline'])}',
            style: type(13, muted),
            textAlign: TextAlign.center),
      const SizedBox(height: 8),
      Wrap(alignment: WrapAlignment.spaceBetween, spacing: 8, children: [
        Text('4-4-2   ·   ${d.picks.length}/15', style: type(14)),
        Text('${(cost / 100).toStringAsFixed(2)} / 100 cr',
            style: type(14, cost > 10000 ? rose : mint))
      ]),
      const SizedBox(height: 8),
      SegmentedButton<bool>(
          segments: const [
            ButtonSegment(
                value: false,
                label: Text('Pitch'),
                icon: Icon(Icons.stadium_outlined)),
            ButtonSegment(
                value: true, label: Text('List'), icon: Icon(Icons.list))
          ],
          showSelectedIcon: false,
          selected: {d.list},
          onSelectionChanged: (v) => setState(() => d.list = v.single)),
      const SizedBox(height: 10),
      if (d.list) ...[for (int i = 0; i < 11; i++) tile(i)] else
        ClipRRect(
            borderRadius: radius,
            child: CustomPaint(
                painter: const _Grass(),
                child: Column(
                    children: [row(0, 1), row(1, 4), row(5, 4), row(9, 2)]))),
      const SizedBox(height: 8),
      Container(
          decoration: const BoxDecoration(color: panel, borderRadius: radius),
          padding: const EdgeInsets.only(top: 6),
          child: Column(children: [
            Text('SUBSTITUTES',
                style: type(11, muted).copyWith(letterSpacing: 1.5)),
            if (d.list) ...[for (int i = 11; i < 15; i++) tile(i)] else
              row(11, 4)
          ])),
      const SizedBox(height: 8),
      Text('Session draft only · Tap a shirt to edit. No team is submitted.',
          textAlign: TextAlign.center, style: type(13, muted))
    ]);
  }
}

class _Grass extends CustomPainter {
  const _Grass();
  @override
  void paint(Canvas c, Size s) {
    final w = s.width, h = s.height;
    final p = Paint();
    for (int i = 0; i < 12; i++) {
      c.drawRect(
          Rect.fromLTWH(0, h * i / 12, w, h / 12 + 1),
          p
            ..color =
                i.isEven ? const Color(0xff058857) : const Color(0xff079860));
    }
    p
      ..color = Colors.white54
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    c.drawPath(
        Path()
          ..moveTo(0, h * .42)
          ..lineTo(w * .1, 12)
          ..lineTo(w * .9, 12)
          ..lineTo(w, h * .42)
          ..moveTo(w * .24, 12)
          ..lineTo(w * .2, h * .18)
          ..lineTo(w * .8, h * .18)
          ..lineTo(w * .76, 12)
          ..moveTo(0, h * .57)
          ..lineTo(w, h * .57),
        p);
    c.drawOval(
        Rect.fromCenter(
            center: Offset(w / 2, h * .57), width: w * .38, height: h * .22),
        p);
    c.drawRect(Rect.fromLTWH(w * .4, 3, w * .2, 9), p..color = Colors.white);
  }

  @override
  bool shouldRepaint(_Grass oldDelegate) => false;
}

class _Picker extends StatefulWidget {
  const _Picker(
      {required this.api,
      required this.season,
      required this.position,
      required this.taken,
      required this.expired,
      required this.pick,
      this.header});
  final FantasyApi api;
  final int season;
  final String position;
  final Set<dynamic> taken;
  final VoidCallback expired;
  final ValueChanged<_Player> pick;
  final Widget? header;
  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  final rows = <_Player>[];
  bool busy = false;
  String? error;
  int page = 0, last = 1;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.api
          .players(widget.season, '', widget.position, page + 1);
      if (!mounted) return;
      rows.addAll(result.players.where((p) =>
          p['position'] == widget.position && !widget.taken.contains(p['id'])));
      page = result.page;
      last = result.lastPage;
    } catch (e) {
      if (!mounted) return;
      if (e is ApiFailure && e.unauthorized) {
        widget.expired();
        return;
      }
      error = e is ApiFailure ? e.message : 'Unable to load players.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) =>
      ListView(padding: const EdgeInsets.symmetric(horizontal: 16), children: [
        if (widget.header != null) widget.header!,
        Text('Choose ${widget.position}', style: type(19)),
        gap,
        for (final p in rows)
          ListTile(
              key: Key("pick${p['id']}"),
              title: Text("${p['name']}", style: type(16)),
              subtitle: Text("${p['club']['name']} · ${p['status']}"),
              trailing: Text("${p['price']}", style: type(15, mint)),
              onTap: () => widget.pick(p)),
        if (busy)
          const Skeleton()
        else if (error != null)
          notice(error!, load)
        else if (page < last)
          TextButton(onPressed: load, child: const Text('Load more'))
        else if (rows.isEmpty)
          const Text('No more players available in this position.'),
        gap
      ]);
}
