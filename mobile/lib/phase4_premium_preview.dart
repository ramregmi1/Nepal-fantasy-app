import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'draft/mock_squad.dart';
import 'draft/premium_pitch.dart';
import 'design.dart' as ui;

void main() {
  if (kDebugMode) runApp(const DraftApp());
}

class DraftApp extends StatelessWidget {
  const DraftApp({super.key, this.now});
  final DateTime Function()? now;
  @override
  Widget build(BuildContext context) => MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ui.fantasyTheme,
      home: BuilderPage(now: now ?? DateTime.now));
}

class BuilderPage extends StatefulWidget {
  const BuilderPage({super.key, required this.now});
  final DateTime Function() now;
  @override
  State<BuilderPage> createState() => _BuilderState();
}

class _BuilderState extends State<BuilderPage> {
  late final drafts = [
    for (int i = 0; i < 3; i++)
      MockSquad(i, widget.now(), carry: i == 2 ? 1 : 0)
  ];
  int league = 0;
  MockSquad get s => drafts[league];
  Scenario scene = Scenario.ready;
  bool picking = false;
  bool listMode = false;
  String filter = 'All', query = '', sorting = 'Position';
  final search = TextEditingController();
  late final Timer tick;
  bool get locked => s.locked(widget.now());
  @override
  void initState() {
    super.initState();
    tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    tick.cancel();
    search.dispose();
    super.dispose();
  }

  void choose(String role) {
    setState(() {
      filter = role;
      query = '';
      search.clear();
      picking = true;
    });
  }

  void note(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(
              12, 0, 12, MediaQuery.viewInsetsOf(context).bottom > 0 ? 8 : 76),
          content: Text(message)));
  }

  void update(VoidCallback action) {
    if (locked || scene != Scenario.ready) {
      note('Editing is closed.');
      return;
    }
    setState(action);
  }

  Future<void> edit(Player p) async {
    if (locked) return;
    final starter = s.starters.contains(p);
    final subs = s.bench.where((x) => x.role != 'GK').toList();
    final options =
        (starter ? s.bench : s.starters).where((other) => other.role == p.role);
    final action = await showModalBottomSheet<VoidCallback>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (ctx) {
          Widget option(IconData icon, String title, VoidCallback fn) =>
              ListTile(
                  leading: Icon(icon),
                  title: Text(title),
                  onTap: () => Navigator.pop(ctx, fn));
          return SafeArea(
              child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
            ListTile(
                leading: Shirt(p),
                title: Text(p.name),
                subtitle: Text(
                    '${teams[p.club]} · ${p.role} · ${credits(p.units)} credits${p.injured ? ' · Injured' : ''}')),
            if (starter) ...[
              option(Icons.star, 'Make captain', () => s.lead(p, true)),
              option(Icons.star_border, 'Make vice-captain',
                  () => s.lead(p, false))
            ],
            for (final other in options)
              option(Icons.swap_vert, 'Swap with ${other.name}',
                  () => starter ? s.promote(other, p) : s.promote(p, other)),
            if (subs.indexOf(p) > 0)
              option(Icons.arrow_upward, 'Move up', () => s.reorder(p, -1)),
            if (subs.contains(p) && subs.indexOf(p) < subs.length - 1)
              option(Icons.arrow_downward, 'Move down', () => s.reorder(p, 1)),
            option(Icons.person_remove_outlined, 'Remove from squad',
                () => s.toggle(p))
          ])));
        });
    if (mounted && action != null) update(action);
  }

  Future<void> review() async {
    final changes = <String>[];
    for (final r in quota.keys) {
      final removed = s.outgoing.where((p) => p.role == r).toList();
      final added = s.incoming.where((p) => p.role == r).toList();
      for (int i = 0; i < removed.length; i++) {
        changes.add('${removed[i].name} to ${added[i].name}');
      }
    }
    final injuries = s.selected.where((p) => p.injured).map((p) => p.name);
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Review mock squad'),
                content: SingleChildScrollView(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                      Text(
                          'Captain: ${s.captain!.name} · Vice: ${s.vice!.name}'),
                      if (injuries.isNotEmpty)
                        Text('Injured: ${injuries.join(', ')}'),
                      const Divider(),
                      for (final change in changes) Text(change),
                      Text(s.initial
                          ? 'Unlimited initial selection'
                          : '${changes.length} ${changes.length == 1 ? 'transfer' : 'transfers'} · ${s.free} free available'),
                      Text('Deduction: ${s.cost} points',
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      const Text(
                          'Preview only. Nothing is sent or saved. Closing the demo clears your changes.')
                    ])),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Confirm mock'))
                ]));
    if (!mounted || ok != true) return;
    update(() {
      if (s.confirmMock(widget.now())) note('Preview updated · nothing saved');
    });
  }

  String get countdown {
    final left = s.deadline.difference(widget.now());
    if (locked) return 'Locked';
    return '${two(left.inHours)}:${two(left.inMinutes % 60)}:${two(left.inSeconds % 60)} left';
  }

  Widget header() => Container(
    color: navy,
    padding: const EdgeInsets.fromLTRB(16, 6, 12, 8),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        const Expanded(child: ui.Brand()),
        Text('DEMO', style: ui.type(11, coral, 800).copyWith(letterSpacing: 1)),
        PopupMenuButton<Scenario>(
          tooltip: 'Demo states',
          icon: const Icon(Icons.more_vert, color: Colors.white),
          onSelected: (v) => setState(() => scene = v),
          itemBuilder: (_) => [for (final v in Scenario.values) PopupMenuItem(value: v, child: Text(v.name))])
      ]),
      Row(children: [
        Expanded(child: DropdownButtonHideUnderline(
          child: DropdownButton<int>(
            isExpanded: true, value: league, dropdownColor: navy, iconEnabledColor: mint,
            style: ui.type(19, Colors.white, 800),
            items: [for (int i = 0; i < competitions.length; i++)
              DropdownMenuItem(value: i, child: Text(competitions[i], overflow: TextOverflow.ellipsis))],
            onChanged: (i) => setState(() {
              league = i!; scene = Scenario.ready; picking = false;
              query = ''; search.clear(); filter = 'All'; sorting = 'Position';
            })))),
        const SizedBox(width: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          decoration: BoxDecoration(color: locked ? coral.withAlpha(22) : mint.withAlpha(22), borderRadius: BorderRadius.circular(8)),
          child: Text(locked ? 'LOCKED' : countdown, style: ui.type(12, locked ? coral : mint, 800)))
      ]),
      Text('Gameweek ${s.initial ? 1 : 2} · ${npt(s.deadline)}', style: ui.type(12, ui.muted, 600)),
      const SizedBox(height: 3),
      Text('SYNTHETIC · NOTHING SAVED', style: ui.type(10, coral, 800).copyWith(letterSpacing: .6)),
      if (scene == Scenario.ready) ...[
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: BoxDecoration(color: ui.surface, borderRadius: BorderRadius.circular(13),
            border: Border.all(color: ui.line)),
          child: Column(children: [
            Row(children: [
              Expanded(child: Text('${s.selected.length}/15', style: ui.type(18, Colors.white, 800))),
              Flexible(flex: 2, child: Text('${credits(200 - s.balance)} / 100 cr',
                textAlign: TextAlign.end, style: ui.type(18, s.balance < 0 ? coral : mint, 800),
                overflow: TextOverflow.ellipsis))
            ]),
            const SizedBox(height: 5),
            ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(
              minHeight: 4, backgroundColor: ui.line,
              valueColor: AlwaysStoppedAnimation<Color>(s.balance < 0 ? coral : mint),
              value: ((200 - s.balance) / 200).clamp(0.0, 1.0).toDouble())),
            const SizedBox(height: 7),
            Row(children: [
              Expanded(child: Text('${credits(s.balance)} cr left', style: ui.type(11, ui.muted, 700))),
              Text(s.initial ? 'Unlimited transfers' : '${s.free} free · ${s.deductions + s.cost} pts hit',
                  style: ui.type(11, s.cost > 0 ? coral : ui.muted, 700))
            ])
          ]))
      ]
    ]));

  Widget picker() {
    final visible = s.roster
        .where((p) => (filter == 'All' || p.role == filter) &&
          '${p.name} ${teams[p.club]}'.toLowerCase().contains(query.trim().toLowerCase()))
        .toList();
    if (sorting == 'Price low') {
      visible.sort((a, b) => a.units.compareTo(b.units));
    } else if (sorting == 'Price high') {
      visible.sort((a, b) => b.units.compareTo(a.units));
    } else if (sorting == 'Name') {
      visible.sort((a, b) => a.name.compareTo(b.name));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      TextField(
        controller: search,
        onChanged: (v) => setState(() => query = v),
        decoration: InputDecoration(
          hintText: 'Search player or club',
          prefixIcon: const Icon(Icons.search),
          filled: true, fillColor: ui.panel, isDense: true,
          suffixIcon: query.isEmpty ? null : IconButton(
            tooltip: 'Clear search', icon: const Icon(Icons.close),
            onPressed: () { search.clear(); setState(() => query = ''); }),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: ui.line)))),
      Wrap(spacing: 6, children: [
        for (final r in ['All', ...quota.keys])
          ChoiceChip(showCheckmark: false, labelPadding: const EdgeInsets.symmetric(horizontal: 4),
            label: Text(r, style: ui.type(12, filter == r ? navy : ui.muted, 800)),
            backgroundColor: ui.surface, selectedColor: mint,
            side: BorderSide(color: filter == r ? mint : ui.line),
            selected: filter == r, onSelected: (_) => setState(() => filter = r))
      ]),
      Row(children: [
        Expanded(child: Text('${visible.length} players', style: ui.type(16, Colors.white, 800))),
        PopupMenuButton<String>(
          tooltip: 'Sort players',
          initialValue: sorting,
          onSelected: (v) => setState(() => sorting = v),
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'Position', child: Text('Position order')),
            const PopupMenuItem(value: 'Price low', child: Text('Price: low to high')),
            const PopupMenuItem(value: 'Price high', child: Text('Price: high to low')),
            const PopupMenuItem(value: 'Name', child: Text('Name A–Z'))
          ],
          child: Padding(padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 5),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.sort, size: 18, color: mint),
              const SizedBox(width: 5), Text(sorting, style: ui.type(12, mint, 700)),
              const Icon(Icons.expand_more, size: 16, color: mint)
            ])))
      ]),
      if (visible.isEmpty)
        const Padding(padding: EdgeInsets.all(24), child: Text('No players match your search.'))
      else
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: ui.surface, borderRadius: BorderRadius.circular(13)),
          child: Column(children: [
            Container(color: ui.elevated, padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
              child: Row(children: [
                Expanded(child: Text('PLAYER', style: ui.type(10, ui.muted, 800))),
                Text('CREDITS', style: ui.type(10, ui.muted, 800)),
                const SizedBox(width: 48)
              ])),
            for (final p in visible)
              Material(color: s.selected.contains(p) ? const Color(0xff112e35) : ui.surface,
                child: InkWell(
                  key: ValueKey('pick-${p.name}'),
                  onTap: locked ? null : () => update(() {
                    if (!s.selected.contains(p) && s.group(p.role).length >= quota[p.role]!) {
                      note('Remove a ${p.role} first.'); return;
                    }
                    s.toggle(p);
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                    decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: ui.line))),
                    child: Row(children: [
                      Shirt(p, size: 38),
                      const SizedBox(width: 10),
                      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.name, style: ui.type(16, Colors.white, 800)),
                        const SizedBox(height: 3),
                        Text('${p.role} · ${teams[p.club]}',
                          style: ui.type(12, ui.muted, 600), maxLines: 1, overflow: TextOverflow.ellipsis),
                        if (p.injured) Text('Injured', style: ui.type(11, coral, 800))
                      ])),
                      const SizedBox(width: 8),
                      Text(credits(p.units), style: ui.type(16, Colors.white, 800)),
                      const SizedBox(width: 11),
                      Container(width: 34, height: 34,
                        decoration: BoxDecoration(shape: BoxShape.circle,
                          color: s.selected.contains(p) ? mint : ui.elevated),
                        child: Icon(s.selected.contains(p) ? Icons.check_rounded : Icons.add_rounded,
                          color: s.selected.contains(p) ? navy : mint, size: 21))
                    ]))))
          ]))
    ]);
  }

  Widget body() {
    if (scene != Scenario.ready) {
      final text = switch (scene) {
        Scenario.loading => 'Loading demo squad…',
        Scenario.empty => 'No registered players in this demo.',
        Scenario.offline => 'Offline · Editing unavailable.',
        Scenario.expired => 'Session expired · Sign in again in the live app.',
        _ => 'Could not load the demo roster.'
      };
      return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (scene == Scenario.loading) const CircularProgressIndicator(),
        Text(text),
        TextButton(
            onPressed: () => setState(() => scene = Scenario.ready),
            child: const Text('Return to demo'))
      ]));
    }
    return SingleChildScrollView(
        key: ValueKey('$league-$picking'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SegmentedButton<bool>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: const Color(0xff12d4bd),
                  selectedForegroundColor: navy,
                  foregroundColor: Colors.white,
                  backgroundColor: ui.surface,
                  side: const BorderSide(color: ui.line),
                  textStyle: ui.type(14, Colors.white, 800)),
              segments: const [
                ButtonSegment(value: false, label: Text('My squad')),
                ButtonSegment(value: true, label: Text('Players'))
              ],
              selected: {picking},
              onSelectionChanged: (v) => setState(() => picking = v.first)),
          const SizedBox(height: 10),
          Wrap(alignment: WrapAlignment.spaceBetween, spacing: 4, runSpacing: 4, children: [
            for (final r in quota.keys)
              Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6), color: s.group(r).length == quota[r] ? const Color(0xff183d38) : ui.surface),
                  child: Text('$r ${s.group(r).length}/${quota[r]}',
                      style: ui.type(11, s.group(r).length == quota[r] ? mint : ui.muted, 800)))
          ]),
          if (picking) ...[
            const SizedBox(height: 10),
            picker()
          ] else ...[
            Row(children: [
              const Expanded(
                  child: Text('Starting XI',
                      style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: Colors.white))),
              DropdownButton<String>(
                  value: s.formation,
                  onChanged: locked ? null : (f) => update(() => s.shape(f!)),
                  items: [
                    for (final f in formations)
                      DropdownMenuItem(
                          value: f, child: Text(f.split('').join('–')))
                  ])
            ]),
            SegmentedButton<bool>(
                showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: const Color(0xff12d4bd),
                  selectedForegroundColor: navy,
                  foregroundColor: Colors.white,
                  backgroundColor: ui.surface,
                  side: const BorderSide(color: ui.line),
                  textStyle: ui.type(13, Colors.white, 800)),
                segments: const [
                  ButtonSegment(value: false, icon: Icon(Icons.sports_soccer), label: Text('Pitch')),
                  ButtonSegment(value: true, icon: Icon(Icons.list), label: Text('List'))
                ],
                selected: {listMode},
                onSelectionChanged: (v) => setState(() => listMode = v.first)),
            const SizedBox(height: 10),
            if (listMode) LineupList(s, edit) else Lineup(s, edit, choose),
            if (s.selected.any((p) => p.injured))
              Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                      'Injured: ${s.selected.where((p) => p.injured).map((p) => p.name).join(', ')}',
                      style: const TextStyle(color: coral))),
            const SizedBox(height: 7),
            Text('Tap a player to edit · Session draft only', textAlign: TextAlign.center,
                style: ui.type(12, ui.muted, 600))
          ]
        ]));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      resizeToAvoidBottomInset: true,
      body: SafeArea(
          child: Center(
              child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: LayoutBuilder(builder: (context, c) {
                    final compact = c.maxHeight < 530;
                    return Column(children: [
                      if (!compact)
                        header()
                      else
                        Material(
                            color: navy,
                            child: ListTile(
                                dense: true,
                                title: Text(
                                    'SYNTHETIC · ${s.selected.length}/15 · ${credits(s.balance)} left · $countdown',
                                    style: const TextStyle(color: mint)),
                                trailing: PopupMenuButton<int>(
                                    tooltip: 'Competition',
                                    icon: const Icon(Icons.expand_more,
                                        color: Colors.white),
                                    onSelected: (i) {
                                      FocusScope.of(context).unfocus();
                                      setState(() {
                                        league = i;
                                        picking = false;
                                        filter = 'All';
                                        query = '';
                                        search.clear();
                                        sorting = 'Position';
                                      });
                                    },
                                    itemBuilder: (_) => [
                                          for (int i = 0;
                                              i < competitions.length;
                                              i++)
                                            PopupMenuItem(
                                                value: i,
                                                child: Text(competitions[i]))
                                        ]))),
                      Expanded(child: body()),
                      if (scene == Scenario.ready &&
                          MediaQuery.viewInsetsOf(context).bottom == 0)
                        Padding(
                            padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
                            child: SizedBox(
                                width: double.infinity,
                                child: FilledButton(
                                    style: FilledButton.styleFrom(
                                        backgroundColor: mint,
                                        foregroundColor: navy,
                                        minimumSize: const Size.fromHeight(48)),
                                    onPressed: locked || s.issue != null
                                        ? null
                                        : review,
                                    child: Text(locked
                                        ? 'Deadline passed · Locked'
                                        : s.issue ?? 'Review changes'))))
                    ]);
                  })))));
}
