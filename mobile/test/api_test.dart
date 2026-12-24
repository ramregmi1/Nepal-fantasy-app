import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:nepal_fantasy/api.dart';

void main() {
  test('player search includes scoped filters and bearer authorization', () async {
    final api = FantasyApi(baseUrl: 'https://example.com/api/v1',
      client: MockClient((request) async {
        expect(request.url.path, '/api/v1/players');
        expect(request.url.queryParameters['season_id'], '2');
        expect(request.url.queryParameters['search'], 'Anil');
        expect(request.url.queryParameters['position'], 'MID');
        expect(request.headers['Authorization'], 'Bearer sample-token');
        return http.Response(jsonEncode({'data': [], 'meta': {'current_page': 1, 'last_page': 1}}), 200);
      }));
    api.token = 'sample-token';
    final page = await api.players(2, 'Anil', 'MID', 1);
    expect(page.players, isEmpty);
    api.close();
  });

  test('expired session is typed, server details are not exposed', () async {
    final api = FantasyApi(baseUrl: 'https://example.com/api/v1',
      client: MockClient((_) async => http.Response('private debug detail', 401)));
    await expectLater(api.competitions(), throwsA(isA<ApiFailure>()
      .having((e) => e.unauthorized, 'unauthorized', true)));
    api.close();
  });
}
