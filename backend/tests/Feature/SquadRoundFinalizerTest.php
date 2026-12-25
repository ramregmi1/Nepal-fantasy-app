<?php

use App\Models\User;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;

it('finalizes missed closed rounds once, leaves open rounds untouched and preserves late entry and history', function () {
    $this->travelTo(now()->setDate(2027, 1, 2)->setTime(12, 0, 0));
    $user = User::factory()->create();
    $token = $user->createToken('mobile:transfer', ['mobile'])->plainTextToken;
    $otherToken = User::factory()->create()->createToken('mobile:other', ['mobile'])->plainTextToken;
    $competition = DB::table('competitions')->insertGetId(['name' => 'Synthetic transfer league']);
    $season = DB::table('seasons')->insertGetId(['competition_id' => $competition, 'name' => 'Synthetic season']);
    $club = DB::table('clubs')->insertGetId(['season_id' => $season, 'name' => 'Synthetic club', 'source_id' => 'A']);
    $weeks = [];
    for ($day = 2; $day <= 7; $day++) {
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
    $this->artisan('squads:finalize-deadlines')->assertExitCode(1);
    config(['fantasy.initial_squad_persistence' => true]);
    $initial = $this->withToken($token)->putJson('/api/v1/squad', $payload)->assertOk()->json('data');
    $this->artisan('squads:finalize-deadlines')->assertExitCode(0);
    $this->assertDatabaseCount('squad_gameweeks', 1);

    // Change captain before the initial cutoff; the carried lineup must reflect that choice.
    $captain = ['season_id' => $season, 'gameweek_id' => $weeks[0], 'expected_version' => 1,
        'captain_id' => $ids[2], 'vice_captain_id' => $ids[0]];
    $initial = $this->putJson('/api/v1/squad/captain', $captain)->assertOk()->json('data');
    $this->travelTo(now()->setDate(2027, 1, 4)->setTime(12, 0, 0));
    Auth::forgetGuards();
    $this->withToken($otherToken)->putJson('/api/v1/squad', array_replace($payload, ['gameweek_id' => $weeks[2]]))->assertOk();
    Auth::forgetGuards();
    $this->withToken($token);
    $next = array_replace($payload, ['gameweek_id' => $weeks[2], 'replacements' => [],
        'captain_id' => $ids[2], 'vice_captain_id' => $ids[0]]);
    // Neither restore nor preview can write missed rounds.
    $this->postJson('/api/v1/transfers/preview', $next)->assertConflict();
    $this->getJson("/api/v1/squad?season_id=$season")->assertOk()->assertJsonPath('data.gameweek_id', $weeks[0]);
    $this->assertDatabaseCount('squad_gameweeks', 2);
    $this->artisan('squads:finalize-deadlines', ['--season' => $season])->assertExitCode(0);
    $this->assertDatabaseCount('squad_gameweeks', 3);
    $historical = $this->getJson("/api/v1/squad?season_id=$season&gameweek_id={$weeks[0]}")->assertOk()->json('data');
    expect($historical)->toBe(array_replace($initial, ['locked' => true]));
    $second = $this->getJson("/api/v1/squad?season_id=$season&gameweek_id={$weeks[1]}")->assertOk()
        ->assertJsonPath('data.locked', true)->assertJsonPath('data.version', 1)
        ->assertJsonPath('data.free_transfers_start', 2)->assertJsonPath('data.free_transfers_remaining', 2)
        ->assertJsonPath('data.transfer_count', 0)->assertJsonPath('data.transfer_deduction', 0)->json('data');
    foreach (['players', 'starter_ids', 'outfield_bench_ids', 'captain_id', 'vice_captain_id', 'cost_half_credits'] as $field) {
        expect($second[$field])->toBe($initial[$field]);
    }
    $this->artisan('squads:finalize-deadlines')->assertExitCode(0);
    $this->assertDatabaseCount('squad_gameweeks', 3);
    $this->assertDatabaseCount('transfer_batches', 0);
    $this->postJson('/api/v1/transfers/preview', $next)->assertOk()->assertJsonPath('data.free_transfers_start', 3);
    $this->assertDatabaseCount('squad_gameweeks', 3);

    // At the exact cutoff only the original user's missed third round is created.
    $this->travelTo(now()->setTime(12, 15, 0));
    $this->artisan('squads:finalize-deadlines')->assertExitCode(0);
    $this->assertDatabaseCount('squad_gameweeks', 4);
    $this->getJson("/api/v1/squad?season_id=$season")->assertOk()->assertJsonPath('data.gameweek_id', $weeks[2])
        ->assertJsonPath('data.free_transfers_start', 3)->assertJsonPath('data.free_transfers_remaining', 3)
        ->assertJsonPath('data.locked', true);
    $this->postJson('/api/v1/transfers/preview', $next)->assertConflict();

    // Two consecutive missed rounds, capped carry; the late entrant starts from their own first round.
    $this->travelTo(now()->setDate(2027, 1, 6)->setTime(12, 15, 0));
    $this->artisan('squads:finalize-deadlines')->assertExitCode(0);
    $this->assertDatabaseCount('squad_gameweeks', 8);
    $this->assertDatabaseCount('squad_players', 120);
    $this->getJson("/api/v1/squad?season_id=$season")->assertOk()->assertJsonPath('data.gameweek_id', $weeks[4])
        ->assertJsonPath('data.free_transfers_remaining', 3);
    $before = DB::table('squad_gameweeks')->orderBy('id')->get()->toArray();
    $this->artisan('squads:finalize-deadlines')->assertExitCode(0);
    expect(DB::table('squad_gameweeks')->orderBy('id')->get()->toArray())->toEqual($before);
    Auth::forgetGuards();
    $this->withToken($otherToken)->getJson("/api/v1/squad?season_id=$season&gameweek_id={$weeks[1]}")->assertOk()
        ->assertJsonPath('data', null);
    $this->getJson("/api/v1/squad?season_id=$season&gameweek_id={$weeks[3]}")->assertOk()
        ->assertJsonPath('data.free_transfers_remaining', 2);
    // Deliberate raw schedule corruption: reject without modifying any squad row.
    DB::table('gameweeks')->where('id', $weeks[0])->update(['deadline' => '2027-01-02 12:16:00']);
    $this->artisan('squads:finalize-deadlines')->assertExitCode(1);
    expect(DB::table('squad_gameweeks')->orderBy('id')->get()->toArray())->toEqual($before);
    $this->travelBack();
});
