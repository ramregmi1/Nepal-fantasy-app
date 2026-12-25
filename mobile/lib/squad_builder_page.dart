import 'dart:async';
import 'package:flutter/material.dart';
import 'api.dart';
import 'draft/pitch.dart' show PitchLines;
import 'squad_editor.dart';
import 'squad_session.dart';

String _credits(int units) => (units / 2).toStringAsFixed(1);
String _nepal(DateTime date) {
  final iso = date.toUtc().add(const Duration(hours: 5, minutes: 45)).toIso8601String();
  return '${iso.substring(0, 10)} · ${iso.substring(11, 16)} NPT';
}

/// Authenticated, opt-in debug preview. The server still enforces its test gate.
class SquadBuilderPage extends StatefulWidget {
  const SquadBuilderPage({super.key, required this.api, required this.seasonId,
    required this.onExpired, this.now});
  final FantasyApi api;
  final int seasonId;
  final VoidCallback onExpired;
  final DateTime Function()? now;

  @override
  State<SquadBuilderPage> createState() => _SquadBuilderPageState();
}

class _SquadBuilderPageState extends State<SquadBuilderPage> {
  late final SquadSession session;
  late final Timer timer;
  SquadEditor? editor;
  String? error, notice;
  bool busy = true, picking = false, allowExit = false, expired = false;
  String filter = 'All', query = '';
  final search = TextEditingController();
  DateTime get now => (widget.now ?? DateTime.now)();
  SquadWorkspace? get workspace => session.workspace;
  SquadEditMode get mode => workspace?.modeAt(now) ?? SquadEditMode.locked;
  bool get editable => !busy && !expired && mode != SquadEditMode.locked &&
      !session.requiresRefresh && session.pending == null && editor != null;

  @override
  void initState() {
    super.initState();
    session = SquadSession(widget.api, widget.seasonId, now: () => now);
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    unawaited(load());
  }

  @override
  void dispose() {
    timer.cancel();
    search.dispose();
    super.dispose();
  }

  void report(Object e) {
    if (!mounted) return;
    if (e is ApiFailure && e.unauthorized) {
      setState(() { expired = true; editor = null; error = e.message; busy = false; });
      if (Navigator.of(context).canPop()) Navigator.of(context).pop();
      widget.onExpired();
      return;
    }
    setState(() => error = e is ApiFailure ? e.message : 'Could not complete the squad request. Please refresh.');
  }

  Future<void> load({String? savedMessage}) async {
    if (session.uncertainTransfer) return;
    setState(() { busy = true; error = null; editor = null; notice = savedMessage; });
    try {
      final data = await session.load();
      if (!mounted) return;
      setState(() {
        editor = SquadEditor(data);
        filter = 'All'; query = ''; search.clear(); picking = false;
      });
    } catch (e) {
      report(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void choose(String role) {
    if (!editable) return;
    setState(() { picking = true; filter = role; query = ''; search.clear(); });
  }

  void modify(VoidCallback action) {
    if (!editable) return;
    setState(() { error = null; notice = null; action(); });
  }

  Future<void> edit(int id) async {
    final e = editor!;
    if (!editable) return;
    final starter = e.starters.contains(id);
    final outfield = e.bench.where((p) => e.position(p) != 'GK').toList();
    final swaps = (starter ? e.bench : e.starters).where((other) => e.position(other) == e.position(id));
    final action = await showModalBottomSheet<VoidCallback>(
      context: context, showDragHandle: true, isScrollControlled: true,
      builder: (ctx) {
        Widget option(String title, IconData icon, VoidCallback fn) =>
          ListTile(leading: Icon(icon), title: Text(title), onTap: () => Navigator.pop(ctx, fn));
        return SafeArea(child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(title: Text(e.name(id)), subtitle: Text('${e.position(id)} · ${e.club(id)} · ${_credits(e.units(id))} credits')),
          if (starter) ...[
            option('Make captain', Icons.star, () => e.lead(id, true)),
            option('Make vice-captain', Icons.star_border, () => e.lead(id, false)),
          ],
          for (final swap in swaps)
            option('Swap with ${e.name(swap)}', Icons.swap_vert, () => starter ? e.promote(swap, id) : e.promote(id, swap)),
          if (outfield.indexOf(id) > 0) option('Move up', Icons.arrow_upward, () => e.reorder(id, -1)),
          if (outfield.contains(id) && outfield.indexOf(id) < outfield.length - 1)
            option('Move down', Icons.arrow_downward, () => e.reorder(id, 1)),
          option('Remove player', Icons.person_remove_outlined, () => e.toggle(id)),
        ])));
      },
    );
    if (mounted && action != null) modify(action);
  }

  Future<bool> ask(String title, List<Widget> content, String confirm) async =>
      await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        title: Text(title), content: SingleChildScrollView(child: Column(
          crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: content,
        )), actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(confirm)),
        ],
      )) ?? false;

  Future<void> review() async {
    if (!editable || editor!.issue != null) return;
    final e = editor!;
    final selection = e.selection();
    if (e.captainOnly || mode == SquadEditMode.initial) {
      final onlyCaptain = e.captainOnly;
      final confirm = await ask(onlyCaptain ? 'Review captain choices' : 'Review squad', [
        Text('Captain: ${e.name(selection.captainId)}'),
        Text('Vice-captain: ${e.name(selection.viceCaptainId)}'),
        if (!onlyCaptain) Text('Squad cost: ${_credits(e.cost)} / 100 credits'),
        const Text('Submit to the test API. No save is assumed until the server responds.'),
      ], onlyCaptain ? 'Save captain choices' : 'Save squad');
      if (!mounted || !confirm || !editable) return;
      setState(() { busy = true; error = null; notice = null; });
      try {
        if (onlyCaptain) {
          await session.changeCaptain(selection.captainId, selection.viceCaptainId);
        } else {
          await session.saveInitial(selection);
        }
        if (mounted) await load(savedMessage: 'Server confirmed the save.');
      } catch (err) {
        report(err);
      } finally {
        if (mounted) setState(() => busy = false);
      }
      return;
    }

    setState(() { busy = true; error = null; notice = null; });
    PendingTransfer? pending;
    try {
      pending = await session.reviewTransfer(selection, e.replacements());
    } catch (err) {
      report(err);
    } finally {
      if (mounted) setState(() => busy = false);
    }
    if (!mounted || pending == null) return;
    final review = pending;
    final quote = review.quote;
    final confirm = await ask('Review transfers', [
      for (final pair in review.replacements)
        Text('${e.name(pair.outgoingPlayerId)} → ${e.name(pair.incomingPlayerId)}'),
      Text('Transfers: ${quote.batchCount}'),
      Text('Free transfers remaining: ${quote.freeTransfersRemaining}'),
      Text('Points deduction: ${quote.batchDeduction}', style: const TextStyle(fontWeight: FontWeight.bold)),
      Text('Total gameweek deduction: ${quote.transferDeduction}'),
      Text('Squad cost: ${_credits(quote.costHalfCredits)} credits'),
      const Text('The server calculated this preview. Confirm to submit it once.'),
    ], 'Confirm transfers');
    if (!mounted) return;
    if (!confirm || mode == SquadEditMode.locked) {
      try { session.cancelReview(); } catch (err) { report(err); }
      if (mounted) setState(() { if (confirm) error = 'Deadline passed. Refresh to see the locked squad.'; });
      return;
    }
    await confirmTransfer(review);
  }

  Future<void> confirmTransfer(PendingTransfer pending) async {
    if (busy) return;
    setState(() { busy = true; error = null; notice = null; });
    try {
      await session.confirmTransfer(pending);
      if (mounted) await load(savedMessage: 'Server confirmed the transfer.');
    } catch (err) {
      if (!session.uncertainTransfer && session.pending != null) {
        try { session.cancelReview(); } on ApiFailure { /* Session may have expired. */ }
      }
      report(err);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> abandon() async {
    final yes = await ask('Leave unresolved request?', [
      const Text('The transfer may already have been committed. Leaving discards the in-memory retry key. Reopen the squad and restore its server state before making new changes.'),
    ], 'Leave and restore later');
    if (mounted && yes) {
      setState(() => allowExit = true);
      Navigator.of(context).pop();
    }
  }

  Widget slot(int? id, String role, {bool reserve = false}) {
    final e = editor!;
    final color = reserve ? const Color(0xff13233e) : Colors.white;
    return Expanded(child: TextButton(
      key: id == null ? null : ValueKey('slot-$id'),
      style: TextButton.styleFrom(foregroundColor: color,
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6)),
      onPressed: editable ? () {
        if (id == null) { choose(role); } else { unawaited(edit(id)); }
      } : null,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          Container(width: 36, height: 36,
            decoration: BoxDecoration(
              color: reserve ? const Color(0xffe7edf7) : const Color(0xffe0f4ed),
              borderRadius: BorderRadius.circular(10)),
            child: id == null
              ? const Icon(Icons.add, size: 20, color: Color(0xff13233e))
              : Icon(Icons.checkroom, size: 27,
                  color: e.position(id) == 'GK' ? const Color(0xff94601b) : const Color(0xff135748))),
          if (id != null && (id == e.captain || id == e.vice))
            Positioned(top: -3, right: -6, child: Container(
              padding: const EdgeInsets.all(3), decoration: const BoxDecoration(
                  color: Color(0xffffc65a), shape: BoxShape.circle),
              child: Text(id == e.captain ? 'C' : 'VC',
                  style: const TextStyle(fontSize: 9, color: Colors.black, fontWeight: FontWeight.bold)))),
        ]),
        const SizedBox(height: 3),
        Text(id == null ? role : e.name(id), maxLines: 2, overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.w600)),
        if (id != null && e.injured(id, recorded: mode == SquadEditMode.locked))
          Text('Injured', style: TextStyle(fontSize: 10, color: reserve ? Colors.deepOrange : const Color(0xffffd5b1))),
      ]),
    ));
  }

  Widget pitch() {
    final e = editor!;
    final bench = e.bench;
    final gk = bench.where((id) => e.position(id) == 'GK').firstOrNull;
    final subs = bench.where((id) => e.position(id) != 'GK').toList();
    return Column(children: [
      Row(children: [
        const Expanded(child: Text('Starting XI', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
        DropdownButton<String>(value: e.formation,
            onChanged: editable ? (value) => modify(() => e.shape(value!)) : null,
            items: [for (final shape in squadFormations)
              DropdownMenuItem(value: shape, child: Text(shape.split('').join('–')))]),
      ]),
      Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xff087c71), Color(0xff154b47)], begin: Alignment.topCenter, end: Alignment.bottomCenter), borderRadius: BorderRadius.circular(18)),
        child: CustomPaint(painter: PitchLines(), child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 7),
          child: Column(children: [
            for (final role in positionQuotas.keys)
              Row(children: [
                for (var i = 0; i < e.requiredFor(role); i++) slot(e.line(role).elementAtOrNull(i), role),
              ]),
          ]),
        )),
      ),
      const SizedBox(height: 10),
      Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.all(8), child: Column(children: [
          Row(children: [
            for (final label in const ['Reserve GK', 'Sub 1', 'Sub 2', 'Sub 3'])
              Expanded(child: Center(child: Text(label, style: TextStyle(fontSize: 10)))),
          ]),
          Row(children: [slot(gk, 'GK', reserve: true),
            for (var i = 0; i < 3; i++) slot(subs.elementAtOrNull(i), 'All', reserve: true)]),
        ])),
      const SizedBox(height: 8),
      const Text('Tap a player to assign roles, swap starters or order reserves.', style: TextStyle(fontSize: 12)),
    ]);
  }

  Widget roster() {
    final e = editor!;
    final visible = e.workspace.roster.values.where((p) =>
      (filter == 'All' || p.position == filter) &&
      '${p.name} ${p.club}'.toLowerCase().contains(query.trim().toLowerCase()));
    return Column(children: [
      TextField(controller: search, decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search), hintText: 'Search player or club'),
          onChanged: (value) => setState(() => query = value)),
      Wrap(spacing: 5, children: [
        for (final role in ['All', ...positionQuotas.keys])
          ChoiceChip(label: Text(role), selected: filter == role,
              onSelected: (_) => setState(() => filter = role)),
      ]),
      if (visible.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('No players match your search.')),
      for (final p in visible)
        Card(elevation: 0, child: CheckboxListTile(
          key: ValueKey('select-${p.id}'),
          value: e.selected.contains(p.id), title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w800)),
          secondary: const Icon(Icons.checkroom, color: Color(0xff087c71)),
          subtitle: Text('${p.position} · ${p.club} · ${_credits(p.halfCredits)} credits${p.injured ? ' · Injured' : ''}'),
          onChanged: editable ? (_) {
            var changed = false;
            modify(() => changed = e.toggle(p.id));
            if (!changed) setState(() => error = 'Remove another ${p.position} first.');
          } : null,
        )),
    ]);
  }

  Widget content() {
    final e = editor!;
    final data = e.workspace;
    final saved = data.saved;
    final round = data.currentRound;
    final locked = mode == SquadEditMode.locked;
    final displayDate = locked && saved != null ? saved.deadline : round?.deadline;
    final sameRound = saved != null && saved.selection.gameweekId == round?.id;
    final balance = locked && saved != null ? saved.remainingHalfCredits : e.remaining;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xff13233e), Color(0xff28516b)], begin: Alignment.topLeft, end: Alignment.bottomRight), borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(locked ? 'Locked squad' : round?.name ?? 'Squad', style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.w800, fontSize: 20)),
          if (displayDate != null) Text('Deadline: ${_nepal(displayDate)}', style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 8),
          Text(saved == null ? 'No saved squad yet' : (sameRound || locked)
              ? 'Server gameweek ${saved.selection.gameweekId} · v${saved.selection.expectedVersion}'
              : 'Previous saved squad · changes for next gameweek not saved',
            style: const TextStyle(color: Color(0xffffc65a))),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: Text('${e.selected.length}/15 players', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16))),
            Expanded(child: Text('${_credits(balance)} credits left', textAlign: TextAlign.end, style: TextStyle(color: balance < 0 ? Colors.orangeAccent : Colors.white, fontWeight: FontWeight.w800, fontSize: 16))),
          ]),
          const SizedBox(height: 8),
          ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(
            value: e.selected.length / 15, minHeight: 5,
            backgroundColor: const Color(0x40ffffff), color: const Color(0xffffc65a),
            semanticsLabel: 'Players selected out of fifteen',
          )),
          const SizedBox(height: 8),
          Wrap(spacing: 16, runSpacing: 6, children: [
            if (mode == SquadEditMode.initial) const Text('Unlimited initial changes', style: TextStyle(color: Colors.white70))
            else if (sameRound) Text('${saved.freeTransfersRemaining} free moves · ${saved.transferDeduction} points deducted',
                style: const TextStyle(color: Colors.white70))
            else if (!locked) const Text('Allowance confirmed in server preview', style: TextStyle(color: Colors.white70)),
          ]),
        ]),
      ),
      const SizedBox(height: 10),
      if (locked && saved == null) const Text('No open gameweek or saved selection.'),
      if (saved != null && locked)
        const Text('Historical selection is read-only.'),
      if (data.roster.isEmpty) const Text('No registered players in this season.'),
      SegmentedButton<bool>(showSelectedIcon: false, segments: const [
        ButtonSegment(value: false, label: Text('My squad')),
        ButtonSegment(value: true, label: Text('Players')),
      ], selected: {picking}, onSelectionChanged: (v) => setState(() => picking = v.first)),
      const SizedBox(height: 10),
      Wrap(spacing: 6, runSpacing: 5, children: [
        for (final role in positionQuotas.keys)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: e.group(role).length == positionQuotas[role]
                  ? const Color(0xffd2eee9) : Colors.white,
              border: Border.all(color: const Color(0xffdce2eb)),
              borderRadius: BorderRadius.circular(8)),
            child: Text('$role ${e.group(role).length}/${positionQuotas[role]}',
                style: const TextStyle(color: Color(0xff13233e), fontSize: 12, fontWeight: FontWeight.w700))),
      ]),
      const SizedBox(height: 10),
      if (picking) roster() else pitch(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final e = editor;
    final pending = session.pending;
    final uncertain = session.uncertainTransfer && pending != null;
    return PopScope(canPop: allowExit || (!busy && !uncertain), child: Scaffold(
      appBar: AppBar(title: const Text('My squad · Test API'), actions: [
        IconButton(tooltip: 'Refresh squad', onPressed: busy || uncertain ? null : load,
            icon: const Icon(Icons.refresh)),
      ]),
      body: SafeArea(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 620),
        child: Padding(padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (busy) const LinearProgressIndicator(),
            if (notice != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(notice!, style: const TextStyle(color: Colors.teal))),
            if (error != null) Padding(padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
            if (pending != null && uncertain) ...[
              const Text('Transfer outcome unknown. Retry the exact request to avoid a second charge.'),
              FilledButton(onPressed: busy ? null : () => confirmTransfer(pending), child: const Text('Retry same transfer')),
              TextButton(onPressed: busy ? null : abandon, child: const Text('Leave preview')),
            ] else if (!busy && (e == null || session.requiresRefresh))
              OutlinedButton(onPressed: load, child: const Text('Refresh from server')),
            Expanded(child: ListView(
              key: ValueKey(picking),
              padding: const EdgeInsets.only(bottom: 24),
              children: [if (e != null && workspace != null) content()],
            )),
          ]),
        ),
      ))),
      bottomNavigationBar: e == null || uncertain ? null : SafeArea(child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 8),
        child: FilledButton(
          onPressed: editable && e.issue == null ? review : null,
          child: Text(mode == SquadEditMode.locked ? 'Deadline passed · Locked'
              : session.requiresRefresh ? 'Refresh required'
              : e.issue ?? 'Review changes'),
        ),
      )),
    ));
  }
}
