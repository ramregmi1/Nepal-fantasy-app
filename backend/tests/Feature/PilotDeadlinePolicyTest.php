<?php

use App\Models\User;
use Illuminate\Support\Facades\DB;

it('derives the earliest fixture cutoff in UTC and rejects reopening an expired unsaved gameweek', function () {
    $this->travelTo(now()->setDate(2027, 1, 2)->setTime(10, 0, 0));
    $this->withoutVite();
    config(['fantasy.initial_squad_persistence' => true]);
    $staff = User::factory()->create(['google_id' => 'synthetic-deadline-admin']);
    DB::table('staff_access')->insert(['email' => $staff->email, 'role' => 'admin']);
    $this->actingAs($staff);
    $competition = DB::table('competitions')->insertGetId(['name' => 'Synthetic schedule']);
    $season = DB::table('seasons')->insertGetId(['competition_id' => $competition, 'name' => 'Pilot']);
    $clubs = [];
    foreach (['A','B','C','D'] as $code) {
        $clubs[] = DB::table('clubs')->insertGetId(['season_id' => $season, 'name' => $code, 'source_id' => $code]);
    }
    $week = $this->postJson('/admin/gameweeks', ['season_id' => $season, 'name' => 'Round 1', 'deadline' => '2027-01-02T18:00'])->assertOk()->json('id');
    $secondWeek = $this->postJson('/admin/gameweeks', ['season_id' => $season, 'name' => 'Round 2', 'deadline' => '2027-01-03T18:00'])->assertOk()->json('id');
    $one = ['season_id' => $season, 'gameweek_id' => $week, 'home_id' => $clubs[0], 'away_id' => $clubs[1]];
    $two = ['season_id' => $season, 'gameweek_id' => $week, 'home_id' => $clubs[2], 'away_id' => $clubs[3]];
    $first = $this->postJson('/admin/fixtures', $one + ['kickoff' => '2027-01-02T20:00'])->assertOk()->json('id');
    $this->assertDatabaseHas('gameweeks', ['id' => $week, 'deadline' => '2027-01-02 12:45:00']);
    $second = $this->postJson('/admin/fixtures', $two + ['kickoff' => '2027-01-02T19:30'])->assertOk()->json('id');
    $this->assertDatabaseHas('gameweeks', ['id' => $week, 'deadline' => '2027-01-02 12:15:00']);
    $this->postJson("/admin/gameweeks/$week", ['season_id' => $season, 'name' => 'Round 1', 'deadline' => '2027-01-02T18:01'])
        ->assertUnprocessable()->assertJsonValidationErrors('deadline');
    $this->postJson("/admin/fixtures/$second", $two + ['kickoff' => '2027-01-02T17:00'])->assertUnprocessable()
        ->assertJsonValidationErrors('kickoff');
    $this->assertDatabaseHas('fixtures', ['id' => $second, 'kickoff' => '2027-01-02 13:45:00']);
    $this->postJson("/admin/fixtures/$second", $two + ['kickoff' => '2027-01-02T21:00'])->assertOk();
    $this->assertDatabaseHas('gameweeks', ['id' => $week, 'deadline' => '2027-01-02 12:45:00']);
    $this->postJson("/admin/fixtures/$second", array_replace($two, ['gameweek_id' => $secondWeek, 'kickoff' => '2027-01-03T19:30']))->assertOk();
    $this->postJson("/admin/fixtures/$first", array_replace($one, ['gameweek_id' => $secondWeek, 'kickoff' => '2027-01-03T20:00']))
        ->assertUnprocessable()->assertJsonValidationErrors('gameweek_id');
    $this->assertDatabaseHas('fixtures', ['id' => $first, 'gameweek_id' => $week]);
    // Cutoff is reached with no squads: cannot move or reopen it.
    $this->travelTo(now()->setTime(12, 45, 0));
    $this->postJson("/admin/gameweeks/$week", ['season_id' => $season, 'name' => 'Round 1', 'deadline' => '2027-01-02T19:00'])
        ->assertUnprocessable()->assertJsonValidationErrors('deadline');
    $this->postJson("/admin/fixtures/$first", $one + ['kickoff' => '2027-01-02T19:59'])->assertUnprocessable()->assertJsonValidationErrors('kickoff');
    $this->postJson("/admin/fixtures/$first", $one + ['kickoff' => '2027-01-02T21:00'])->assertOk();
    $this->assertDatabaseHas('gameweeks', ['id' => $week, 'deadline' => '2027-01-02 12:45:00']);
    $this->postJson('/admin/gameweeks', ['season_id' => $season, 'name' => 'Past', 'deadline' => '2027-01-02T18:30'])
        ->assertUnprocessable()->assertJsonValidationErrors('deadline');
    $this->travelBack();
});
