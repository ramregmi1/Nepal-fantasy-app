<?php

use App\Models\User;
use App\Modules\Squads\InitialSquadService;
use Illuminate\Support\Facades\DB;

it('fails closed for non-local environments, unmarked seasons, unrelated seasons and a non-loopback URL', function () {
    $c = DB::table('competitions')->insertGetId(['name' => 'Synthetic local', 'is_synthetic' => true]);
    $s = DB::table('seasons')->insertGetId(['competition_id' => $c, 'name' => 'Local pilot', 'is_synthetic' => true]);
    $other = DB::table('seasons')->insertGetId(['competition_id' => $c, 'name' => 'Other', 'is_synthetic' => true]);
    config(['fantasy.local_synthetic_squad_season_id' => $s, 'app.debug' => true, 'app.url' => 'http://localhost:8001']);
    $token = User::factory()->create()->createToken('mobile:local', ['mobile'])->plainTextToken;
    $this->withToken($token);
    app()->instance('env', 'production');
    expect(InitialSquadService::enabledForSeason($s))->toBeFalse();
    $this->getJson("/api/v1/squad?season_id=$s")->assertServiceUnavailable();
    app()->instance('env', 'local');
    expect(InitialSquadService::enabledForSeason($s))->toBeTrue();
    $this->getJson("/api/v1/squad?season_id=$s")->assertOk()->assertJsonPath('data', null);
    $this->getJson("/api/v1/squad?season_id=$other")->assertServiceUnavailable();
    $this->putJson('/api/v1/squad', ['season_id' => $other, 'expected_version' => 0])->assertServiceUnavailable();
    config(['app.url' => 'https://staging.example.invalid']);
    expect(InitialSquadService::enabledForSeason($s))->toBeFalse();
    config(['app.url' => 'http://localhost:8001', 'app.debug' => false]);
    expect(InitialSquadService::enabledForSeason($s))->toBeFalse();
    config(['app.debug' => true, 'fantasy.local_synthetic_squad_season_id' => null]);
    expect(InitialSquadService::enabledForSeason($s))->toBeFalse();
    $this->assertDatabaseCount('squads', 0);
});
