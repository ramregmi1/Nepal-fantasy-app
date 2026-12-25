<?php

use App\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;

it('freezes registered prices in the test pilot and applies exact half credits to staff and CSV writes', function () {
    $this->withoutVite();
    $staff = User::factory()->create(['google_id' => 'synthetic-pilot-price-admin']);
    DB::table('staff_access')->insert(['email' => $staff->email, 'role' => 'admin']);
    $this->actingAs($staff);
    $competition = DB::table('competitions')->insertGetId(['name' => 'Synthetic pilot prices']);
    $season = DB::table('seasons')->insertGetId(['competition_id' => $competition, 'name' => 'Pilot season']);
    $club = DB::table('clubs')->insertGetId(['season_id' => $season, 'source_id' => 'A', 'name' => 'Alpha']);
    $player = ['season_id' => $season, 'club_id' => $club, 'source_id' => 'P1', 'name' => 'First', 'position' => 'GK', 'status' => 'active'];
    $id = $this->postJson('/admin/players', $player + ['price' => '4.50'])->assertOk()->json('id');
    // Setup remains editable before the test-only pilot gate is enabled.
    $this->postJson("/admin/players/$id", $player + ['price' => '5.50'])->assertOk();
    config(['fantasy.initial_squad_persistence' => true]);
    $this->postJson("/admin/players/$id", $player + ['price' => '6.00'])
        ->assertUnprocessable()->assertJsonValidationErrors('price');
    $this->postJson("/admin/players/$id", $player + ['price' => '5.25'])
        ->assertUnprocessable()->assertJsonValidationErrors('price');
    $this->postJson("/admin/players/$id", array_replace($player, ['price' => 5.5, 'status' => 'injured']))->assertOk();
    $this->assertDatabaseHas('players', ['id' => $id, 'price' => 5.5, 'status' => 'injured']);
    // New registration must use exact half credits; the price then freezes immediately.
    $new = array_replace($player, ['source_id' => 'P2', 'name' => 'Second', 'position' => 'MID']);
    $this->postJson('/admin/players', $new + ['price' => '4.25'])->assertUnprocessable()->assertJsonValidationErrors('price');
    $second = $this->postJson('/admin/players', $new + ['price' => '4.00'])->assertOk()->json('id');
    $this->postJson("/admin/players/$second", $new + ['price' => '4.50'])->assertUnprocessable()->assertJsonValidationErrors('price');

    $header = "club_id,club_name,player_id,player_name,position,price,status\n";
    $send = fn ($csv, $confirm) => $this->post('/admin/roster', [
        'season_id' => $season, 'confirm' => $confirm,
        'file' => UploadedFile::fake()->createWithContent('synthetic.csv', $header.$csv),
    ], ['Accept' => 'application/json']);
    $valid = "A,Alpha,P1,First Updated,GK,5.5,active\nB,Beta,P3,Third,DEF,6.50,active\n";
    $invalid = $valid."A,Alpha,P2,Second,MID,4.50,active\n";
    $send($invalid, 0)->assertUnprocessable()->assertJsonValidationErrors('file');
    $send($invalid, 1)->assertUnprocessable()->assertJsonValidationErrors('file');
    $send("B,Beta,P3,Third,DEF,6.25,active\n", 0)->assertUnprocessable()->assertJsonValidationErrors('file');
    $send("B,Beta,P3,Third,DEF,6.25,active\n", 1)->assertUnprocessable()->assertJsonValidationErrors('file');
    $this->assertDatabaseCount('players', 2)->assertDatabaseCount('clubs', 1);
    $this->assertDatabaseHas('players', ['id' => $id, 'name' => 'First', 'price' => 5.5, 'status' => 'injured']);
    $send($valid, 0)->assertOk()->assertJsonPath('players', 2);
    $this->assertDatabaseCount('players', 2)->assertDatabaseCount('clubs', 1);
    $send($valid, 1)->assertOk();
    $send($valid, 1)->assertOk();
    $this->assertDatabaseCount('players', 3)->assertDatabaseCount('clubs', 2);
    $this->assertDatabaseHas('players', ['id' => $id, 'name' => 'First Updated', 'price' => 5.5, 'status' => 'active']);
    $this->assertDatabaseHas('players', ['source_id' => 'P3', 'price' => 6.5]);

    // A preview with a new price cannot reserve a future right to reprice. A new
    // concurrent registration between preview and confirmation is rechecked.
    $pending = "B,Beta,P4,Fourth,FWD,7.50,active\n";
    $send($pending, 0)->assertOk();
    $send("B,Beta,P4,Fourth,FWD,7.00,active\n", 1)->assertOk();
    $send($pending, 1)->assertUnprocessable()->assertJsonValidationErrors('file');
    $this->assertDatabaseHas('players', ['source_id' => 'P4', 'price' => 7]);

    // Same source code in a separate season has its own registered price.
    $other = DB::table('seasons')->insertGetId(['competition_id' => $competition, 'name' => 'Other season']);
    $otherClub = DB::table('clubs')->insertGetId(['season_id' => $other, 'source_id' => 'A', 'name' => 'Alpha']);
    $this->postJson('/admin/players', array_replace($player, ['season_id' => $other, 'club_id' => $otherClub, 'price' => '8.00']))->assertOk();
    $this->assertDatabaseHas('players', ['season_id' => $other, 'source_id' => 'P1', 'price' => 8]);
    $this->assertDatabaseHas('players', ['season_id' => $season, 'source_id' => 'P1', 'price' => 5.5]);
});
