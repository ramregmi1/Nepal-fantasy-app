import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiFailure implements Exception {
  const ApiFailure(this.status, this.message);
  final int status;
  final String message;
  bool get unauthorized => status == 401;
}

class FantasyApi {
  FantasyApi(
      {required String baseUrl,
      http.Client? client,
      Duration requestTimeout = const Duration(seconds: 15)})
      : _baseUrl = baseUrl.replaceFirst(RegExp(r'/+$'), ''),
        _client = client ?? http.Client(),
        _ownReads = client == null,
        _requestTimeout = requestTimeout {
    final uri = Uri.parse(_baseUrl);
    if (!uri.path.endsWith('/api/v1') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        !(uri.scheme == 'https' ||
            (kDebugMode &&
                uri.scheme == 'http' &&
                ['localhost', '127.0.0.1', '10.0.2.2'].contains(uri.host)))) {
      throw ArgumentError(
          'Configure an HTTPS API URL (debug localhost is allowed).');
    }
  }

  final String _baseUrl;
  final http.Client _client;
  final bool _ownReads;
  final _reads = <http.Client>{};
  final Duration _requestTimeout;
  bool _exchangePending = false;
  String? token;

  Future<Map<String, dynamic>> _request(String method, String path,
      {Map<String, String>? query,
      Map<String, dynamic>? body,
      bool enforceTimeout = true}) async {
    final session = token;
    Future<http.Response> send() async {
      if (_closed) throw const ApiFailure(0, "Session closed.");
      final request = http.Request(
          method, Uri.parse('$_baseUrl/$path').replace(queryParameters: query))
        ..headers['Accept'] = 'application/json'
        ..followRedirects = false;
      if (session != null) request.headers['Authorization'] = 'Bearer $session';
      if (body != null) {
        request.headers['Content-Type'] = 'application/json';
        request.body = jsonEncode(body);
      }
      // Android's IOClient.close force-closes its connections. Give each
      // production read its own client so timeout cannot cancel a sibling.
      final isolated = method == 'GET' && _ownReads;
      final transport = isolated ? http.Client() : _client;
      if (isolated) _reads.add(transport);
      try {
        final pending = transport.send(request).then(http.Response.fromStream);
        return await (enforceTimeout
            ? pending.timeout(_requestTimeout)
            : pending);
      } finally {
        if (isolated && _reads.remove(transport)) transport.close();
      }
    }

    // Retry one transient read only. Never replay a write or switch sessions.
    Future<http.Response> read() async {
      try {
        final first = await send();
        if (!const {502, 503, 504}.contains(first.statusCode) ||
            first.headers.containsKey('retry-after')) {
          return first;
        }
      } on TimeoutException {
        // The first response is discarded even if it arrives late.
      } on http.ClientException {
        // A short connection interruption can recover on a fresh request.
      }
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (session != token || _closed) {
        throw const ApiFailure(0, 'Session changed. Please refresh.');
      }
      return send();
    }

    try {
      final response = await (method == 'GET' ? read() : send());
      if (response.statusCode == 204 && path == 'auth/logout') return {};
      if (response.statusCode == 404 && kDebugMode) {
        throw const ApiFailure(404,
            'API route not found. Check the /api/v1 URL and Laravel routes.');
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        // Never display raw server/debug responses, credentials or stack traces.
        final code = response.statusCode;
        throw ApiFailure(
            code,
            switch (code) {
              401 => 'Your session has expired. Sign in again.',
              409 => 'Account conflict. Contact support or try again.',
              422 => 'Some information is invalid. Check your selection.',
              429 => 'Too many requests. Wait a moment and retry.',
              503 when path == 'auth/google' =>
                'Sign-in service unavailable. Retry later or ask the backend team to check mobile OAuth.',
              503 => 'This service is temporarily unavailable.',
              _ => 'Something went wrong. Please retry.',
            });
      }
      final result = jsonDecode(utf8.decode(response.bodyBytes));
      if (result is! Map<String, dynamic>) {
        throw const ApiFailure(0, 'Unexpected server response.');
      }
      return result;
    } on TimeoutException {
      throw const ApiFailure(
          0, 'The request timed out. Check your connection and try again.');
    } on FormatException {
      throw const ApiFailure(0, 'Unexpected server response.');
    } on ApiFailure {
      rethrow;
    } catch (_) {
      if (kDebugMode && Uri.parse(_baseUrl).host == '10.0.2.2') {
        throw const ApiFailure(0,
            'Cannot reach Laravel. Check port 8000 on the emulator host and retry.');
      }
      throw const ApiFailure(
          0, 'Unable to connect. Check your internet and retry.');
    }
  }

  Future<String> signIn(String idToken, String installationId,
      {required int attempt,
      required String nonce,
      VoidCallback? onSlow}) async {
    if (_exchangePending) {
      throw const ApiFailure(0, 'A sign-in is already in progress.');
    }
    _exchangePending = true;
    final result = Completer<String>();
    var retried = false;
    var failures = 0;
    final body = {
      'id_token': idToken,
      'installation_id': installationId,
      'login_attempt': attempt,
      'login_nonce': nonce,
    };

    // Both requests carry the same attempt. The server replays the same token
    // instead of rotating it, and rejects older attempts after a newer login.
    Future<void> exchange() async {
      try {
        final data = await _request('POST', 'auth/google',
            body: body, enforceTimeout: false);
        final value = data['access_token'];
        if (value is! String || value.isEmpty) {
          throw const ApiFailure(0, 'The server did not return a session.');
        }
        if (!result.isCompleted) result.complete(value);
      } on ApiFailure catch (e) {
        failures++;
        if (!result.isCompleted && (!retried || failures >= 2)) {
          result.completeError(e);
        }
      }
    }

    final slow = Timer(_requestTimeout, () {
      if (result.isCompleted) return;
      retried = true;
      onSlow?.call();
      unawaited(exchange());
    });
    final hard =
        Timer(Duration(milliseconds: _requestTimeout.inMilliseconds * 4), () {
      if (!result.isCompleted) {
        result.completeError(const ApiFailure(
            0, 'The sign-in request timed out. Check connectivity and retry.'));
      }
    });
    unawaited(exchange());
    try {
      return await result.future;
    } finally {
      slow.cancel();
      hard.cancel();
      _exchangePending = false;
    }
  }

  Future<void> logout() async {
    await _request('POST', 'auth/logout');
  }

  Future<List<Map<String, dynamic>>> competitions() async {
    final result = await _request('GET', 'competitions');
    return (result['data'] as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>?> currentGameweek(int seasonId) async {
    final result = await _request('GET', 'gameweeks/current',
        query: {'season_id': '$seasonId'});
    return result['data'] as Map<String, dynamic>?;
  }

  Future<PlayerPage> players(
      int seasonId, String search, String? position, int page) async {
    final result = await _request('GET', 'players', query: {
      'season_id': '$seasonId',
      'search': search,
      if (position != null) 'position': position,
      'page': '$page',
      'per_page': '25',
    });
    final meta = result['meta'] as Map<String, dynamic>;
    return PlayerPage((result['data'] as List).cast<Map<String, dynamic>>(),
        meta['current_page'] as int, meta['last_page'] as int);
  }

  bool _closed = false;
  void close() {
    _closed = true;
    for (final read in _reads) {
      read.close();
    }
    _reads.clear();
    _client.close();
  }
}

class PlayerPage {
  const PlayerPage(this.players, this.page, this.lastPage);
  final List<Map<String, dynamic>> players;
  final int page;
  final int lastPage;
}
