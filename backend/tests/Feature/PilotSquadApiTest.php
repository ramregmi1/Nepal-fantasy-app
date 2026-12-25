<?php

use App\Models\User;
use Illuminate\Support\Facades\DB;

it('checks official roster data and full pilot selection while keeping every squad write disabled', function () {
    $user = User::factory()->create();
    $competition = DB::table('competitions')->insertGetId(['name' => 'Synthetic squad API']);
    $season = DB::table('seasons')->insertGetId(['competition_id' => $competition, 'name' => 'Synthetic season']);
    $other = DB::table('seasons')->insertGetId(['competition_id' => $competition, 'name' => 'Other season']);
    $club = DB::table('clubs')->insertGetId(['season_id' => $season, 'name' => 'Synthetic Club', 'source_id' => 'A']);
    $otherClub = DB::table('clubs')->insertGetId(['season_id' => $other, 'name' => 'Other Club', 'source_id' => 'B']);
    $week = DB::table('gameweeks')->insertGetId(['season_id' => $season, 'name' => 'Synthetic round', 'deadline' => now()->addDay()->utc()]);
    $positions = ['GK', 'GK', 'DEF', 'DEF', 'DEF', 'DEF', 'DEF', 'MID', 'MID', 'MID', 'MID', 'MID', 'FWD', 'FWD', 'FWD'];
    $ids = [];
    foreach ($positions as $i => $position) {
        $ids[] = DB::table('players')->insertGetId([
            'season_id' => $season, 'club_id' => $club, 'source_id' => 'P'.$i, 'name' => 'Synthetic '.$i,
            'position' => $position, 'price' => $i === 0 ? '9.00' : '6.50', 'status' => $i === 7 ? 'injured' : 'active',
        ]);
    }
    $foreign = DB::table('players')->insertGetId([
        'season_id' => $other, 'club_id' => $otherClub, 'source_id' => 'F', 'name' => 'Foreign',
        'position' => 'FWD', 'price' => '6.50', 'status' => 'active',
    ]);
    $payload = [
        'season_id' => $season, 'gameweek_id' => $week, 'player_ids' => $ids,
        'starter_ids' => array_map(fn ($i) => $ids[$i], [0,2,3,4,7,8,9,10,12,13,14]),
        'reserve_keeper_id' => $ids[1], 'outfield_bench_ids' => [$ids[5], $ids[6], $ids[11]],
        'captain_id' => $ids[0], 'vice_captain_id' => $ids[2],
    ];
    $this->putJson('/api/v1/squad', $payload)->assertUnauthorized();
    $this->withToken($user->createToken('mobile:squad-test', ['mobile'])->plainTextToken);
    $this->putJson('/api/v1/squad', $payload)->assertServiceUnavailable();
    $this->putJson('/api/v1/squad', array_replace($payload, ['captain_id' => $ids[5]]))
        ->assertUnprocessable()->assertJsonValidationErrors('captain');
    $this->putJson('/api/v1/squad', array_replace($payload, ['vice_captain_id' => $ids[0]]))
        ->assertUnprocessable()->assertJsonValidationErrors('vice_captain');
    $this->putJson('/api/v1/squad', array_replace($payload, ['outfield_bench_ids' => [$ids[2], $ids[6], $ids[11]]]))
        ->assertUnprocessable()->assertJsonValidationErrors('bench');
    $this->putJson('/api/v1/squad', array_replace($payload, ['starter_ids' => array_map(fn ($i) => $ids[$i], [0,1,3,4,7,8,9,10,12,13,14])]))
        ->assertUnprocessable()->assertJsonValidationErrors('formation');
    $badRoster = $ids;
    $badRoster[14] = $foreign;
    $this->putJson('/api/v1/squad', array_replace($payload, ['player_ids' => $badRoster]))
        ->assertUnprocessable()->assertJsonValidationErrors('player_ids');
    $badRoster[14] = $ids[13];
    $this->putJson('/api/v1/squad', array_replace($payload, ['player_ids' => $badRoster]))->assertUnprocessable();

    DB::table('players')->where('id', $ids[0])->update(['price' => '9.50']);
    $this->putJson('/api/v1/squad', $payload + ['price' => '0.00', 'total_cost' => 0])
        ->assertUnprocessable()->assertJsonValidationErrors('budget');
    DB::table('players')->where('id', $ids[0])->update(['price' => '6.25']);
    $this->putJson('/api/v1/squad', $payload)->assertUnprocessable()->assertJsonValidationErrors('price');
    DB::table('players')->where('id', $ids[0])->update(['price' => '9.00', 'position' => 'MID']);
    $this->putJson('/api/v1/squad', $payload)->assertUnprocessable()->assertJsonValidationErrors('position_quotas');
    $this->assertDatabaseCount('players', 16);
});
