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
if (Artisan::call('migrate', ['--force' => true]) !== 0) {
    throw new RuntimeException('Smoke database migrations failed.');
}

$fixture = DB::transaction(function () {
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
    $week = DB::table('gameweeks')->insertGetId(['season_id' => $season, 'name' => 'Synthetic gameweek', 'deadline' => $deadline->toDateTimeString()]);
    DB::table('fixtures')->insert(['season_id' => $season, 'gameweek_id' => $week, 'home_id' => $home, 'away_id' => $away, 'kickoff' => $deadline->copy()->addHour()->toDateTimeString()]);

    return [
        'base_url' => 'http://127.0.0.1:8765/api/v1', 'mobile_token' => $token1, 'second_token' => $token2,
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
