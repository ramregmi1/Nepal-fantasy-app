<?php

use App\Models\User;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

it('previews and commits sequential transfers once, carries allowance, locks history and protects captain changes', function (bool $local) {
    $this->travelTo(now()->setDate(2027, 1, 2)->setTime(12, 0, 0));
    $user = User::factory()->create();
    $token = $user->createToken('mobile:transfer', ['mobile'])->plainTextToken;
    $otherToken = User::factory()->create()->createToken('mobile:other', ['mobile'])->plainTextToken;
    $competition = DB::table('competitions')->insertGetId(['name' => 'Synthetic transfer league']);
    $season = DB::table('seasons')->insertGetId(['competition_id' => $competition, 'name' => 'Synthetic season']);
    $club = DB::table('clubs')->insertGetId(['season_id' => $season, 'name' => 'Synthetic club', 'source_id' => 'A']);
    $weeks = [];
    for ($day = 2; $day <= 4; $day++) {
        $weeks[] = DB::table('gameweeks')->insertGetId(['season_id' => $season, 'name' => 'Round '.$day, 'deadline' => "2027-01-0$day 12:15:00"]);
    }
    $away = DB::table('clubs')->insertGetId(['season_id' => $season, 'name' => 'Synthetic away', 'source_id' => 'B']);
    foreach (DB::table('gameweeks')->where('season_id', $season)->get() as $scheduled) {
        DB::table('fixtures')->insert([
            'season_id' => $season, 'gameweek_id' => $scheduled->id, 'home_id' => $club, 'away_id' => $away,
            'kickoff' => \Carbon\CarbonImmutable::parse($scheduled->deadline, 'UTC')->addMinutes(90)->toDateTimeString(),
        ]);
    }
    $ids = [];
    foreach (['GK','GK','DEF','DEF','DEF','DEF','DEF','MID','MID','MID','MID','MID','FWD','FWD','FWD','MID','MID','MID','MID','MID'] as $i => $position) {
        $ids[] = DB::table('players')->insertGetId([
            'season_id' => $season, 'club_id' => $club, 'source_id' => 'P'.$i, 'name' => 'Synthetic '.$i,
            'position' => $position, 'price' => '6.00', 'status' => 'active',
        ]);
    }
    $payload = [
        'season_id' => $season, 'gameweek_id' => $weeks[0], 'expected_version' => 0, 'player_ids' => array_slice($ids, 0, 15),
        'starter_ids' => array_map(fn ($i) => $ids[$i], [0,2,3,4,7,8,9,10,12,13,14]),
        'reserve_keeper_id' => $ids[1], 'outfield_bench_ids' => [$ids[5],$ids[6],$ids[11]],
        'captain_id' => $ids[0], 'vice_captain_id' => $ids[2],
    ];
    $replace = function (array $base, array $pairs, int $week, int $version) {
        $map = array_column($pairs, 'incoming_player_id', 'outgoing_player_id');
        foreach (['player_ids', 'starter_ids', 'outfield_bench_ids'] as $field) {
            $base[$field] = array_map(fn ($id) => $map[$id] ?? $id, $base[$field]);
        }
        return array_replace($base, ['replacements' => $pairs, 'gameweek_id' => $week, 'expected_version' => $version]);
    };
    $pair = fn ($out, $in) => ['outgoing_player_id' => $ids[$out], 'incoming_player_id' => $ids[$in]];
    $this->withToken($token)->postJson('/api/v1/transfers/preview', [])->assertServiceUnavailable();
    if ($local) {
        app()->instance('env', 'local');
        config(['app.debug' => true, 'app.url' => 'http://localhost:8001',
            'fantasy.local_synthetic_squad_season_id' => $season]);
        $this->getJson("/api/v1/squad?season_id=$season")->assertServiceUnavailable();
        DB::table('competitions')->where('id', $competition)->update(['is_synthetic' => true]);
        $this->getJson("/api/v1/squad?season_id=$season")->assertServiceUnavailable();
        DB::table('seasons')->where('id', $season)->update(['is_synthetic' => true]);
    } else {
        config(['fantasy.initial_squad_persistence' => true]);
    }
    $this->putJson('/api/v1/squad', $payload)->assertOk();
    $next = $replace($payload, [$pair(7,15)], $weeks[1], 0);
    $this->postJson('/api/v1/transfers/preview', $next)->assertConflict(); // first round still unlocked
    $this->travelTo(now()->setDate(2027, 1, 3)->setTime(12, 0, 0));

    // Invalid explicit pairing, and no writes on a successful preview.
    $this->postJson('/api/v1/transfers/preview', array_replace($next, ['replacements' => [$pair(2,15)]]))
        ->assertUnprocessable()->assertJsonValidationErrors('replacements');
    $preview = $this->postJson('/api/v1/transfers/preview', $next)->assertOk()
        ->assertJsonPath('data.free_transfers_start', 2)->assertJsonPath('data.free_transfers_remaining', 1)
        ->assertJsonPath('data.batch_deduction', 0)->json('data.preview_hash');
    $this->assertDatabaseCount('squad_gameweeks', 1);
    $this->assertDatabaseCount('transfer_batches', 0);
    $commit = $next + ['preview_hash' => $preview, 'idempotency_key' => (string) Str::uuid()];
    $this->postJson('/api/v1/transfers', array_replace($commit, ['preview_hash' => str_repeat('a',64)]))->assertConflict();
    $response = $this->postJson('/api/v1/transfers', $commit)->assertOk()
        ->assertJsonPath('data.version', 1)->assertJsonPath('data.transfer_count', 1)
        ->assertJsonPath('data.free_transfers_remaining', 1)->json('data');
    $this->postJson('/api/v1/transfers', $commit)->assertOk()->assertJsonPath('data', $response);
    $this->postJson('/api/v1/transfers', array_replace($commit, ['captain_id' => $ids[2]]))->assertConflict();
    $this->assertDatabaseCount('transfer_batches', 1);
    $this->assertDatabaseCount('squad_gameweeks', 2);
    $this->assertDatabaseCount('squad_players', 30);

    $captain = ['season_id' => $season, 'gameweek_id' => $weeks[1], 'expected_version' => 1,
        'captain_id' => $ids[2], 'vice_captain_id' => $ids[0]];
    $this->putJson('/api/v1/squad/captain', $captain)->assertOk()->assertJsonPath('data.version', 2)
        ->assertJsonPath('data.transfer_count', 1)->assertJsonPath('data.free_transfers_remaining', 1);
    $this->putJson('/api/v1/squad/captain', $captain)->assertConflict();
    Auth::forgetGuards();
    $this->withToken($otherToken)->postJson('/api/v1/transfers', $commit)->assertConflict();
    $this->getJson("/api/v1/squad?season_id=$season")->assertOk()->assertJsonPath('data', null);
    Auth::forgetGuards();
    $this->withToken($token);

    // The saved round stays historical, and an exact retry after its deadline is read-only.
    $this->travelTo(now()->setDate(2027, 1, 4)->setTime(12, 0, 0));
    $this->postJson('/api/v1/transfers', $commit)->assertOk()->assertJsonPath('data', $response);
    $this->putJson('/api/v1/squad/captain', array_replace($captain, ['expected_version' => 2]))->assertConflict();
    $third = $replace(array_replace($next, ['captain_id' => $ids[2], 'vice_captain_id' => $ids[0]]),
        [$pair(8,16),$pair(9,17)], $weeks[2], 0);
    $preview = $this->postJson('/api/v1/transfers/preview', $third)->assertOk()
        ->assertJsonPath('data.free_transfers_start', 3)->assertJsonPath('data.free_transfers_remaining', 1)
        ->assertJsonPath('data.batch_deduction', 0)->json('data.preview_hash');
    $this->postJson('/api/v1/transfers', $third + ['preview_hash' => $preview, 'idempotency_key' => (string) Str::uuid()])
        ->assertOk()->assertJsonPath('data.transfer_count', 2);
    $extra = $replace($third, [$pair(10,18),$pair(11,19)], $weeks[2], 1);
    $preview = $this->postJson('/api/v1/transfers/preview', $extra)->assertOk()
        ->assertJsonPath('data.batch_deduction', 4)->assertJsonPath('data.free_transfers_remaining', 0)->json('data.preview_hash');
    $last = $extra + ['preview_hash' => $preview, 'idempotency_key' => (string) Str::uuid()];
    $this->postJson('/api/v1/transfers', $last)->assertOk()->assertJsonPath('data.transfer_count', 4)
        ->assertJsonPath('data.transfer_deduction', 4)->assertJsonPath('data.free_transfers_remaining', 0);
    $this->getJson("/api/v1/squad?season_id=$season&gameweek_id={$weeks[0]}")->assertOk()
        ->assertJsonPath('data.version', 1)->assertJsonPath('data.transfer_count', 0);
    $this->getJson("/api/v1/squad?season_id=$season")->assertOk()->assertJsonPath('data.gameweek_id', $weeks[2]);
    $this->assertDatabaseCount('squad_gameweeks', 3);
    $this->assertDatabaseCount('squad_players', 45);
    $this->assertDatabaseCount('transfer_batches', 3);
    $this->travelTo(now()->setTime(12,15,0));
    $this->postJson('/api/v1/transfers/preview', array_replace($extra, ['expected_version' => 2]))->assertConflict();
    $this->travelBack();
})->with([false, true]);
