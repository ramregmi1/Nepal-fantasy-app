import 'package:flutter/material.dart';
import 'api.dart';
import 'design.dart';
import 'squad_builder_page.dart';
import 'squad_contract.dart';
import 'stadium.dart';

class TeamHub extends StatefulWidget {
  const TeamHub({super.key, required this.api, required this.seasonId, required this.onExpired});
  final FantasyApi api;
  final int seasonId;
  final VoidCallback onExpired;
  @override
  State<TeamHub> createState() => _TeamHubState();
}

class _TeamHubState extends State<TeamHub> {
  SavedSquad? saved;
  bool loading = true;
  String? error;
  @override
  void initState() { super.initState(); refresh(); }
  Future<void> refresh() async {
    final revision = widget.api.sessionRevision;
    setState(() { loading = true; error = null; saved = null; });
    try {
      final result = await widget.api.restoreSquad(widget.seasonId);
      if (mounted && revision == widget.api.sessionRevision) setState(() => saved = result);
    } on ApiFailure catch (e) {
      if (!mounted || revision != widget.api.sessionRevision) return;
      if (e.unauthorized) { widget.onExpired(); return; }
      setState(() => error = e.message);
    } catch (_) {
      if (mounted && revision == widget.api.sessionRevision) setState(() => error = 'Could not restore your team.');
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }
  Future<void> open(bool market) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => SquadBuilderPage(
      api: widget.api, seasonId: widget.seasonId, onExpired: widget.onExpired, initialMarket: market)));
    if (mounted && widget.api.token != null) await refresh();
  }
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    const SizedBox(height: 14),
    Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xff15373d), surface]), borderRadius: BorderRadius.circular(20), border: Border.all(color: line)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('Your fantasy squad', style: type(23))),
          const Icon(Icons.sports_soccer, color: mint, size: 29),
        ]),
        const SizedBox(height: 10),
        if (loading) const LinearProgressIndicator()
        else if (error != null) ...[
          Text(error!, style: type(14, rose)),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: refresh, child: const Text('Retry team check')),
        ] else ...[
          Text(saved == null ? 'Build your 15-player squad with 100 virtual credits.' :
            '${saved!.players.length}/15 players · ${(saved!.remainingHalfCredits / 2).toStringAsFixed(1)} credits left', style: type(14, muted)),
          const SizedBox(height: 12),
          ClipRRect(borderRadius: radius, child: const SizedBox(height: 110, width: double.infinity,
            child: CustomPaint(painter: Stadium()))),
          const SizedBox(height: 12),
          if (saved != null) Text(saved!.locked ? 'Saved gameweek · Locked' : 'Saved gameweek ${saved!.selection.gameweekId}', style: type(13, mint)),
          FilledButton.icon(onPressed: () => open(false), icon: const Icon(Icons.sports_soccer),
            label: Text(saved == null ? 'Create Team' : 'View My Team')),
          const SizedBox(height: 6),
          OutlinedButton.icon(onPressed: saved == null ? null : () => open(true),
            icon: const Icon(Icons.swap_horiz), label: const Text('Transfers')),
        ]
      ])),
    const SizedBox(height: 12),
    Text('Fantasy centre', style: type(19)),
    const SizedBox(height: 8),
    ListTile(shape: const RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: line)), tileColor: surface, leading: const Icon(Icons.analytics_outlined, color: mint),
      title: const Text('Points & rankings'), subtitle: const Text('Scoring status'), trailing: const Icon(Icons.chevron_right),
      onTap: () => showFantasyInfo(context, points: true)),
    const SizedBox(height: 8),
    ListTile(shape: const RoundedRectangleBorder(borderRadius: radius, side: BorderSide(color: line)), tileColor: surface, leading: const Icon(Icons.rule, color: mint),
      title: const Text('Game rules'), trailing: const Icon(Icons.chevron_right),
      onTap: () => showFantasyInfo(context, points: false)),
  ]);
}

void showFantasyInfo(BuildContext context, {required bool points}) {
  Navigator.of(context).push(MaterialPageRoute(builder: (_) => Scaffold(
    appBar: AppBar(title: Text(points ? 'Points & rankings' : 'Game rules')),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
      if (points) ...[
        Container(padding: const EdgeInsets.all(22), decoration: BoxDecoration(color: surface, border: Border.all(color: line), borderRadius: BorderRadius.circular(20)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Icon(Icons.analytics_outlined, color: mint, size: 48),
            const SizedBox(height: 16),
            Text('Points are not published yet', style: type(24), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            Text('Verified gameweek points and league rankings will appear when the server publishes them. No scores or ranks are estimated.', style: type(14, muted, 600), textAlign: TextAlign.center),
            const SizedBox(height: 18),
            OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Back to fantasy centre')),
          ])),
      ] else ...[
        Text('15-player squad', style: type(23)),
        Text('2 GK · 5 DEF · 5 MID · 3 FWD', style: type(15, muted)),
        const SizedBox(height: 16),
        Text('100 virtual credits', style: type(23)),
        Text('11 starters plus four reserves. Captain doubles points; vice-captain takes over if the captain records no playing time.', style: type(15, muted)),
        const SizedBox(height: 16),
        Text('Deadlines and transfers', style: type(23)),
        Text('The server controls the deadline, free allowance and any points deduction. Review before submitting. No real money.', style: type(15, muted)),
      ],
    ])),
  )));
}
