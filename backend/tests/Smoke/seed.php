<?php

// CLI-only integration fixture. Never register a route or use this against application data.
use App\Models\User;
use Illuminate\Contracts\Console\Kernel;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;

require __DIR__.'/../../vendor/autoload.php';
$app = require __DIR__.'/../../bootstrap/app.php';
$app->make(Kernel::class)->bootstrap();

$dir = getenv('NEPAL_FANTASY_SMOKE_DIR');
$db = DB::connection();
$expected = is_string($dir) ? $dir.'/smoke.sqlite' : '';
if (! $app->environment('testing') || $db->getDriverName() !== 'sqlite'
    || ! is_file($expected) || realpath($db->getDatabaseName()) !== realpath($expected)
    || filesize($expected) !== 0 || ! str_starts_with(basename($dir), 'nepal-fantasy-smoke.')) {
    throw new RuntimeException('Refusing to seed anything except a fresh disposable smoke database.');
}
$appUrl = getenv('APP_URL');
if (! is_string($appUrl) || ! preg_match('~^http://127\.0\.0\.1:[0-9]{1,5}$~D', $appUrl)
    || ! filter_var(parse_url($appUrl, PHP_URL_PORT), FILTER_VALIDATE_INT, ['options' => ['min_range' => 1, 'max_range' => 65535]])) {
    throw new RuntimeException('Refusing to seed a non-loopback smoke endpoint.');
}
if (Artisan::call('migrate', ['--force' => true]) !== 0) {
    throw new RuntimeException('Smoke database migrations failed.');
}

$fixture = DB::transaction(function () use ($appUrl) {
    $user = User::forceCreate([
        'name' => 'Synthetic Smoke User', 'email' => 'smoke-user@example.invalid',
        'google_id' => 'synthetic-smoke-subject', 'email_verified_at' => now(),
    ]);
    $installation1 = 'e9dcac61-5f27-4e3d-978d-cba7bf31f001';
    $installation2 = 'e9dcac61-5f27-4e3d-978d-cba7bf31f002';
    foreach ([$installation1, $installation2] as $id) {
        DB::table('devices')->insert(['user_id' => $user->id, 'installation_id' => $id, 'created_at' => now(), 'updated_at' => now()]);
    }
    // These are synthetic Sanctum tokens, NOT evidence of live Google authentication.
    $token1 = $user->createToken('mobile:'.$installation1, ['mobile'], now()->addMinutes(20))->plainTextToken;
    $token2 = $user->createToken('mobile:'.$installation2, ['mobile'], now()->addMinutes(20))->plainTextToken;

    $competition = DB::table('competitions')->insertGetId(['name' => 'Synthetic Smoke League']);
    $season = DB::table('seasons')->insertGetId(['competition_id' => $competition, 'name' => 'Synthetic season']);
    $other = DB::table('seasons')->insertGetId(['competition_id' => $competition, 'name' => 'Synthetic other season']);
    $home = DB::table('clubs')->insertGetId(['season_id' => $season, 'name' => 'Synthetic Home', 'source_id' => 'SM-H']);
    $away = DB::table('clubs')->insertGetId(['season_id' => $season, 'name' => 'Synthetic Away', 'source_id' => 'SM-A']);
    $otherClub = DB::table('clubs')->insertGetId(['season_id' => $other, 'name' => 'Synthetic Other', 'source_id' => 'SM-O']);
    $player = DB::table('players')->insertGetId(['season_id' => $season, 'club_id' => $home, 'name' => 'Smoke Player', 'source_id' => 'SM-P', 'position' => 'MID', 'price' => '4.50', 'status' => 'active']);
    $foreign = DB::table('players')->insertGetId(['season_id' => $other, 'club_id' => $otherClub, 'name' => 'Smoke Foreign', 'source_id' => 'SM-P', 'position' => 'MID', 'price' => '5.00', 'status' => 'active']);
    $deadline = now()->utc()->addDay()->startOfMinute();
    DB::table('gameweeks')->insert([
        ['season_id' => $season, 'name' => 'Synthetic past gameweek', 'deadline' => $deadline->copy()->subDays(2)->toDateTimeString()],
        ['season_id' => $season, 'name' => 'Synthetic later gameweek', 'deadline' => $deadline->copy()->addDay()->toDateTimeString()],
    ]);
    $week = DB::table('gameweeks')->insertGetId(['season_id' => $season, 'name' => 'Synthetic gameweek', 'deadline' => $deadline->toDateTimeString()]);
    DB::table('fixtures')->insert(['season_id' => $season, 'gameweek_id' => $week, 'home_id' => $home, 'away_id' => $away, 'kickoff' => $deadline->copy()->addHour()->toDateTimeString()]);

    // Add a full fictional squad without changing the established Smoke/MID filter.
    $positions = ['GK', 'GK', 'DEF', 'DEF', 'DEF', 'DEF', 'DEF', 'MID', 'MID', 'MID', 'MID', 'MID', 'FWD', 'FWD', 'FWD'];
    $ids = [];
    foreach ($positions as $i => $position) {
        $ids[] = $i === 7 ? $player : DB::table('players')->insertGetId([
            'season_id' => $season, 'club_id' => $home, 'source_id' => 'SQ-'.$i,
            'name' => 'Synthetic Squad '.$i, 'position' => $position, 'price' => '6.00', 'status' => 'active',
        ]);
    }
    $squad = [
        'season_id' => $season, 'gameweek_id' => $week, 'player_ids' => $ids,
        'starter_ids' => array_map(fn ($i) => $ids[$i], [0,2,3,4,7,8,9,10,12,13,14]),
        'reserve_keeper_id' => $ids[1], 'outfield_bench_ids' => [$ids[5], $ids[6], $ids[11]],
        'captain_id' => $ids[0], 'vice_captain_id' => $ids[2],
    ];
    $duplicate = $ids;
    $duplicate[14] = $ids[13];
    $foreignRoster = $ids;
    $foreignRoster[14] = $foreign;

    return [
        'valid_squad_json' => json_encode($squad, JSON_THROW_ON_ERROR),
        'duplicate_squad_json' => json_encode(array_replace($squad, ['player_ids' => $duplicate]), JSON_THROW_ON_ERROR),
        'foreign_squad_json' => json_encode(array_replace($squad, ['player_ids' => $foreignRoster]), JSON_THROW_ON_ERROR),
        'invalid_captain_json' => json_encode(array_replace($squad, ['captain_id' => $ids[5]]), JSON_THROW_ON_ERROR),
        'base_url' => $appUrl.'/api/v1', 'mobile_token' => $token1, 'second_token' => $token2,
        'competition_id' => (string) $competition, 'season_id' => (string) $season, 'player_id' => (string) $player,
        'foreign_player_id' => (string) $foreign, 'gameweek_id' => (string) $week,
        'deadline_utc' => $deadline->toIso8601String(), 'deadline_nepal' => $deadline->copy()->setTimezone('Asia/Kathmandu')->toIso8601String(),
    ];
});
$values = [];
foreach ($fixture as $key => $value) {
    $values[] = ['key' => $key, 'value' => $value, 'enabled' => true];
}
$file = $dir.'/environment.json';
file_put_contents($file, json_encode(['name' => 'Ephemeral Nepal Fantasy smoke', 'values' => $values, '_postman_variable_scope' => 'environment'], JSON_THROW_ON_ERROR));
chmod($file, 0600);
echo "Synthetic smoke fixture ready. No credentials printed.\n";
