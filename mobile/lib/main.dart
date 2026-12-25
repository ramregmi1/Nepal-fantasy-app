import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:uuid/uuid.dart';
import 'package:flutter/services.dart';
import 'api.dart';
import 'mobile_config.dart';
import 'squad_builder_page.dart';

const phase4ApiPreview = kDebugMode && bool.fromEnvironment('PHASE4_API_PREVIEW');

const ink = Color(0xff092d2c);
const green = Color(0xff087f65);
const background = Color(0xfff2f6f4);
const tokenKey = 'mobile_token_v1';
const installationKey = 'installation_uuid_v1';
const loginAttemptKey = 'mobile_login_attempt_v1';

// Phase 3 schedules are modern Nepal time (UTC+05:45), regardless of phone zone.
String nepalTime(Object? timestamp) {
  final instant = DateTime.tryParse(timestamp?.toString() ?? '');
  if (instant == null || !instant.isUtc) return 'Time unavailable';
  final local = instant.add(const Duration(hours: 5, minutes: 45));
  final iso = local.toIso8601String();
  return '${iso.substring(0, 10)} · ${iso.substring(11, 16)} NPT';
}

void main() => runApp(const NepalFantasyApp());

class NepalFantasyApp extends StatelessWidget {
  const NepalFantasyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Nepal Fantasy',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: green),
          scaffoldBackgroundColor: background,
          appBarTheme: const AppBarTheme(backgroundColor: background),
          inputDecorationTheme: const InputDecorationTheme(
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.all(Radius.circular(14)),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        home: const SessionGate(),
      );
}

class SessionGate extends StatefulWidget {
  const SessionGate({super.key, this.readStoredToken});
  // Narrow test seam for delayed or failed secure-storage restoration.
  final Future<String?> Function()? readStoredToken;
  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  final storage = const FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true));
  FantasyApi? api;
  GoogleSignIn? google;
  bool booting = true;
  bool busy = false;
  String? message;

  @override
  void initState() {
    super.initState();
    restore();
  }

  Future<void> restore() async {
    setState(() { booting = true; message = null; });
    try {
      final client = api ??= FantasyApi(baseUrl: apiBaseUrl);
      client.token = await (widget.readStoredToken?.call() ?? storage.read(key: tokenKey));
    } on ArgumentError {
      message = 'Check API_BASE_URL and rebuild with a valid API address.';
    } on FormatException {
      message = 'Check API_BASE_URL and rebuild with a valid API address.';
    } catch (_) {
      api?.close();
      api = null;
      message = 'Unable to read secure storage. Please retry.';
    } finally {
      if (mounted) setState(() => booting = false);
    }
  }

  Future<void> signIn() async {
    if (busy || booting || !mounted) return;
    // Claim the sign-in operation before any await, including restore().
    setState(() { busy = true; message = null; });
    try {
      if (api == null) await restore();
      final client = api;
      if (client == null || !mounted || client.token != null) return;
      GoogleSignInAccount? account;
      String? idToken;
      try {
        google ??= createGoogleSignIn();
        account = await google!.signIn();
        if (account == null) return;
        idToken = (await account.authentication).idToken;
      } on FormatException {
        message = 'Set GOOGLE_SERVER_CLIENT_ID to the Mobile Server Web client ID and rebuild.';
        return;
      } on PlatformException catch (e) {
        message = googleFailureMessage(e.code);
        return;
      }
      if (idToken == null || idToken.isEmpty) {
        throw const ApiFailure(0, 'Google did not return an ID token. Check OAuth setup.');
      }
      var installation = await storage.read(key: installationKey);
      if (installation == null) {
        installation = const Uuid().v4();
        await storage.write(key: installationKey, value: installation);
      }
      final savedAttempt = await storage.read(key: loginAttemptKey);
      final previous = savedAttempt == null ? 0 : int.tryParse(savedAttempt);
      if (previous == null || previous < 0 || previous >= 2147483647) {
        throw const ApiFailure(0, 'Unable to read sign-in attempt state. Contact support.');
      }
      final attempt = previous + 1;
      await storage.write(key: loginAttemptKey, value: '$attempt');
      final value = await client.signIn(idToken, installation,
          attempt: attempt, nonce: const Uuid().v4(), onSlow: () {
        if (mounted) setState(() => message = 'Sign-in is taking longer than expected. Retrying safely…');
      });
      message = null;
      client.token = value;
      try {
        await storage.write(key: tokenKey, value: value);
      } catch (_) {
        try { await client.logout(); } catch (_) {}
        client.token = null;
        throw const ApiFailure(0, 'Unable to store your session securely.');
      }
    } on ApiFailure catch (e) {
      message = e.unauthorized ? 'Google sign-in could not be verified.' : e.message;
    } catch (_) {
      message = 'Sign-in failed. Please try again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> endSession({bool expired = false}) async {
    if (busy) return;
    setState(() { busy = true; message = null; });
    try {
      if (!expired) {
        try {
          await api!.logout();
        } on ApiFailure catch (e) {
          if (!e.unauthorized) rethrow;
        }
      }
      // Delete from storage before changing the screen.
      await storage.delete(key: tokenKey);
      api!.token = null;
      try {
        await (google ??= createGoogleSignIn()).signOut();
      } catch (_) {} // Local/API sessions are already revoked.
      if (expired) message = 'Session expired. Please sign in again.';
    } on ApiFailure catch (e) {
      message = 'Could not sign out: ${e.message}';
    } catch (_) {
      message = 'Could not clear secure storage. Try signing out again.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() { api?.close(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    if (booting) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    if (api?.token != null) {
      return BrowsePage(
        api: api!,
        onExpired: () { unawaited(endSession(expired: true)); },
        onLogout: () { unawaited(endSession()); },
        signingOut: busy,
        sessionMessage: message,
      );
    }
    return SignInPage(busy: busy, message: message, onSignIn: signIn);
  }
}

class SignInPage extends StatelessWidget {
  const SignInPage({super.key, required this.busy, required this.onSignIn, this.message});
  final bool busy;
  final VoidCallback onSignIn;
  final String? message;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              padding: const EdgeInsets.all(28),
              decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(28)),
              child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.sports_soccer, color: Color(0xff9ce6bc), size: 62),
                SizedBox(height: 38),
                Text('NEPAL FANTASY', style: TextStyle(color: Color(0xff9ce6bc), fontWeight: FontWeight.w700, letterSpacing: 2)),
                SizedBox(height: 12),
                Text('Your team.\nYour game.', style: TextStyle(color: Colors.white, fontSize: 43, height: 1.06, fontWeight: FontWeight.w800)),
                SizedBox(height: 16),
                Text('Follow Nepali football and explore the players behind every fixture.', style: TextStyle(color: Color(0xffd1e4dd), fontSize: 16, height: 1.5)),
              ]),
            ),
            const SizedBox(height: 28),
            const Text('Welcome to Nepal Fantasy', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: ink)),
            const SizedBox(height: 8),
            const Text('Sign in to browse competitions and players.'),
            if (message != null) ...[
              const SizedBox(height: 16),
              Text(message!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54), backgroundColor: ink),
              onPressed: busy ? null : onSignIn,
              icon: busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.login),
              label: Text(busy ? 'Signing in…' : 'Continue with Google'),
            ),
            const SizedBox(height: 14),
            const Text('Free to play · No payments or wagering', textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
          ]),
        ),
      )),
    ),
  );
}

class BrowsePage extends StatefulWidget {
  const BrowsePage({super.key, required this.api, required this.onExpired,
    required this.onLogout, this.signingOut = false, this.sessionMessage,
    this.showSquadPreview = phase4ApiPreview});
  final FantasyApi api;
  final VoidCallback onExpired;
  final VoidCallback onLogout;
  final bool signingOut;
  final String? sessionMessage;
  final bool showSquadPreview;
  @override
  State<BrowsePage> createState() => _BrowsePageState();
}

class _BrowsePageState extends State<BrowsePage> {
  List<Map<String, dynamic>>? competitions;
  List<Map<String, dynamic>> players = [];
  Map<String, dynamic>? gameweek;
  int? season;
  String? position;
  String? error;
  String? weekError;
  bool loading = true;
  bool loadingPlayers = false;
  bool loadingWeek = false;
  bool showAllFixtures = false;
  int page = 1, lastPage = 1, searchVersion = 0, weekVersion = 0;
  final search = TextEditingController();
  Timer? debounce;

  @override
  void initState() { super.initState(); loadCompetitions(); }
  @override
  void dispose() { debounce?.cancel(); search.dispose(); super.dispose(); }

  void handle(Object e, {bool week = false}) {
    if (e is ApiFailure && e.unauthorized) {
      widget.onExpired();
      return;
    }
    final message = e is ApiFailure ? e.message : 'Unable to load data. Please retry.';
    if (mounted) setState(() { if (week) { weekError = message; } else { error = message; } });
  }

  Future<void> loadCompetitions() async {
    setState(() { loading = true; error = null; });
    try {
      final data = await widget.api.competitions();
      if (mounted) setState(() => competitions = data);
    } catch (e) { if (mounted) handle(e); }
    finally { if (mounted) setState(() => loading = false); }
  }

  void selectSeason(int? id) {
    debounce?.cancel();
    search.clear();
    setState(() {
      showAllFixtures = false;
      season = id; position = null; players = []; gameweek = null;
      page = 1; lastPage = 1; error = null; weekError = null;
    });
    if (id != null) { unawaited(loadWeek()); unawaited(loadPlayers()); }
  }

  Future<void> loadWeek() async {
    final id = season;
    if (id == null) return;
    final version = ++weekVersion;
    setState(() { loadingWeek = true; weekError = null; });
    try {
      final value = await widget.api.currentGameweek(id);
      if (mounted && version == weekVersion) setState(() => gameweek = value);
    } catch (e) { if (mounted && version == weekVersion) handle(e, week: true); }
    finally { if (mounted && version == weekVersion) setState(() => loadingWeek = false); }
  }

  Future<void> loadPlayers({bool append = false}) async {
    final id = season;
    if (id == null) return;
    final version = ++searchVersion;
    setState(() { loadingPlayers = true; error = null; if (!append) { players = []; page = 1; lastPage = 1; } });
    try {
      final value = await widget.api.players(id, search.text.trim(), position, append ? page + 1 : 1);
      if (mounted && version == searchVersion) {
        setState(() {
          players = append ? [...players, ...value.players] : value.players;
          page = value.page; lastPage = value.lastPage;
        });
      }
    } catch (e) { if (mounted && version == searchVersion) handle(e); }
    finally { if (mounted && version == searchVersion) setState(() => loadingPlayers = false); }
  }

  void onSearch(String value) {
    debounce?.cancel();
    // Invalidate an in-flight response immediately, even during the debounce.
    searchVersion++;
    setState(() { loadingPlayers = true; error = null; players = []; });
    debounce = Timer(const Duration(milliseconds: 300), () { if (mounted) unawaited(loadPlayers()); });
  }

  void clearSearch({bool resetPosition = false}) {
    debounce?.cancel();
    FocusScope.of(context).unfocus();
    search.clear();
    if (resetPosition) position = null;
    unawaited(loadPlayers());
  }

  Widget seasonPicker() {
    final choices = <DropdownMenuItem<int>>[];
    for (final c in competitions ?? <Map<String, dynamic>>[]) {
      for (final s in (c['seasons'] as List)) {
        choices.add(DropdownMenuItem<int>(value: s['id'] as int,
          child: Text('${c['name']} · ${s['name']}', overflow: TextOverflow.ellipsis)));
      }
    }
    if (choices.isEmpty) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('No competitions are available yet.'),
        TextButton(onPressed: loadCompetitions, child: const Text('Refresh competitions')),
      ]);
    }
    return DropdownButtonFormField<int>(
      value: season, isExpanded: true,
      decoration: const InputDecoration(labelText: 'Competition and season'),
      hint: const Text('Choose a season'),
      items: choices,
      onChanged: selectSeason,
    );
  }

  Widget weekCard() {
    final gw = gameweek;
    final fixtures = (gw?['fixtures'] as List?) ?? [];
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.calendar_today_outlined, color: Color(0xff9ce6bc), size: 18),
          SizedBox(width: 8),
          Flexible(child: Text('UPCOMING GAMEWEEK', style: TextStyle(color: Color(0xff9ce6bc), fontWeight: FontWeight.bold, letterSpacing: 1.3))),
        ]),
        const SizedBox(height: 12),
        if (loadingWeek) const Center(child: CircularProgressIndicator(color: Colors.white))
        else if (weekError != null) ...[
          Text(weekError!, style: const TextStyle(color: Colors.white)),
          TextButton(onPressed: loadWeek, child: const Text('Retry', style: TextStyle(color: Colors.white))),
        ] else if (gw == null) const Text('No upcoming deadline', style: TextStyle(color: Colors.white, fontSize: 20))
        else ...[
          Text('${gw['name']}', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
          Text('Deadline: ${nepalTime(gw['deadline_nepal'] ?? gw['deadline'])}', style: const TextStyle(color: Color(0xffc8ded7))),
          const SizedBox(height: 12),
          Text('${fixtures.length} ${fixtures.length == 1 ? 'fixture' : 'fixtures'}', style: const TextStyle(color: Colors.white)),
          for (final f in fixtures.take(showAllFixtures ? fixtures.length : 3))
            Padding(padding: const EdgeInsets.only(top: 5),
              child: Text('${f['home']['name']}  vs  ${f['away']['name']}\n${nepalTime(f['kickoff'])}', style: const TextStyle(color: Colors.white70))),
          if (fixtures.length > 3)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: const Color(0xff9ce6bc)),
              onPressed: () => setState(() => showAllFixtures = !showAllFixtures),
              icon: Icon(showAllFixtures ? Icons.expand_less : Icons.expand_more),
              label: Text(showAllFixtures ? 'Show fewer fixtures' : 'View all ${fixtures.length} fixtures'),
            ),
        ],
      ]),
    );
  }

  Widget playerTile(Map<String, dynamic> player) => Card(
    elevation: 0, color: Colors.white, margin: const EdgeInsets.only(bottom: 8),
    child: ListTile(
      leading: CircleAvatar(backgroundColor: const Color(0xffddf1e8),
        foregroundColor: ink, child: Text('${player['position']}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800))),
      title: Text('${player['name']}', style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text('${player['club']['name']} · ${player['status']}'),
      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('${player['price']}', style: const TextStyle(fontWeight: FontWeight.w800, color: ink)),
        const Text('Price', style: TextStyle(fontSize: 11, color: Colors.black54)),
      ]),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Row(children: [
        Icon(Icons.sports_soccer, color: green), SizedBox(width: 8),
        Flexible(child: Text('Nepal Fantasy', style: TextStyle(fontWeight: FontWeight.w800, color: ink))),
      ]),
      actions: [IconButton(tooltip: 'Sign out', onPressed: widget.signingOut ? null : widget.onLogout,
          icon: const Icon(Icons.logout))],
    ),
    body: SafeArea(child: ListView(keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, padding: const EdgeInsets.fromLTRB(20, 12, 20, 28), children: [
      if (widget.signingOut) const LinearProgressIndicator(),
      if (widget.sessionMessage != null) Text(widget.sessionMessage!, style: const TextStyle(color: Colors.red)),
      const Text('Explore football', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 29, color: ink)),
      const SizedBox(height: 6),
      const Text('Select a competition to browse the players.'),
      const SizedBox(height: 20),
      if (loading) const Center(child: CircularProgressIndicator())
      else if (competitions == null) ...[
        Text(error ?? 'Could not load competitions.'), TextButton(onPressed: loadCompetitions, child: const Text('Retry')),
      ] else ...[
        seasonPicker(),
        if (season != null) ...[
          const SizedBox(height: 16), weekCard(),
          if (kDebugMode && widget.showSquadPreview && widget.api.token != null)
            FilledButton.icon(onPressed: widget.signingOut ? null : () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => SquadBuilderPage(api: widget.api,
                  seasonId: season!, onExpired: widget.onExpired))),
              icon: const Icon(Icons.sports_soccer), label: const Text('Open squad · Test API')),
          const SizedBox(height: 24),
          const Text('Players', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 24, color: ink)),
          const SizedBox(height: 12),
          TextField(controller: search, onChanged: onSearch, maxLength: 100,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              counterText: '',
              hintText: 'Search players',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: search.text.isEmpty ? null : IconButton(
                tooltip: 'Clear search',
                icon: const Icon(Icons.close),
                onPressed: () => clearSearch(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, children: [
            for (final p in <String?>[null, 'GK', 'DEF', 'MID', 'FWD'])
              ChoiceChip(label: Text(p ?? 'All'), selected: position == p,
                onSelected: (_) { debounce?.cancel(); setState(() => position = p); unawaited(loadPlayers()); }),
          ]),
          const SizedBox(height: 14),
          ...players.map(playerTile),
          if (loadingPlayers) const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
          else if (error != null) ...[
            Text(error!), TextButton(onPressed: () => loadPlayers(append: players.isNotEmpty && page < lastPage), child: const Text('Retry')),
          ] else if (players.isEmpty) ...[
            if (position != null || search.text.trim().isNotEmpty) ...[
              const Center(child: Text('No players match your search.')),
              TextButton(
                onPressed: () => clearSearch(resetPosition: true),
                child: const Text('Reset filters'),
              ),
            ] else
              const Center(child: Text('No players available for this season yet.')),
          ]
          else if (page < lastPage) OutlinedButton(onPressed: () => loadPlayers(append: true), child: const Text('Load more')),
        ],
      ],
    ])),
  );
}
