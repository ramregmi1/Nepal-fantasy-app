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
  String filter = 'All', query = '';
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
      padding: const EdgeInsets.fromLTRB(16, 8, 12, 12),
      child: Column(children: [
        Row(children: [
          const Expanded(child: ui.Brand()),
          const SizedBox(width: 6),
          Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(color: ui.crimson.withAlpha(38),
                  borderRadius: BorderRadius.circular(6)),
              child: Text('DEMO', style: ui.type(10, Colors.white, 800))),
          PopupMenuButton<Scenario>(
              tooltip: 'Demo states',
              icon: const Icon(Icons.more_vert, color: Colors.white),
              onSelected: (v) => setState(() => scene = v),
              itemBuilder: (_) => [
                    for (final v in Scenario.values)
                      PopupMenuItem(value: v, child: Text(v.name))
                  ])
        ]),
        Row(children: [
          Expanded(
              child: DropdownButtonHideUnderline(
                  child: DropdownButton<int>(
                      isExpanded: true,
                      value: league,
                      dropdownColor: navy,
                      iconEnabledColor: mint,
                      style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 20,
                          color: Colors.white,
                          fontWeight: FontWeight.w700),
                      items: [
                        for (int i = 0; i < competitions.length; i++)
                          DropdownMenuItem(
                              value: i,
                              child: Text(competitions[i],
                                  overflow: TextOverflow.ellipsis))
                      ],
                      onChanged: (i) => setState(() {
                            league = i!;
                            scene = Scenario.ready;
                            picking = false;
                            query = '';
                            search.clear();
                            filter = 'All';
                          })))),
          const SizedBox(width: 12),
          Text(locked ? 'LOCKED' : countdown,
              style: TextStyle(
                  color: locked ? coral : mint, fontWeight: FontWeight.bold))
        ]),
        Align(
            alignment: Alignment.centerLeft,
            child: Text(
                'GW ${s.initial ? 1 : 2}   /   Deadline ${npt(s.deadline)}',
                style:
                    const TextStyle(color: ui.muted, fontSize: 12))),
        Align(alignment: Alignment.centerLeft,
            child: Text('SYNTHETIC · NOTHING SAVED',
                style: ui.type(10, coral, 800))),
        if (scene == Scenario.ready) ...[
          const SizedBox(height: 14),
          Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: ui.surface,
                  border: Border.all(color: ui.line), borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                metric('Squad', '${s.selected.length}/15'),
                metric('Credits left', credits(s.balance), s.balance < 0),
                metric('Free moves', s.initial ? 'Unlimited' : '${s.free}'),
                metric('Points hit', '${s.deductions + s.cost}', s.cost > 0)
              ]))
        ]
      ]));
  Widget metric(String label, String value, [bool warn = false]) => Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FittedBox(
            child: Text(value,
                style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: warn ? coral : Colors.white))),
        Text(label,
            style: const TextStyle(fontSize: 11, color: ui.muted))
      ]));
  Widget picker() {
    final visible = s.roster
        .where((p) =>
            (filter == 'All' || p.role == filter) &&
            '${p.name} ${teams[p.club]}'
                .toLowerCase()
                .contains(query.trim().toLowerCase()))
        .toList();
    return Column(children: [
      TextField(
          controller: search,
          onChanged: (v) => setState(() => query = v),
          decoration: InputDecoration(
              hintText: 'Search player or club',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: ui.panel,
              suffixIcon: query.isEmpty ? null : IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: () { search.clear(); setState(() => query = ''); }),
              border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: const BorderSide(color: ui.line)))),
      Wrap(spacing: 4, children: [
        for (final r in ['All', ...quota.keys])
          ChoiceChip(
              showCheckmark: false,
              labelPadding: const EdgeInsets.symmetric(horizontal: 3),
              label: Text(r, style: const TextStyle(fontSize: 12)),
              selected: filter == r,
              onSelected: (_) => setState(() => filter = r))
      ]),
      if (visible.isEmpty)
        const Padding(
            padding: EdgeInsets.all(24),
            child: Text('No players match your search.')),
      for (final p in visible)
        Card(
            color: ui.surface,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: s.selected.contains(p) ? ui.mint : ui.line)),
            elevation: 0,
            margin: const EdgeInsets.only(bottom: 6),
            child: ListTile(
                key: ValueKey('pick-${p.name}'),
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                leading: Shirt(p),
                title: Text('${p.name}${p.injured ? ' · Injured' : ''}',
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: p.injured ? coral : Colors.white)),
                subtitle: Text('${p.role} · ${teams[p.club]}',
                    style: const TextStyle(fontSize: 12)),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(credits(p.units)),
                  const SizedBox(width: 6),
                  Icon(
                      s.selected.contains(p)
                          ? Icons.check_circle
                          : Icons.add_circle_outline,
                      color: s.selected.contains(p) ? mint : ui.muted)
                ]),
                onTap: locked
                    ? null
                    : () => update(() {
                          if (!s.selected.contains(p) &&
                              s.group(p.role).length >= quota[p.role]!) {
                            note('Remove a ${p.role} first.');
                            return;
                          }
                          s.toggle(p);
                        })))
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
                  selectedBackgroundColor: mint,
                  selectedForegroundColor: navy,
                  foregroundColor: Colors.white,
                  backgroundColor: ui.surface,
                  side: const BorderSide(color: ui.line)),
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
                      border: Border.all(color: s.group(r).length == quota[r] ? mint : ui.line),
                      borderRadius: BorderRadius.circular(8), color: ui.surface),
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
                  selectedBackgroundColor: mint,
                  selectedForegroundColor: navy,
                  foregroundColor: Colors.white,
                  backgroundColor: ui.surface,
                  side: const BorderSide(color: ui.line)),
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
            const Text(
                'Tap a player to change roles, swap or reorder substitutes.',
                style: TextStyle(fontSize: 12))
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
