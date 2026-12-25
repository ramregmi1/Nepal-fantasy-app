import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nepal_fantasy/draft/mock_squad.dart';
import 'package:nepal_fantasy/phase4_premium_preview.dart';

void main() {
  final start = DateTime.utc(2026, 12, 25, 5);
  test('all formations preserve quotas and ordered reserves', () {
    final s = MockSquad(0, start);
    for (final shape in formations) {
      s.shape(shape);
      expect(s.starters.length, 11);
      expect(s.bench.length, 4);
      expect(s.bench.first.role, 'GK');
      expect({...s.starters, ...s.bench}.length, 15);
      expect(['DEF', 'MID', 'FWD'].map((r) => s.line(r).length).join(), shape);
    }
    final player = s.bench.last;
    s.reorder(player, -1);
    expect(s.bench[2], player);
    final gk = s.bench.first;
    s.promote(gk, s.starters.first);
    expect(s.starters.first, gk);
  });
  test('selection has distinct leaders and validates injury eligibility', () {
    final s = MockSquad(0, start);
    expect(s.selected.any((p) => p.injured), isTrue);
    final before = s.captain;
    s.lead(s.vice!, true);
    expect(s.vice, before);
    s.lead(s.bench.first, true);
    expect(s.captain, isNot(s.bench.first));
    s.toggle(s.captain!);
    expect(s.captain, isNull);
    s.toggle(s.roster[31]);
    expect(s.selected.length, 14);
    s.toggle(s.roster[21]);
    expect(s.issue, contains('captain'));
  });
  test('free balance, deduction, carry and no second charge', () {
    for (final carry in [0, 1]) {
      final s = MockSquad(0, start, carry: carry);
      for (final i in [4, 5, 6]) {
        s.toggle(s.roster[i]);
        s.toggle(s.roster[i + 5]);
      }
      expect(s.outgoing.length, 3);
      expect(s.cost, carry == 0 ? 4 : 0);
      expect(s.confirmMock(start), isTrue);
      expect(s.free, 0);
      expect(s.confirmMock(start), isTrue);
      expect(s.deductions, carry == 0 ? 4 : 0);
    }
  });
  test('initial selection enforces quotas and over-budget checks', () {
    final s = MockSquad(1, start);
    final ordered = s.roster.toList()
      ..sort((a, b) => b.units.compareTo(a.units));
    for (final p in ordered) {
      s.toggle(p);
    }
    expect(s.selected.length, 15);
    expect(s.balance, isNegative);
    expect(s.issue, contains('Over budget'));
    expect(s.confirmMock(start), isFalse);
    expect(s.cost, 0);
  });
  test('cutoff is exact and cannot reopen on clock rollback', () {
    final s = MockSquad(0, start);
    expect(npt(start), '25/12 · 10:45 NPT');
    expect(s.locked(s.deadline.subtract(const Duration(milliseconds: 1))),
        isFalse);
    expect(s.confirmMock(s.deadline), isFalse);
    expect(s.locked(start), isTrue);
    s.toggle(s.selected.first);
    expect(s.selected.length, 15);
  });
  test(
      'accepts exactly 100 credits, rejects half over and foreign registrations',
      () {
    final s = MockSquad(1, start);
    for (final id in [2, 3, 4, 5, 6, 7, 8, 16, 17, 18, 19, 20, 28, 29, 30]) {
      s.toggle(s.roster[id]);
    }
    s.lead(s.starters.first, true);
    s.lead(s.starters.last, false);
    s.toggle(mockPlayers(2).first);
    expect(s.selected.length, 15);
    // Exchange two cheaper players for higher-priced alternatives.
    for (final pair in [
      [5, 9],
      [6, 12]
    ]) {
      s.toggle(s.roster[pair.first]);
      s.toggle(s.roster[pair.last]);
    }
    expect(s.balance, 0);
    expect(s.issue, isNull);
    s.toggle(s.roster[12]);
    s.toggle(s.roster[13]);
    expect(s.balance, -1);
    expect(s.confirmMock(start), isFalse);
  });
  Future<void> open(WidgetTester t, Size size) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(DraftApp(now: () => start));
    await t.pumpAndSettle();
  }

  for (final size in [
    const Size(320, 568),
    const Size(390, 844),
    const Size(800, 360),
    const Size(768, 1024)
  ]) {
    testWidgets('responsive pitch and picker $size', (t) async {
      await open(t, size);
      expect(find.text('Starting XI'), findsOneWidget);
      await t.tap(find.text('Players'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Kiran');
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('pick-Kiran')), findsOneWidget);
      await t.tap(find.text('DEF'));
      await t.pumpAndSettle();
      expect(find.textContaining('No players match'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  }
  testWidgets(
      'a replacement can be reviewed and cancelled without consuming a free move',
      (t) async {
    await open(t, const Size(412, 915));
    await t.tap(find.text('Players'));
    await t.pumpAndSettle();
    for (final player in ['Kiran', 'Nima']) {
      await t.tap(find.byKey(ValueKey('pick-$player')));
      await t.pumpAndSettle();
    }
    await t.tap(find.text('Review changes'));
    await t.pumpAndSettle();
    expect(find.text('Kiran to Nima'), findsOneWidget);
    expect(find.text('1 transfer · 2 free available'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    await t.tap(find.text('Review changes'));
    await t.pumpAndSettle();
    expect(find.text('1 transfer · 2 free available'), findsOneWidget);
    await t.tap(find.text('Confirm mock'));
    await t.pumpAndSettle();
    await t.tap(find.text('Review changes'));
    await t.pumpAndSettle();
    expect(find.text('0 transfers · 1 free available'), findsOneWidget);
  });
  testWidgets('an open confirmation cannot cross the deadline', (t) async {
    var now = start;
    await t.pumpWidget(DraftApp(now: () => now));
    await t.pumpAndSettle();
    await t.tap(find.text('Review changes'));
    await t.pumpAndSettle();
    now = start.add(const Duration(hours: 5, minutes: 30));
    await t.tap(find.text('Confirm mock'));
    await t.pumpAndSettle();
    expect(find.text('Deadline passed · Locked'), findsOneWidget);
    expect(find.text('Editing is closed.'), findsOneWidget);
  });
  testWidgets('preview does not claim a server save', (t) async {
    await open(t, const Size(400, 900));
    await t.tap(find.text('Review changes'));
    await t.pumpAndSettle();
    expect(find.textContaining('Nothing is sent or saved'), findsOneWidget);
    await t.tap(find.text('Confirm mock'));
    await t.pumpAndSettle();
    expect(find.textContaining('nothing saved'), findsOneWidget);
  });
  testWidgets('competition switch supports blank and locked scenarios',
      (t) async {
    await open(t, const Size(400, 900));
    await t.tap(find.text('Himal League').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Valley Cup').last);
    await t.pumpAndSettle();
    expect(find.text('0/15'), findsOneWidget);
    await t.tap(find.text('Valley Cup').last);
    await t.pumpAndSettle();
    await t.tap(find.text('Monsoon Shield').last);
    await t.pumpAndSettle();
    expect(find.text('Deadline passed · Locked'), findsOneWidget);
  });
  testWidgets('simulated data and session states can recover', (t) async {
    await open(t, const Size(400, 900));
    for (final scene in Scenario.values.skip(1)) {
      await t.tap(find.byTooltip('Demo states'));
      await t.pumpAndSettle();
      await t.tap(find.text(scene.name).last);
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(find.text('Return to demo'), findsOneWidget);
      await t.tap(find.text('Return to demo'));
      await t.pumpAndSettle();
    }
  });

  testWidgets('premium list and pitch share the same captain selection',
      (t) async {
    await open(t, const Size(412, 915));
    await t.tap(find.text('List'));
    await t.pumpAndSettle();
    final keeper = find.byKey(const ValueKey('list-Kiran'));
    if (keeper.hitTestable().evaluate().isEmpty) {
      await t.ensureVisible(keeper);
      await t.pumpAndSettle();
    }
    await t.tap(keeper);
    await t.pumpAndSettle();
    await t.tap(find.text('Make captain'));
    await t.pumpAndSettle();
    expect(find.text('C'), findsOneWidget);
    final pitch = find.text('Pitch');
    if (pitch.hitTestable().evaluate().isEmpty) {
      await t.ensureVisible(pitch);
      await t.pumpAndSettle();
    }
    await t.tap(pitch);
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('edit-Kiran')), findsOneWidget);
    expect(find.text('C'), findsOneWidget);
  });
  testWidgets('player search can be cleared without dropping selected players',
      (t) async {
    await open(t, const Size(390, 844));
    await t.tap(find.text('Players'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Nobody');
    await t.pumpAndSettle();
    expect(find.textContaining('No players match'), findsOneWidget);
    await t.tap(find.byTooltip('Clear search'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('pick-Kiran')), findsOneWidget);
    expect(find.text('15/15'), findsOneWidget);
  });
  testWidgets('market sorts by price without changing the draft', (t) async {
    await open(t, const Size(412, 915));
    await t.tap(find.text('Players'));
    await t.pumpAndSettle();
    await t.tap(find.text('GK'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Sort players'));
    await t.pumpAndSettle();
    await t.tap(find.text('Price: high to low'));
    await t.pumpAndSettle();
    expect(t.getTopLeft(find.byKey(const ValueKey('pick-Dawa'))).dy,
        lessThan(t.getTopLeft(find.byKey(const ValueKey('pick-Kiran'))).dy));
    expect(find.text('15/15'), findsOneWidget);
    expect(find.text('4 players'), findsOneWidget);
  });
}
