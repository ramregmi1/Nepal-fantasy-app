import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:nepal_fantasy/design.dart';
import 'package:nepal_fantasy/team_hub.dart';
import 'squad_contract_test.dart' as f;

void main() {
  testWidgets('Team hub offers create only when server returns no saved squad', (t) async {
    final api = f.apiFor((r) async {
      expect(r.method, 'GET');
      return f.data(null);
    });
    addTearDown(api.close);
    await t.pumpWidget(MaterialApp(theme: fantasyTheme, home: Scaffold(body: TeamHub(api: api, seasonId: f.season, onExpired: () {}))));
    await t.pumpAndSettle();
    expect(find.text('Create Team'), findsOneWidget);
    expect(t.widget<OutlinedButton>(find.ancestor(of: find.text('Transfers'), matching: find.byWidgetPredicate((w) => w is OutlinedButton))).onPressed, isNull);
  });
  testWidgets('Saved team and points status are not fabricated', (t) async {
    final api = f.apiFor((r) async => f.data(f.snapshot(f.selection())));
    addTearDown(api.close);
    await t.pumpWidget(MaterialApp(theme: fantasyTheme, home: Scaffold(body: TeamHub(api: api, seasonId: f.season, onExpired: () {}))));
    await t.pumpAndSettle();
    expect(find.text('View My Team'), findsOneWidget);
    expect(find.text('15/15 players · 10.0 credits left'), findsOneWidget);
    await t.tap(find.text('Points & rankings'));
    await t.pumpAndSettle();
    expect(find.text('Points are not published yet'), findsOneWidget);
  });
  testWidgets('Unavailable backend does not offer writes', (t) async {
    final api = f.apiFor((r) async {
      expect(r.method, 'GET');
      return http.Response('disabled', 503);
    });
    addTearDown(api.close);
    await t.pumpWidget(MaterialApp(theme: fantasyTheme, home: Scaffold(body: TeamHub(api: api, seasonId: f.season, onExpired: () {}))));
    await t.pumpAndSettle();
    expect(find.text('Squad saving is not available yet.'), findsOneWidget);
    expect(find.text('Create Team'), findsNothing);
    expect(find.text('Retry team check'), findsOneWidget);
  });
}
