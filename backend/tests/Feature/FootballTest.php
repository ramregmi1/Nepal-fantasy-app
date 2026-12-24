<?php

use App\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;

beforeEach(function () {
    $this->withoutVite();
    $u = User::factory()->create(['google_id' => '112']);
    DB::table('staff_access')->insert(['email' => $u->email, 'role' => 'admin']);
    $this->actingAs($u);
    $competition = $this->postJson('/admin/competitions', ['name' => 'League'])->assertOk()->json('id');
    $this->year = $this->postJson('/admin/seasons', ['name' => 'Winter', 'competition_id' => $competition])->assertOk()->json('id');
    $this->scope = ['season_id' => $this->year];
});
it('previews, imports twice and rejects bad rows atomically', function () {
    $csv = file_get_contents(public_path('roster.csv'));
    $send = fn ($text, $confirm) => $this->post('/admin/roster', $this->scope + ['confirm' => $confirm, 'file' => UploadedFile::fake()->createWithContent('input.csv', $text)], ['Accept' => 'application/json']);
    $send($csv, 0)->assertOk()->assertJsonPath('players', 3);
    $this->assertDatabaseCount('clubs', 0);
    $send($csv."BAD,Bad,B1,Broken,XX,4,active\n", 1)->assertUnprocessable();
    $this->assertDatabaseCount('players', 0);
    $send($csv, 1)->assertOk();
    $send(str_replace('5.50', '7.00', $csv), 1)->assertOk();
    $this->assertDatabaseCount('clubs', 2)->assertDatabaseCount('players', 3)->assertDatabaseHas('players', ['source_id' => 'K01', 'price' => 7]);
});
it('validates season membership, edits records and round trips Nepal time', function () {
    $add = fn ($t, $values) => $this->postJson('/admin/'.$t, $this->scope + $values)->assertOk()->json('id');
    $home = $add('clubs', ['source_id' => 'A', 'name' => 'Alpha']);
    $away = $add('clubs', ['source_id' => 'B', 'name' => 'Beta']);
    $add("clubs/$away", ['source_id' => 'B', 'name' => 'Beta United']);
    $add('players', ['name' => 'Player', 'club_id' => $home, 'source_id' => 'P1', 'price' => 4, 'position' => 'MID', 'status' => 'active']);
    $week = $add('gameweeks', ['name' => 'Opening', 'deadline' => '2027-01-01T18:00']);
    $this->assertDatabaseHas('gameweeks', ['deadline' => '2027-01-01 12:15:00']);
    $match = ['home_id' => $home, 'gameweek_id' => $week, 'kickoff' => '2027-01-01T19:00'];
    $this->postJson('/admin/fixtures', $this->scope + $match + ['away_id' => $home])->assertUnprocessable();
    $other = DB::table('seasons')->insertGetId(['name' => 'Other', 'competition_id' => DB::table('competitions')->value('id')]);
    $this->postJson('/admin/fixtures', ['season_id' => $other] + $match + ['away_id' => $away])->assertUnprocessable();
    $add('fixtures', $match + ['away_id' => $away]);
    $this->get('/admin')->assertOk()->assertSee('2027-01-01T18:00')->assertSee('Beta United');
});
it('limits operators to reading setup', function () {
    DB::table('staff_access')->update(['role' => 'operator']);
    $this->get('/admin')->assertOk();
    $this->postJson('/admin/competitions',['name' => 'Blocked'])->assertForbidden();
    $this->postJson('/admin/roster')->assertForbidden();
});
