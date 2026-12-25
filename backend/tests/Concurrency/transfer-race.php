<?php

// Standalone CI scenario: committed fixtures and independent PHP/HTTP-kernel
// workers on real PostgreSQL connections, not RefreshDatabase transactions.
use App\Models\User;
use Illuminate\Contracts\Console\Kernel as ConsoleKernel;
use Illuminate\Contracts\Http\Kernel as HttpKernel;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Date;
use Illuminate\Support\Str;
use Symfony\Component\Process\Process;

require __DIR__.'/../../vendor/autoload.php';
$app = require __DIR__.'/../../bootstrap/app.php';
$app->make(ConsoleKernel::class)->bootstrap();

function check(bool $condition, string $message): void
{
    if (! $condition) {
        throw new RuntimeException($message);
    }
}

check(getenv('CI') === 'true' && getenv('NEPAL_FANTASY_CONCURRENCY') === '1'
    && app()->environment('testing') && config('app.env') === 'testing'
    && DB::connection()->getDriverName() === 'pgsql'
    && DB::connection()->getDatabaseName() === 'fantasy_test'
    && in_array(DB::connection()->getConfig('host'), ['127.0.0.1', 'localhost'], true)
    && ! filled(DB::connection()->getConfig('url')), 'Refusing non-disposable CI database.');
config(['fantasy.initial_squad_persistence' => true, 'cache.default' => 'array', 'session.driver' => 'array']);

if (($argv[1] ?? '') === '--worker') {
    $input = json_decode(stream_get_contents(STDIN), true, 512, JSON_THROW_ON_ERROR);
    DB::selectOne("SELECT set_config('application_name', ?, false)", [$input['worker']]);
    if (isset($input['clock'])) {
        Date::setTestNow($input['clock']);
    }
    $kernel = $app->make(HttpKernel::class);
    $request = Request::create($input['path'], $input['method'], [], [], [], [
        'HTTP_AUTHORIZATION' => 'Bearer '.$input['token'],
        'HTTP_ACCEPT' => 'application/json', 'CONTENT_TYPE' => 'application/json',
    ], json_encode($input['payload'], JSON_THROW_ON_ERROR));
    $response = $kernel->handle($request);
    $kernel->terminate($request, $response);
    echo json_encode(['status' => $response->getStatusCode(), 'body' => json_decode($response->getContent(), true)], JSON_THROW_ON_ERROR);
    exit(0);
}

function worker(string $method, string $path, string $token, array $payload, ?string $clock = null): array
{
    $name = 'nf-race-'.Str::random(20);
    $input = compact('method', 'path', 'token', 'payload', 'clock') + ['worker' => $name];
    $process = new Process([PHP_BINARY, __FILE__, '--worker'], base_path(), null,
        json_encode($input, JSON_THROW_ON_ERROR), 45);
    $process->start();
    return [$name, $process];
}

function result(array $worker): array
{
    $process = $worker[1];
    check($process->wait() === 0, 'HTTP worker failed.');
    $result = json_decode($process->getOutput(), true);
    check(is_array($result) && isset($result['status']), 'HTTP worker returned invalid output.');
    return $result;
}

function invoke(string $method, string $path, string $token, array $payload, ?string $clock = null): array
{
    return result(worker($method, $path, $token, $payload, $clock));
}

/** Hold a row lock until PostgreSQL confirms every worker is actually waiting. */
function race(int $season, string $token, array $requests, ?string $waitUntil = null): array
{
    $workers = [];
    DB::beginTransaction();
    try {
        DB::table('seasons')->where('id', $season)->lockForUpdate()->first();
        foreach ($requests as $payload) {
            $workers[] = worker('POST', '/api/v1/transfers', $token, $payload);
        }
        $names = array_column($workers, 0);
        $limit = microtime(true) + 15;
        do {
            DB::statement('SELECT pg_stat_clear_snapshot()');
            $waiting = DB::table('pg_stat_activity')->whereIn('application_name', $names)
                ->where('wait_event_type', 'Lock')->where('query', 'like', '%"seasons"%for update%')->count();
            if ($waiting === count($workers)) {
                break;
            }
            usleep(50000);
        } while (microtime(true) < $limit);
        check($waiting === count($workers), 'Workers did not concurrently wait on the season lock.');
        if ($waitUntil !== null) {
            check(now()->utc()->lessThan(\Carbon\CarbonImmutable::parse($waitUntil, 'UTC')), 'Workers did not reach the lock before the cutoff.');
            while (now()->utc()->lessThan(\Carbon\CarbonImmutable::parse($waitUntil, 'UTC'))) {
                usleep(50000);
            }
        }
        DB::commit();
        return array_map('result', $workers);
    } finally {
        if (DB::transactionLevel() > 0) {
            DB::rollBack();
        }
        foreach ($workers as [, $process]) {
            if ($process->isRunning()) {
                $process->stop(1);
            }
        }
    }
}

function seedSeason(int $userId, string $token, array &$cleanup, int $seconds): array
{
    $competition = DB::table('competitions')->insertGetId(['name' => 'SYNTHETIC race '.Str::random(12)]);
    $season = DB::table('seasons')->insertGetId(['competition_id' => $competition, 'name' => 'Synthetic race season']);
    $cleanup[] = [$season, $competition];
    $home = DB::table('clubs')->insertGetId(['season_id' => $season, 'source_id' => 'A', 'name' => 'Alpha']);
    $away = DB::table('clubs')->insertGetId(['season_id' => $season, 'source_id' => 'B', 'name' => 'Beta']);
    $past = now()->utc()->subHour();
    $deadline = now()->utc()->addSeconds($seconds);
    $weeks = [];
    foreach ([$past, $deadline] as $i => $cutoff) {
        $weeks[] = $week = DB::table('gameweeks')->insertGetId([
            'season_id' => $season, 'name' => 'Round '.($i + 1), 'deadline' => $cutoff->toDateTimeString(),
        ]);
        DB::table('fixtures')->insert(['season_id' => $season, 'gameweek_id' => $week,
            'home_id' => $home, 'away_id' => $away, 'kickoff' => $cutoff->copy()->addMinutes(90)->toDateTimeString()]);
    }
    $ids = [];
    foreach (['GK','GK','DEF','DEF','DEF','DEF','DEF','MID','MID','MID','MID','MID','FWD','FWD','FWD','MID','MID','MID','MID','MID','MID'] as $i => $position) {
        $ids[] = DB::table('players')->insertGetId(['season_id' => $season, 'club_id' => $home,
            'source_id' => 'P'.$i, 'name' => 'Synthetic '.$i, 'position' => $position, 'price' => $i === 20 ? '100.00' : '6.00', 'status' => 'active']);
    }
    $payload = ['season_id' => $season, 'gameweek_id' => $weeks[0], 'expected_version' => 0,
        'player_ids' => array_slice($ids, 0, 15), 'starter_ids' => array_map(fn ($i) => $ids[$i], [0,2,3,4,7,8,9,10,12,13,14]),
        'reserve_keeper_id' => $ids[1], 'outfield_bench_ids' => [$ids[5],$ids[6],$ids[11]], 'captain_id' => $ids[0], 'vice_captain_id' => $ids[2]];
    $initial = invoke('PUT', '/api/v1/squad', $token, $payload, $past->copy()->subMinute()->toIso8601String());
    check($initial['status'] === 200, 'Initial selection failed.');
    check(DB::table('squads')->where('season_id', $season)->where('user_id', $userId)->exists(), 'Initial owner mismatch.');
    return [$season, $weeks, $ids, $payload, $deadline->toDateTimeString()];
}

function replacePlayers(array $base, array $ids, array $pairs, int $week, int $version): array
{
    $pairs = array_map(fn ($pair) => ['outgoing_player_id' => $ids[$pair[0]], 'incoming_player_id' => $ids[$pair[1]]], $pairs);
    $map = array_column($pairs, 'incoming_player_id', 'outgoing_player_id');
    foreach (['player_ids', 'starter_ids', 'outfield_bench_ids'] as $field) {
        $base[$field] = array_map(fn ($id) => $map[$id] ?? $id, $base[$field]);
    }
    return array_replace($base, ['gameweek_id' => $week, 'expected_version' => $version, 'replacements' => $pairs]);
}

function preview(string $token, array $payload): array
{
    $response = invoke('POST', '/api/v1/transfers/preview', $token, $payload);
    check($response['status'] === 200, 'Transfer preview failed.');
    return $payload + ['preview_hash' => $response['body']['data']['preview_hash'], 'idempotency_key' => (string) Str::uuid()];
}

$cleanup = [];
$user = User::factory()->create();
$token = $user->createToken('mobile:ci-race', ['mobile'])->plainTextToken;
try {
    [$season, $weeks, $ids, $base] = seedSeason($user->id, $token, $cleanup, 3600);
    $next = replacePlayers($base, $ids, [[7,15],[8,16],[9,17]], $weeks[1], 0);
    $commit = preview($token, $next);
    $results = race($season, $token, [$commit, $commit]);
    check(array_column($results, 'status') === [200, 200] && $results[0]['body'] === $results[1]['body'], 'Same-key concurrent replay mismatch.');
    $data = $results[0]['body']['data'];
    check($data['version'] === 1 && $data['transfer_count'] === 3 && $data['transfer_deduction'] === 4 && $data['free_transfers_remaining'] === 0, 'Incorrect first batch allowance or deduction.');
    check(DB::table('transfer_batches')->where('season_id', $season)->count() === 1, 'Duplicate transfer audit.');
    echo "PASS: simultaneous same-key requests replayed one committed batch.\n";

    $a = preview($token, replacePlayers($next, $ids, [[10,18]], $weeks[1], 1));
    $b = preview($token, replacePlayers($next, $ids, [[10,19]], $weeks[1], 1));
    $results = race($season, $token, [$a, $b]);
    $statuses = array_column($results, 'status');
    sort($statuses);
    check($statuses === [200, 409], 'Competing versions did not yield one winner and one conflict.');
    $round = DB::table('squad_gameweeks')->where('season_id', $season)->where('gameweek_id', $weeks[1])->first();
    check((int) $round->version === 2 && (int) $round->transfer_count === 4 && (int) $round->transfer_deduction === 8
        && (int) $round->free_transfers_remaining === 0, 'Concurrent update changed allowance or deducted twice.');
    check(DB::table('transfer_batches')->where('season_id', $season)->count() === 2
        && DB::table('squad_players')->where('squad_gameweek_id', $round->id)->count() === 15, 'Concurrent snapshot or audit inconsistent.');
    $initial = DB::table('squad_gameweeks')->where('season_id', $season)->where('gameweek_id', $weeks[0])->first();
    check((int) $initial->version === 1 && (int) $initial->transfer_count === 0, 'Historical initial squad was modified.');
    $winner = $results[0]['status'] === 200 ? $results[0]['body']['data'] : $results[1]['body']['data'];
    $saved = DB::table('squad_players')->where('squad_gameweek_id', $round->id)->pluck('player_id')->map(fn ($id) => (int) $id)->all();
    sort($saved);
    $expected = $winner['player_ids'];
    sort($expected);
    check($saved === $expected, 'Winner does not match persisted roster.');
    echo "PASS: competing same-version requests allowed one winner; allowance, deduction and roster remained consistent.\n";

    $invalid = replacePlayers($winner, $ids, [[11,20]], $weeks[1], 2);
    $rejected = invoke('POST', '/api/v1/transfers/preview', $token, $invalid);
    check($rejected['status'] === 422 && isset($rejected['body']['errors']['budget']), 'Over-budget preview was not rejected.');
    echo "PASS: authoritative budget continued to reject invalid replacement.\n";

    [$shortSeason, $shortWeeks, $shortIds, $shortBase, $cutoff] = seedSeason($user->id, $token, $cleanup, 15);
    $short = preview($token, replacePlayers($shortBase, $shortIds, [[7,15]], $shortWeeks[1], 0));
    $results = race($shortSeason, $token, [$short, $short], $cutoff);
    check(array_column($results, 'status') === [409, 409], 'Requests waiting through real deadline were not rejected.');
    check(DB::table('transfer_batches')->where('season_id', $shortSeason)->count() === 0
        && DB::table('squad_gameweeks')->where('season_id', $shortSeason)->count() === 1, 'Deadline race left partial writes.');
    echo "PASS: two requests waiting on season lock crossed real cutoff and both failed without writes.\n";
} finally {
    // Only rows from this run, in dependency order; never truncate the database.
    foreach (array_reverse($cleanup) as [$season, $competition]) {
        DB::transaction(function () use ($season, $competition) {
            foreach (['transfer_batches','squad_players','squad_gameweeks','squads','fixtures','players','clubs','gameweeks'] as $table) {
                DB::table($table)->where('season_id', $season)->delete();
            }
            DB::table('seasons')->where('id', $season)->delete();
            DB::table('competitions')->where('id', $competition)->delete();
        });
    }
    $user->tokens()->delete();
    $user->delete();
}
