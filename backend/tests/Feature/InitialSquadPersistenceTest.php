<?php

use App\Models\User;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;

it('saves and restores an initial selection only in the explicitly enabled test environment', function () {
    $this->travelTo(now()->setDate(2027, 1, 2)->setTime(12, 0, 0));
    $user = User::factory()->create();
    $otherUser = User::factory()->create();
    $token = $user->createToken('mobile:initial', ['mobile'])->plainTextToken;
    $otherToken = $otherUser->createToken('mobile:other', ['mobile'])->plainTextToken;
    $competition = DB::table('competitions')->insertGetId(['name' => 'Synthetic initial squad']);
    $season = DB::table('seasons')->insertGetId(['competition_id' => $competition, 'name' => 'Synthetic season']);
    $club = DB::table('clubs')->insertGetId(['season_id' => $season, 'name' => 'Synthetic club', 'source_id' => 'A']);
    DB::table('gameweeks')->insert(['season_id' => $season, 'name' => 'Past week', 'deadline' => '2027-01-01 12:15:00']);
    $week = DB::table('gameweeks')->insertGetId(['season_id' => $season, 'name' => 'First eligible week', 'deadline' => '2027-01-02 12:15:00']);
    $later = DB::table('gameweeks')->insertGetId(['season_id' => $season, 'name' => 'Later round', 'deadline' => '2027-01-03 12:15:00']);
    $away = DB::table('clubs')->insertGetId(['season_id' => $season, 'name' => 'Synthetic away', 'source_id' => 'B']);
    foreach (DB::table('gameweeks')->where('season_id', $season)->get() as $scheduled) {
        DB::table('fixtures')->insert([
            'season_id' => $season, 'gameweek_id' => $scheduled->id, 'home_id' => $club, 'away_id' => $away,
            'kickoff' => \Carbon\CarbonImmutable::parse($scheduled->deadline, 'UTC')->addMinutes(90)->toDateTimeString(),
        ]);
    }
    $ids = [];
    foreach (['GK','GK','DEF','DEF','DEF','DEF','DEF','MID','MID','MID','MID','MID','FWD','FWD','FWD'] as $i => $position) {
        $ids[] = DB::table('players')->insertGetId([
            'season_id' => $season, 'club_id' => $club, 'source_id' => 'P'.$i, 'name' => 'Synthetic '.$i,
            'position' => $position, 'price' => $i === 0 ? '9.00' : '6.50', 'status' => $i === 7 ? 'injured' : 'active',
        ]);
    }
    $payload = [
        'season_id' => $season, 'gameweek_id' => $week, 'expected_version' => 0, 'player_ids' => $ids,
        'starter_ids' => array_map(fn ($i) => $ids[$i], [0,2,3,4,7,8,9,10,12,13,14]),
        'reserve_keeper_id' => $ids[1], 'outfield_bench_ids' => [$ids[5],$ids[6],$ids[11]],
        'captain_id' => $ids[0], 'vice_captain_id' => $ids[2],
    ];
    $url = "/api/v1/squad?season_id=$season";
    $this->getJson($url)->assertUnauthorized();
    $this->withToken($token);
    $this->putJson('/api/v1/squad', $payload)->assertServiceUnavailable();
    $this->getJson($url)->assertServiceUnavailable();
    $this->assertDatabaseCount('squads', 0);

    config(['fantasy.initial_squad_persistence' => true]);
    $this->getJson($url)->assertOk()->assertJsonPath('data', null);
    $fixture = DB::table('fixtures')->where('gameweek_id', $week)->first();
    DB::table('fixtures')->where('id', $fixture->id)->update(['kickoff' => '2027-01-02 13:44:00']);
    $this->putJson('/api/v1/squad', $payload)->assertConflict();
    DB::table('fixtures')->where('id', $fixture->id)->update(['kickoff' => $fixture->kickoff]);
    $this->putJson('/api/v1/squad', array_replace($payload, ['gameweek_id' => $later]))
        ->assertUnprocessable()->assertJsonValidationErrors('gameweek_id');
    $this->putJson('/api/v1/squad', array_replace($payload, ['captain_id' => $ids[5]]))
        ->assertUnprocessable()->assertJsonValidationErrors('captain');
    $this->assertDatabaseCount('squads', 0);
    $this->putJson('/api/v1/squad', $payload)->assertOk()
        ->assertJsonPath('data.version', 1)->assertJsonPath('data.cost_half_credits', 200)
        ->assertJsonPath('data.remaining_half_credits', 0)->assertJsonPath('data.locked', false)
        ->assertJsonPath('data.deadline_nepal', '2027-01-02T18:00:00+05:45')
        ->assertJsonPath('data.outfield_bench_ids', [$ids[5],$ids[6],$ids[11]]);
    $this->assertDatabaseCount('squads', 1);
    $this->assertDatabaseCount('squad_gameweeks', 1);
    $this->assertDatabaseCount('squad_players', 15);

    $this->putJson('/api/v1/squad', $payload)->assertConflict();
    $updated = array_replace($payload, ['expected_version' => 1, 'captain_id' => $ids[2], 'vice_captain_id' => $ids[0]]);
    $this->putJson('/api/v1/squad', $updated)->assertOk()->assertJsonPath('data.version', 2)
        ->assertJsonPath('data.captain_id', $ids[2]);
    $this->getJson($url)->assertOk()->assertJsonPath('data.version', 2)->assertJsonPath('data.captain_id', $ids[2]);

    Auth::forgetGuards();
    $this->withToken($otherToken)->getJson($url)->assertOk()->assertJsonPath('data', null);
    $this->putJson('/api/v1/squad', $updated)->assertConflict();
    $this->assertDatabaseCount('squads', 1);
    Auth::forgetGuards();
    $this->withToken($token);
    $updated['expected_version'] = 2;
    $this->putJson('/api/v1/squad', array_replace($updated, ['gameweek_id' => $later]))->assertConflict();

    // Staff changes to prices/status cannot rewrite an already saved historical snapshot.
    DB::table('players')->where('id', $ids[0])->update(['price' => '9.50']);
    $this->getJson($url)->assertOk()->assertJsonPath('data.cost_half_credits', 200);
    $this->putJson('/api/v1/squad', $updated)->assertUnprocessable()->assertJsonValidationErrors('budget');
    DB::table('players')->where('id', $ids[0])->update(['price' => '9.00']);

    $this->travelTo(now()->setTime(12, 14, 59));
    $this->putJson('/api/v1/squad', $updated)->assertOk()->assertJsonPath('data.version', 3);
    $updated['expected_version'] = 3;
    $this->travelTo(now()->setTime(12, 15, 0));
    $this->putJson('/api/v1/squad', $updated)->assertConflict();
    $this->getJson($url)->assertOk()->assertJsonPath('data.locked', true)->assertJsonPath('data.version', 3);
    $this->travelTo(now()->setTime(12, 15, 1));
    $this->putJson('/api/v1/squad', $updated)->assertConflict();

    // Admin edit must not silently reopen a round with recorded squads.
    $staff = User::factory()->create(['google_id' => 'synthetic-deadline-staff', 'email_verified_at' => now()]);
    DB::table('staff_access')->insert(['email' => $staff->email, 'role' => 'admin']);
    Auth::forgetGuards();
    $this->actingAs($staff, 'web')->postJson("/admin/gameweeks/$week", [
        'season_id' => $season, 'name' => 'First eligible week', 'deadline' => '2027-01-02T19:00',
    ])->assertUnprocessable()->assertJsonValidationErrors('deadline');
    $fixturePayload = ['season_id' => $season, 'gameweek_id' => $week, 'home_id' => $club, 'away_id' => $away];
    $this->postJson("/admin/fixtures/{$fixture->id}", $fixturePayload + ['kickoff' => '2027-01-02T19:29'])
        ->assertUnprocessable()->assertJsonValidationErrors('kickoff');
    $this->postJson("/admin/fixtures/{$fixture->id}", $fixturePayload + ['kickoff' => '2027-01-03T19:30'])->assertOk();
    $this->assertDatabaseHas('gameweeks', ['id' => $week, 'deadline' => '2027-01-02 12:15:00']);
    $this->postJson("/admin/fixtures/{$fixture->id}", array_replace($fixturePayload, ['gameweek_id' => $later, 'kickoff' => '2027-01-03T20:00']))
        ->assertUnprocessable()->assertJsonValidationErrors('kickoff');
    $this->assertDatabaseHas('fixtures', ['id' => $fixture->id, 'gameweek_id' => $week, 'kickoff' => '2027-01-03 13:45:00']);
    $this->assertDatabaseHas('squad_gameweeks', ['gameweek_id' => $week, 'version' => 3, 'cost_half_credits' => 200]);
    $this->assertDatabaseCount('squad_players', 15);
    $this->travelBack();
});
