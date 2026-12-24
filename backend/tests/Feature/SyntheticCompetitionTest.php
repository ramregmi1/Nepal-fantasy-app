<?php

use App\Models\User;
use App\Modules\Football\SyntheticCompetition;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;

beforeEach(function () {
    config(['app.url' => 'http://localhost:8000']);
});

it('requires explicit confirmation and refuses nonlocal settings', function () {
    $this->artisan('football:seed-synthetic')->assertExitCode(1);
    config(['app.env' => 'production']);
    $this->artisan('football:seed-synthetic', ['--confirm' => true])->assertExitCode(1);
    $this->assertDatabaseCount('competitions', 0);
});

it('imports the approved synthetic fixture twice without duplicates or deadline changes', function () {
    $other = DB::table('competitions')->insertGetId(['name' => 'Unrelated Test']);
    $this->artisan('football:seed-synthetic', ['--confirm' => true])
        ->expectsOutput('SYNTHETIC local competition ready.')->assertSuccessful();
    $deadline = DB::table('gameweeks')->value('deadline');
    $this->artisan('football:seed-synthetic', ['--confirm' => true])->assertSuccessful();
    $this->assertDatabaseCount('competitions', 2)
        ->assertDatabaseHas('competitions', ['id' => $other, 'name' => 'Unrelated Test'])
        ->assertDatabaseCount('seasons', 1)
        ->assertDatabaseCount('clubs', 4)
        ->assertDatabaseCount('players', 36)
        ->assertDatabaseCount('gameweeks', 1)
        ->assertDatabaseCount('fixtures', 2);
    expect(DB::table('gameweeks')->value('deadline'))->toBe($deadline);
    $kickoff = DB::table('fixtures')->orderBy('kickoff')->value('kickoff');
    expect(CarbonImmutable::parse($deadline, 'UTC')->addMinutes(90)->toDateTimeString())->toBe($kickoff);
    expect(CarbonImmutable::parse($deadline, 'UTC')->isFuture())->toBeTrue();
    expect(DB::table('players')->where('status', 'injured')->count())->toBe(4);
});

it('makes the synthetic roster and future fixtures available through the protected browsing API', function () {
    $this->artisan('football:seed-synthetic', ['--confirm' => true])->assertSuccessful();
    $season = DB::table('seasons')->value('id');
    $user = User::factory()->create();
    $this->withToken($user->createToken('mobile:synthetic-test', ['mobile'])->plainTextToken);
    $this->getJson('/api/v1/competitions')->assertOk()
        ->assertJsonPath('data.0.name', SyntheticCompetition::COMPETITION)
        ->assertJsonPath('data.0.seasons.0.id', $season);
    $this->getJson("/api/v1/gameweeks/current?season_id=$season")->assertOk()
        ->assertJsonPath('data.name', SyntheticCompetition::WEEK)
        ->assertJsonCount(2, 'data.fixtures');
    $this->getJson("/api/v1/players?season_id=$season&per_page=25")->assertOk()
        ->assertJsonPath('meta.total', 36)->assertJsonCount(25, 'data');
    $this->getJson("/api/v1/players?season_id=$season&position=GK")->assertOk()
        ->assertJsonPath('meta.total', 4);
});

it('guards the reserved season against unexpected existing player data', function () {
    $this->artisan('football:seed-synthetic', ['--confirm' => true])->assertSuccessful();
    $season = DB::table('seasons')->value('id');
    $club = DB::table('clubs')->value('id');
    DB::table('players')->insert([
        'season_id' => $season, 'club_id' => $club, 'source_id' => 'UNEXPECTED',
        'name' => 'Unrelated Test Player', 'position' => 'GK', 'price' => 4.5, 'status' => 'active',
    ]);
    $this->artisan('football:seed-synthetic', ['--confirm' => true])->assertExitCode(1);
    $this->assertDatabaseCount('players', 37)->assertDatabaseHas('players', ['source_id' => 'UNEXPECTED']);
});

it('keeps the container fixture identical to the public project sample', function () {
    $fixture = str_replace("\r\n", "\n", file_get_contents(resource_path('fixtures/phase4-synthetic-roster.csv')));
    expect(hash('sha256', $fixture))->toBe(SyntheticCompetition::SHA256);
    $docs = base_path('../docs/phase4-synthetic-roster.csv');
    if (is_file($docs)) {
        expect(str_replace("\r\n", "\n", file_get_contents($docs)))->toBe($fixture);
    }
});
