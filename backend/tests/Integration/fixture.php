<?php

use App\Models\User;
use Illuminate\Support\Facades\DB;

require __DIR__.'/bootstrap.php';

if (($argv[1] ?? '') === '--verify') {
    integrationTime($dir);
    $manifest = json_decode(file_get_contents($dir.'/fixture.json'), true, 512, JSON_THROW_ON_ERROR);
    $season = $manifest['season'];
    $weeks = $manifest['weeks'];
    integrationCheck(DB::table('squads')->where('season_id', $season)->count() === 1, 'Unexpected squad ownership/count.');
    $rounds = DB::table('squad_gameweeks')->where('season_id', $season)->orderBy('deadline')->get();
    integrationCheck($rounds->count() === 2, 'Expected exactly two snapshots.');
    [$initial, $next] = $rounds->all();
    integrationCheck((int) $initial->gameweek_id === $weeks[0] && (int) $initial->version === 2
        && (int) $initial->transfer_count === 0 && (int) $initial->transfer_deduction === 0, 'Initial snapshot mutated.');
    integrationCheck((int) $next->gameweek_id === $weeks[1] && (int) $next->version === 1
        && (int) $next->transfer_count === 3 && (int) $next->transfer_deduction === 4
        && (int) $next->free_transfers_remaining === 0 && (int) $next->free_transfers_start === 2,
        'Unexpected later snapshot version or allowance.');
    foreach ($rounds as $round) {
        integrationCheck(DB::table('squad_players')->where('squad_gameweek_id', $round->id)->count() === 15,
            'Incomplete persisted roster.');
    }
    integrationCheck(DB::table('transfer_batches')->where('season_id', $season)->count() === 1, 'Duplicate transfer audit.');
    echo "PASS: PostgreSQL persisted two complete snapshots and exactly one transfer batch; no duplicate deduction.\n";
    exit(0);
}

integrationCheck(($argv[1] ?? '') === '--seed', 'Explicit seed or verify required.');
integrationCheck(DB::table('competitions')->count() === 0 && DB::table('users')->count() === 0
    && ! file_exists($dir.'/fixture.json'), 'Refusing to seed a nonempty database.');
umask(0077);
file_put_contents($dir.'/clock', '2030-01-01T12:00:00Z');
integrationTime($dir);

$manifest = DB::transaction(function () {
    $user = User::factory()->create(['name' => 'Synthetic integration player', 'email' => 'player@example.invalid']);
    $other = User::factory()->create(['name' => 'Synthetic second player', 'email' => 'other@example.invalid']);
    $competition = DB::table('competitions')->insertGetId(['name' => 'SYNTHETIC HTTP Fantasy']);
    $season = DB::table('seasons')->insertGetId(['competition_id' => $competition, 'name' => 'Synthetic integration season']);
    $clubs = [];
    for ($i = 0; $i < 4; $i++) {
        $clubs[] = DB::table('clubs')->insertGetId(['season_id' => $season, 'source_id' => 'CI-C'.$i, 'name' => 'Synthetic Club '.($i+1)]);
    }
    // Four fictional clubs, nine registrations each: enough for both pages and same-position replacements.
    for ($i = 0; $i < 4; $i++) {
        foreach (['GK','DEF','DEF','DEF','MID','MID','MID','FWD','FWD'] as $j => $position) {
            DB::table('players')->insert([
                'season_id' => $season, 'club_id' => $clubs[$i], 'source_id' => "CI-P$i-$j",
                'name' => sprintf('Synthetic %02d', $i*9+$j+1), 'position' => $position,
                'price' => '6.00', 'status' => $j === 8 ? 'injured' : 'active',
            ]);
        }
    }
    $weeks = [];
    foreach ([1, 2] as $i => $day) {
        $prefix = sprintf('2030-01-%02d', $day);
        $weeks[] = $week = DB::table('gameweeks')->insertGetId([
            'season_id' => $season, 'name' => 'Synthetic round '.$day, 'deadline' => "$prefix 12:15:00",
        ]);
        DB::table('fixtures')->insert(['season_id' => $season, 'gameweek_id' => $week,
            'home_id' => $clubs[$i*2], 'away_id' => $clubs[$i*2+1], 'kickoff' => "$prefix 13:45:00"]);
    }
    return ['season' => $season, 'weeks' => $weeks,
        'token' => $user->createToken('mobile:ci-http', ['mobile'])->plainTextToken,
        'other_token' => $other->createToken('mobile:ci-http-other', ['mobile'])->plainTextToken];
});
file_put_contents($dir.'/fixture.json', json_encode($manifest, JSON_THROW_ON_ERROR));
echo "PASS: 36 synthetic registrations, four clubs, two fixtures and two ephemeral test users created.\n";
