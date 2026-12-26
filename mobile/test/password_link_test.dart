import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nepal_fantasy/api.dart';
import 'package:nepal_fantasy/password_link.dart';

void main() {
  testWidgets('Google user adds password only after email code', (tester) async {
    final calls = <String>[];
    final api = FantasyApi(baseUrl: 'http://10.0.2.2:8002/api/v1',
      client: MockClient((request) async {
        calls.add(request.url.path);
        expect(request.headers['Authorization'], 'Bearer synthetic-token');
        if (request.url.path.endsWith('/link-password')) {
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['password'], 'synthetic-password');
          return http.Response('{"challenge_id":"synthetic-challenge"}', 202,
            headers: {'content-type': 'application/json'});
        }
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['challenge_id'], 'synthetic-challenge');
        expect(body['code'], '12345678');
        return http.Response('{"message":"Completed"}', 200,
          headers: {'content-type': 'application/json'});
      }));
    api.token = 'synthetic-token';
    addTearDown(api.close);
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) =>
      TextButton(onPressed: () => showDialog<bool>(context: context,
        builder: (_) => PasswordLinkDialog(api: api)), child: const Text('Open')))));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'New password (12+ characters)'), 'synthetic-password');
    await tester.enterText(find.widgetWithText(TextField, 'Confirm password'), 'synthetic-password');
    await tester.tap(find.text('Send code'));
    await tester.pumpAndSettle();
    expect(find.text('Verify your email'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Email code'), '12345678');
    await tester.tap(find.text('Verify'));
    await tester.pumpAndSettle();
    expect(calls, ['/api/v1/auth/link-password', '/api/v1/auth/confirm-password-link']);
    expect(find.text('Verify your email'), findsNothing);
  });
}
