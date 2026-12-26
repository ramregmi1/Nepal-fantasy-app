part of 'main.dart';

class BrowsePage extends StatefulWidget {
  const BrowsePage({
    super.key,
    required this.api,
    required this.onExpired,
    required this.onLogout,
    this.signingOut = false,
    this.sessionMessage,
    this.clock,
    this.name,
    this.email,
    this.showLegacyTeamPreview = false,
  });
  // Kept solely for the existing isolated, in-memory preview and its tests.
  final bool showLegacyTeamPreview;
  final DateTime Function()? clock;
  final String? name, email;
  final FantasyApi api;
  final VoidCallback onExpired;
  final VoidCallback onLogout;
  final bool signingOut;
  final String? sessionMessage;
  @override
  State<BrowsePage> createState() => _BrowsePageState();
}

class _BrowsePageState extends State<BrowsePage> with WidgetsBindingObserver {
  List<Map<String, dynamic>>? competitions;
  List<Map<String, dynamic>> players = [];
  Map<String, dynamic>? gameweek;
  int? season;
  String? position;
  String? error;
  String? weekError;
  bool loading = true;
  bool failedAppend = false;
  (int, String, String?)? loadedQuery;
  bool loadingPlayers = false;
  bool loadingWeek = false;
  int tab = 0;
  bool compact = false;
  List<Map<String, dynamic>> seasonFixtures = [];
  String? kickoffFilter, fixtureError;
  bool fixturesLoading = false,
      fixturesLoaded = false,
      fixtureAppendFailed = false;
  int fixtureVersion = 0, fixturePage = 1, fixtureLastPage = 1;
  List<int> get navOrder => const [0, 1, 4, 2, 3];
  final drafts = <int, _TeamDraft>{};
  Widget shortcut(int i, String title) => Expanded(
        child: FilledButton.icon(
          onPressed: () => navigate(i),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(0, 52),
            backgroundColor: i == 1 ? mint : elevated,
            foregroundColor: i == 1 ? night : Colors.white,
          ),
          icon: Icon(icons[i], size: 20),
          label: Text(title, textAlign: TextAlign.center),
        ),
      );
  Widget teamShortcut() => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: const Color(0xff123239),
          borderRadius: radius,
          child: InkWell(
            borderRadius: radius,
            onTap: () => navigate(4),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: mint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child:
                        const Icon(Icons.sports_soccer, color: night, size: 25),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Open My Team', style: type(17)),
                        Text(
                          'Squad, captain & transfers',
                          style: type(12, muted, 600),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.arrow_forward_rounded, color: mint),
                ],
              ),
            ),
          ),
        ),
      );
  Widget shortcuts() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            shortcut(1, 'Find players'),
            const SizedBox(width: 10),
            shortcut(2, 'Schedule'),
          ],
        ),
      );

  Timer? tick;
  List<Map<String, dynamic>> preview = [];
  DateTime get now => widget.clock?.call() ?? DateTime.now().toUtc();
  DateTime? get deadline => DateTime.tryParse(
        '${gameweek?['deadline_nepal'] ?? gameweek?['deadline']}',
      );
  void schedule() {
    tick?.cancel();
    final remaining = deadline?.difference(now);
    if (remaining == null ||
        remaining.isNegative ||
        remaining == Duration.zero) {
      return;
    }
    tick = Timer(
      remaining > const Duration(minutes: 1)
          ? const Duration(minutes: 1)
          : remaining,
      () {
        if (!mounted) return;
        if (!deadline!.isAfter(now)) {
          unawaited(loadWeek());
        } else {
          setState(() {});
          schedule();
        }
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !widget.signingOut) {
      if (competitions == null && !loading) {
        unawaited(loadCompetitions());
      } else if (season != null) {
        unawaited(loadWeek());
        if (tab == 2) unawaited(loadFixtures());
      }
    }
  }

  int page = 1, lastPage = 1, searchVersion = 0, weekVersion = 0;
  final search = TextEditingController();
  Timer? debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    loadCompetitions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    tick?.cancel();
    debounce?.cancel();
    search.dispose();
    super.dispose();
  }

  void handle(Object e, {bool week = false}) {
    if (e is ApiFailure && e.unauthorized) {
      Navigator.of(context).popUntil((r) => r.isFirst);
      widget.onExpired();
      return;
    }
    final message =
        e is ApiFailure ? e.message : 'Unable to load data. Please retry.';
    if (mounted) {
      setState(() {
        if (week) {
          weekError = message;
        } else {
          error = message;
        }
      });
    }
  }

  int catalogueVersion = 0;
  Future<void> loadCompetitions() async {
    final request = ++catalogueVersion;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = await widget.api.competitions();
      if (mounted && request == catalogueVersion) {
        setState(() => competitions = data);
      }
    } catch (e) {
      if (mounted && request == catalogueVersion) handle(e);
    } finally {
      if (mounted && request == catalogueVersion) {
        setState(() => loading = false);
      }
    }
  }

  void selectSeason(int? id) {
    debounce?.cancel();
    search.clear();
    setState(() {
      preview = [];
      seasonFixtures = [];
      kickoffFilter = null;
      fixtureError = null;
      fixturesLoaded = false;
      fixturesLoading = false;
      fixtureAppendFailed = false;
      fixturePage = 1;
      fixtureLastPage = 1;
      tick?.cancel();
      season = id;
      position = null;
      players = [];
      gameweek = null;
      page = 1;
      lastPage = 1;
      error = null;
      weekError = null;
    });
    searchVersion++;
    weekVersion++;
    fixtureVersion++;
    if (id != null) {
      unawaited(loadWeek());
      unawaited(loadPlayers());
      if (tab == 2) unawaited(loadFixtures());
    }
  }

  Future<void> loadWeek() async {
    final id = season;
    if (id == null) return;
    final version = ++weekVersion;
    setState(() {
      loadingWeek = true;
      weekError = null;
    });
    try {
      final value = await widget.api.currentGameweek(id);
      if (mounted && version == weekVersion) {
        setState(() => gameweek = value);
        schedule();
      }
    } catch (e) {
      if (mounted && version == weekVersion) handle(e, week: true);
    } finally {
      if (mounted && version == weekVersion) {
        setState(() => loadingWeek = false);
      }
    }
  }

  Future<void> loadPlayers({bool append = false}) async {
    final id = season;
    if (id == null) return;
    final query = (id, search.text.trim(), position);
    final version = ++searchVersion;
    setState(() {
      loadingPlayers = true;
      error = null;
      failedAppend = false;
      if (!append && loadedQuery != query) {
        players = [];
        page = 1;
        lastPage = 1;
      }
    });
    try {
      final value = await widget.api.players(
        id,
        search.text.trim(),
        position,
        append ? page + 1 : 1,
      );
      if (mounted && version == searchVersion) {
        setState(() {
          loadedQuery = query;
          players = append ? [...players, ...value.players] : value.players;
          if (!append && position == null && search.text.trim().isEmpty) {
            preview = players.take(3).toList();
          }
          page = value.page;
          lastPage = value.lastPage;
        });
      }
    } catch (e) {
      if (mounted && version == searchVersion) {
        failedAppend = append;
        handle(e);
      }
    } finally {
      if (mounted && version == searchVersion) {
        setState(() => loadingPlayers = false);
      }
    }
  }

  void onSearch(String value) {
    debounce?.cancel();
    // Invalidate an in-flight response immediately, even during the debounce.
    searchVersion++;
    setState(() {
      loadingPlayers = true;
      error = null;
      players = [];
    });
    debounce = Timer(const Duration(milliseconds: 300), () {
      if (mounted) unawaited(loadPlayers());
    });
  }

  void clearSearch({bool resetPosition = false}) {
    debounce?.cancel();
    FocusScope.of(context).unfocus();
    search.clear();
    if (resetPosition) position = null;
    unawaited(loadPlayers());
  }

  Map<int, String> get choices => {
        for (final c in competitions ?? [])
          for (final s in c['seasons'])
            s['id'] as int: '${c['name']} · ${s['name']}',
      };
  Future<void> choose() async {
    final choice = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => FractionallySizedBox(
        heightFactor: .75,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Choose a league', style: type(22)),
              ),
            ),
            Expanded(
              child: ListView.builder(
                key: const Key('league-list'),
                itemCount: competitions!.length,
                itemBuilder: (context, index) {
                  final competition = competitions![index];
                  final seasons = (competition['seasons'] as List)
                      .cast<Map<String, dynamic>>();
                  return Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Card(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              16,
                              14,
                              16,
                              6,
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.emoji_events_outlined,
                                  color: mint,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    competition['name'].toString(),
                                    style: type(17),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (seasons.isEmpty)
                            const Padding(
                              padding: EdgeInsets.all(16),
                              child: Text('No seasons available'),
                            ),
                          for (final item in seasons)
                            ListTile(
                              key: Key('season-${item['id']}'),
                              title: Text(
                                  '${competition['name']} · ${item['name']}'),
                              selected: season == item['id'],
                              trailing: season == item['id']
                                  ? const Icon(
                                      Icons.check_circle,
                                      color: mint,
                                    )
                                  : const Icon(Icons.chevron_right),
                              onTap: () =>
                                  Navigator.pop(ctx, item['id'] as int),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (mounted && choice != null && choice != season) selectSeason(choice);
  }

  void navigate(int i) {
    FocusScope.of(context).unfocus();
    setState(() => tab = i);
    if (i == 2 && season != null && !fixturesLoaded && !fixturesLoading) {
      unawaited(loadFixtures());
    }
  }

  Future<void> refresh() async {
    if (season == null) {
      await loadCompetitions();
      return;
    }
    if (tab == 2) {
      await loadFixtures();
      return;
    }
    // Start both requests before yielding so their versions belong to this season.
    await Future.wait([
      if (tab != 1) loadWeek(),
      if (tab != 2 && tab != 4) loadPlayers(),
    ]);
  }

  Future<void> loadFixtures({bool append = false}) async {
    final id = season;
    if (id == null) return;
    final version = ++fixtureVersion;
    setState(() {
      fixturesLoading = true;
      fixtureError = null;
      fixtureAppendFailed = false;
    });
    try {
      final result = await widget.api.fixtures(
        id,
        kickoffStatus: kickoffFilter,
        page: append ? fixturePage + 1 : 1,
      );
      if (!mounted || version != fixtureVersion) return;
      setState(() {
        seasonFixtures =
            append ? [...seasonFixtures, ...result.fixtures] : result.fixtures;
        fixturePage = result.page;
        fixtureLastPage = result.lastPage;
        fixturesLoaded = true;
      });
    } catch (e) {
      if (!mounted || version != fixtureVersion) return;
      if (e is ApiFailure && e.unauthorized) {
        handle(e);
        return;
      }
      setState(() {
        fixtureError = e is ApiFailure && e.status == 404
            ? 'This backend does not provide season fixtures. Connect the schedule-enabled backend.'
            : e is ApiFailure
                ? e.message
                : 'Could not load the fixture schedule.';
        fixtureAppendFailed = append;
      });
    } finally {
      if (mounted && version == fixtureVersion)
        setState(() => fixturesLoading = false);
    }
  }

  List<Widget> fixtureBrowser() {
    String day(Map f) => nepalTime(f['kickoff']).split(' · ').first;
    return [
      const SizedBox(height: 14),
      Text('Season schedule', style: type(23)),
      const SizedBox(height: 5),
      Text(
        'Kickoff times in Nepal time. Match results are not yet published.',
        style: type(13, muted, 600),
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        children: [
          for (final item in <String?, String>{
            null: 'All matches',
            'upcoming': 'Upcoming',
            'kickoff_passed': 'Past kickoff',
          }.entries)
            ChoiceChip(
              label: Text(item.value),
              selected: kickoffFilter == item.key,
              selectedColor: mint,
              backgroundColor: surface,
              showCheckmark: false,
              labelStyle: type(12, kickoffFilter == item.key ? night : muted),
              onSelected: (_) {
                setState(() {
                  kickoffFilter = item.key;
                  seasonFixtures = [];
                  fixturesLoaded = false;
                });
                unawaited(loadFixtures());
              },
            ),
        ],
      ),
      const SizedBox(height: 10),
      if (fixturesLoading && seasonFixtures.isEmpty)
        const Skeleton()
      else if (seasonFixtures.isEmpty && fixtureError == null)
        notice('No fixtures match this schedule.', loadFixtures, 'Refresh'),
      if (fixtureError != null)
        notice(fixtureError!, () => loadFixtures(append: fixtureAppendFailed)),
      for (int i = 0; i < seasonFixtures.length; i++) ...[
        if (i == 0 || day(seasonFixtures[i]) != day(seasonFixtures[i - 1]))
          Padding(
            padding: const EdgeInsets.fromLTRB(0, 8, 0, 8),
            child: Text(
              dateLabel(day(seasonFixtures[i])),
              style: type(13, muted, 700),
            ),
          ),
        FixtureRow(fixture: seasonFixtures[i], compact: compact),
      ],
      if (fixturesLoading && seasonFixtures.isNotEmpty)
        const LinearProgressIndicator()
      else if (fixtureError == null && fixturePage < fixtureLastPage)
        OutlinedButton(
          onPressed: () => loadFixtures(append: true),
          child: const Text('More fixtures'),
        ),
    ];
  }

  Widget section(String title, int i) => Row(
        children: [
          Expanded(child: Text(title, style: type(20, Colors.white, 800))),
          TextButton(
            onPressed: () => navigate(i),
            child: const Text('View all  →'),
          ),
        ],
      );
  List<Widget> scheduleCards() {
    if (loadingWeek && gameweek == null) return [const Skeleton()];
    if (weekError != null && gameweek == null) {
      return [notice(weekError!, loadWeek)];
    }
    final week = gameweek;
    if (week == null) {
      return [
        ClipRRect(
          borderRadius: radius,
          child: CustomPaint(
            painter: const Stadium(),
            child: Container(
              color: night.withAlpha(145),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.calendar_month_outlined,
                    color: mint,
                    size: 30,
                  ),
                  gap,
                  Text(
                    'No upcoming deadline',
                    style: type(22, Colors.white, 800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Squad deadlines and fixture browsing are independent. Explore the season schedule.',
                    style: type(15),
                  ),
                  gap,
                  FilledButton.icon(
                    onPressed: loadWeek,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (tab == 0) ...[
          shortcuts(),
          if (!widget.showLegacyTeamPreview) teamShortcut(),
        ],
        if (tab == 2)
          TextButton(
            onPressed: () => navigate(1),
            child: const Text('Browse players'),
          ),
      ];
    }
    final fixtures = List<Map>.from(week['fixtures'] ?? []);
    DateTime kickoff(Map f) =>
        DateTime.tryParse('${f['kickoff']}') ?? DateTime.utc(9999);
    fixtures.sort((a, b) {
      final order = kickoff(a).compareTo(kickoff(b));
      if (order != 0) return order;
      return ((a['id'] as int?) ?? 0).compareTo((b['id'] as int?) ?? 0);
    });
    String day(Map f) => nepalTime(f['kickoff']).split(' · ').first;
    return [
      if (weekError != null)
        notice('Showing the last schedule. ${weekError!}', loadWeek),
      if (loadingWeek) const LinearProgressIndicator(),
      WeekBanner(week: week, remaining: deadline?.difference(now)),
      if (tab == 0) ...[
        shortcuts(),
        if (!widget.showLegacyTeamPreview) teamShortcut(),
        section('Upcoming fixtures', 2),
      ] else ...[
        gap,
        Text('Match schedule', style: type(20, Colors.white, 800)),
        gap,
      ],
      if (fixtures.isEmpty)
        notice('No fixtures scheduled yet.', loadWeek, 'Refresh'),
      for (int i = 0;
          i < (tab == 0 && fixtures.length > 3 ? 3 : fixtures.length);
          i++) ...[
        if (i == 0 || day(fixtures[i]) != day(fixtures[i - 1]))
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 16,
                  color: mint,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    dateLabel(day(fixtures[i])),
                    style: type(14, muted),
                  ),
                ),
              ],
            ),
          ),
        FixtureRow(fixture: fixtures[i], compact: compact || tab == 0),
      ],
    ];
  }

  List<Widget> roster() {
    final home = tab == 0;
    final filtered = position != null || search.text.trim().isNotEmpty;
    final items = home ? preview : players;
    return [
      if (home)
        section('Players', 1)
      else ...[
        gap,
        TextField(
          controller: search,
          onChanged: onSearch,
          maxLength: 100,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            counterText: '',
            hintText: 'Search players',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: search.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close),
                    onPressed: clearSearch,
                  ),
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          children: [
            for (final p in <String?>[null, 'GK', 'DEF', 'MID', 'FWD'])
              ChoiceChip(
                showCheckmark: false,
                backgroundColor: panel,
                selectedColor: mint,
                labelPadding: const EdgeInsets.symmetric(horizontal: 5),
                label: Text(
                  p ?? 'All',
                  style: type(13, position == p ? night : muted),
                ),
                selected: position == p,
                onSelected: (_) {
                  debounce?.cancel();
                  setState(() => position = p);
                  unawaited(loadPlayers());
                },
              ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Text(
                'Player directory',
                style: type(20, Colors.white, 800),
              ),
            ),
            Text('${items.length} shown', style: type(12, muted, 600)),
          ],
        ),
        const SizedBox(height: 10),
        if (items.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: elevated,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(12),
              ),
            ),
            child: Row(
              children: [
                Expanded(child: Text('PLAYER', style: type(11, muted, 800))),
                Text('CREDITS', style: type(11, muted, 800)),
                const SizedBox(width: 27),
              ],
            ),
          ),
      ],
      for (final item in items)
        PlayerRow(player: item, compact: compact, directory: !home),
      if (home && filtered && items.isEmpty)
        notice('Browse the player list', () => navigate(1), 'Open players')
      else if (!home ||
          items.isEmpty ||
          (error != null && !filtered && !failedAppend)) ...[
        if (loadingPlayers)
          items.isEmpty ? const Skeleton() : const LinearProgressIndicator()
        else if (error != null)
          notice(
            items.isEmpty ? error! : 'Showing saved results. ${error!}',
            () => loadPlayers(append: failedAppend),
          )
        else if (items.isEmpty)
          filtered
              ? notice(
                  'No players match your search.',
                  () => clearSearch(resetPosition: true),
                  'Reset filters',
                )
              : notice(
                  'No players available for this season yet.',
                  loadPlayers,
                  'Refresh',
                )
        else if (!home && page < lastPage)
          OutlinedButton(
            onPressed: () => loadPlayers(append: true),
            child: const Text('Load more'),
          ),
      ],
    ];
  }

  Future<void> logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'You’ll need to sign in again to browse Nepal Fantasy.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) widget.onLogout();
  }

  List<Widget> profile() => [
        gap,
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient:
                const LinearGradient(colors: [Color(0xff15373d), surface]),
            border: Border.all(color: line),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: mint,
                child: Text(
                  widget.name?.trim().isNotEmpty == true
                      ? widget.name!.trim().characters.first.toUpperCase()
                      : 'NF',
                  style: type(23, night, 800),
                ),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.name ?? 'Signed in with Google',
                      style: type(19, Colors.white, 800),
                    ),
                    if (widget.email != null)
                      Text(widget.email!, style: type(12, muted, 600)),
                    const SizedBox(height: 7),
                    Row(
                      children: [
                        const Icon(
                          Icons.verified_user_outlined,
                          color: mint,
                          size: 15,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text('Google account',
                              style: type(12, mint, 700)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        gap,
        OutlinedButton.icon(
          onPressed: widget.signingOut ? null : logout,
          icon: const Icon(Icons.logout),
          label: const Text('Sign out'),
          style: OutlinedButton.styleFrom(
            foregroundColor: rose,
            minimumSize: const Size(0, 52),
          ),
        ),
        const SizedBox(height: 20),
        Text('Fantasy account', style: type(19)),
        const SizedBox(height: 8),
        box(
          Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.sports_soccer, color: mint),
                title: const Text('My Team & transfers'),
                subtitle: const Text('Create, restore and edit your squad'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => navigate(4),
              ),
              const Divider(color: line),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.analytics_outlined, color: mint),
                title: const Text('Points & rankings'),
                subtitle: const Text('View scoring availability'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showFantasyInfo(context, points: true),
              ),
              const Divider(color: line),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.rule, color: mint),
                title: const Text('Game rules'),
                subtitle: const Text('Squad, credits, transfers and deadlines'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showFantasyInfo(context, points: false),
              ),
              const Divider(color: line),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.verified_user_outlined, color: mint),
                title: Text('Account security'),
                subtitle: Text('Google sign-in · Session managed securely'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text('Preferences', style: type(19)),
        const SizedBox(height: 8),
        box(
          Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.emoji_events_outlined, color: mint),
                title: const Text('Competition & season'),
                subtitle: Text(
                  choices[season] ?? 'Choose a season on Home',
                  style: type(14, muted),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: choices.isEmpty ? () => navigate(0) : choose,
              ),
              const Divider(color: line),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Compact cards'),
                subtitle: const Text('Players and fixtures this session'),
                value: compact,
                onChanged: (v) => setState(() => compact = v),
              ),
              const Divider(color: line),
              const ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.schedule, color: mint),
                title: Text('Nepal time'),
                subtitle: Text('UTC +05:45'),
              ),
            ],
          ),
        ),
        gap,
        const Divider(color: line),
        const AppVersion(),
        const SizedBox(height: 6),
        Text('Free to play · No payments or wagering',
            style: type(13, muted, 500)),
        gap,
      ];
  static const labels = ['Home', 'Players', 'Fixtures', 'Profile', 'Team'];
  static const icons = [
    Icons.home_rounded,
    Icons.groups_rounded,
    Icons.calendar_month_rounded,
    Icons.person_rounded,
    Icons.sports_soccer,
  ];
  @override
  Widget build(BuildContext context) => PopScope(
        canPop: tab == 0,
        onPopInvokedWithResult: (popped, result) {
          if (!popped) navigate(0);
        },
        child: Scaffold(
          bottomNavigationBar: NavigationBar(
            selectedIndex: navOrder.indexOf(tab),
            onDestinationSelected:
                widget.signingOut ? null : (i) => navigate(navOrder[i]),
            animationDuration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 180),
            destinations: [
              for (final i in navOrder)
                NavigationDestination(icon: Icon(icons[i]), label: labels[i]),
            ],
          ),
          body: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: tab == 0
                                ? const Brand()
                                : Text(
                                    tab == 4
                                        ? widget.showLegacyTeamPreview
                                            ? 'Pick team'
                                            : 'My Team'
                                        : labels[tab],
                                    style: type(26, Colors.white, 800),
                                  ),
                          ),
                          if (tab != 3)
                            IconButton(
                              tooltip: 'Open profile',
                              onPressed: () => navigate(3),
                              icon: const CircleAvatar(
                                radius: 17,
                                backgroundColor: panel,
                                child: Icon(
                                  Icons.person_outline,
                                  color: mint,
                                  size: 21,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: RefreshIndicator(
                        onRefresh: refresh,
                        notificationPredicate: (_) => tab != 3,
                        child: ListView(
                          key: PageStorageKey('$tab-$season'),
                          physics: const AlwaysScrollableScrollPhysics(),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                          children: [
                            if (widget.signingOut)
                              const LinearProgressIndicator(),
                            if (widget.sessionMessage != null)
                              Text(widget.sessionMessage!,
                                  style: type(14, rose)),
                            if (tab == 3)
                              ...profile()
                            else if (loading)
                              const Skeleton()
                            else if (competitions == null)
                              Recovery(
                                message:
                                    error ?? 'Could not load competitions.',
                                retry: loadCompetitions,
                              )
                            else if (choices.isEmpty)
                              notice(
                                'No competitions are available yet.',
                                loadCompetitions,
                                'Refresh competitions',
                              )
                            else ...[
                              const SizedBox(height: 12),
                              if (tab == 0) ...[
                                Text(
                                  'Match centre',
                                  style: type(28, Colors.white, 800),
                                ),
                                Text(
                                  'Plan your team. Follow the football.',
                                  style: type(13, muted, 600),
                                ),
                                const SizedBox(height: 12),
                              ],
                              OutlinedButton(
                                key: const Key('season'),
                                onPressed: choose,
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: surface,
                                  side: const BorderSide(color: line),
                                  shape: const RoundedRectangleBorder(
                                    borderRadius: radius,
                                  ),
                                  minimumSize: const Size(0, 48),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.emoji_events_outlined,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        choices[season] ??
                                            'Choose a competition',
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: type(14),
                                      ),
                                    ),
                                    const Icon(Icons.expand_more, color: muted),
                                  ],
                                ),
                              ),
                              if (season == null) ...[
                                gap,
                                const ClipRRect(
                                  borderRadius: radius,
                                  child: AspectRatio(
                                    aspectRatio: 2.2,
                                    child: CustomPaint(painter: Stadium()),
                                  ),
                                ),
                                notice(
                                  'Choose a season to see fixtures and players.',
                                  choose,
                                  'Choose season',
                                ),
                              ] else ...[
                                if (tab == 4 && !widget.showLegacyTeamPreview)
                                  TeamHub(
                                    key: ValueKey(season),
                                    api: widget.api,
                                    seasonId: season!,
                                    onExpired: () =>
                                        handle(const ApiFailure(401, '')),
                                  )
                                else if (tab == 4)
                                  _TeamPitch(
                                    key: ValueKey(season),
                                    draft: drafts.putIfAbsent(
                                      season!,
                                      _TeamDraft.new,
                                    ),
                                    api: widget.api,
                                    season: season!,
                                    week: gameweek,
                                    expired: () =>
                                        handle(const ApiFailure(401, '')),
                                    weekError: weekError,
                                    refresh: loadWeek,
                                  )
                                else if (tab == 2)
                                  ...fixtureBrowser()
                                else if (tab != 1) ...[
                                  gap,
                                  ...scheduleCards(),
                                ],
                                if (tab != 2 && tab != 4) ...roster(),
                              ],
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}
