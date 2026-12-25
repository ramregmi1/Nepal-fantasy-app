<?php

use App\Models\User;
use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;

beforeEach(function () {
    $this->travelTo(CarbonImmutable::parse('2026-12-25 12:41:17', 'UTC'));
    $competition = DB::table('competitions')->insertGetId(['name' => 'SYNTHETIC schedule league']);
    $this->season = DB::table('seasons')->insertGetId(['competition_id' => $competition, 'name' => 'SYNTHETIC season']);
    $this->otherSeason = DB::table('seasons')->insertGetId(['competition_id' => $competition, 'name' => 'SYNTHETIC other season']);
    $this->emptySeason = DB::table('seasons')->insertGetId(['competition_id' => $competition, 'name' => 'SYNTHETIC empty season']);
    foreach ([$this->season, $this->otherSeason] as $season) {
        $clubs = [];
        foreach (['A', 'B', 'C', 'D'] as $name) {
            $clubs[] = DB::table('clubs')->insertGetId(['season_id' => $season, 'name' => 'SYNTHETIC Club '.$name, 'source_id' => $name]);
        }
        $week = DB::table('gameweeks')->insertGetId(['season_id' => $season, 'name' => 'SYNTHETIC Gameweek 1', 'deadline' => '2026-12-25 10:45:00']);
        $first = DB::table('fixtures')->insertGetId(['season_id' => $season, 'gameweek_id' => $week, 'home_id' => $clubs[0], 'away_id' => $clubs[1], 'kickoff' => '2026-12-25 12:15:00']);
        $second = DB::table('fixtures')->insertGetId(['season_id' => $season, 'gameweek_id' => $week, 'home_id' => $clubs[2], 'away_id' => $clubs[3], 'kickoff' => '2026-12-25 13:15:00']);
        if ($season === $this->season) {
            $this->week = $week;
            $this->first = $first;
            $this->second = $second;
            $this->clubs = $clubs;
        } else {
            $this->otherWeek = $week;
        }
    }
    $this->token = User::factory()->create()->createToken('mobile:schedule', ['mobile'])->plainTextToken;
});

it('keeps both fixtures visible after a deadline expires without changing the current gameweek or stored schedule', function () {
    $this->withToken($this->token);
    $season = $this->season;
    $beforeWeeks = DB::table('gameweeks')->orderBy('id')->get()->all();
    $beforeFixtures = DB::table('fixtures')->orderBy('id')->get()->all();
    $this->getJson("/api/v1/gameweeks/current?season_id=$season")->assertOk()->assertExactJson(['data' => null]);
    $this->getJson("/api/v1/gameweeks?season_id=$season")->assertOk()
        ->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $this->week)
        ->assertJsonPath('data.0.deadline', '2026-12-25T10:45:00+00:00')
        ->assertJsonPath('data.0.deadline_nepal', '2026-12-25T16:30:00+05:45')
        ->assertJsonPath('data.0.deadline_status', 'locked');
    $this->getJson("/api/v1/fixtures?season_id=$season")->assertOk()
        ->assertJsonCount(2, 'data')->assertJsonPath('meta.total', 2)
        ->assertJsonPath('data.0.id', $this->first)->assertJsonPath('data.0.kickoff_status', 'kickoff_passed')
        ->assertJsonPath('data.0.kickoff_nepal', '2026-12-25T18:00:00+05:45')
        ->assertJsonPath('data.0.home.id', $this->clubs[0])->assertJsonPath('data.0.away.name', 'SYNTHETIC Club B')
        ->assertJsonPath('data.1.id', $this->second)->assertJsonPath('data.1.kickoff_status', 'upcoming')
        ->assertJsonPath('data.1.kickoff', '2026-12-25T13:15:00+00:00')
        ->assertJsonPath('data.1.gameweek_id', $this->week)->assertJsonPath('data.1.gameweek.deadline_status', 'locked');
    $this->getJson("/api/v1/fixtures?season_id=$season&kickoff_status=upcoming&gameweek_id=$this->week")->assertOk()
        ->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $this->second);
    $this->getJson("/api/v1/fixtures?season_id=$season&kickoff_status=kickoff_passed")->assertOk()
        ->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $this->first);
    $this->getJson("/api/v1/gameweeks/current?season_id=$season")->assertOk()->assertExactJson(['data' => null]);
    expect(DB::table('gameweeks')->orderBy('id')->get()->all())->toEqual($beforeWeeks);
    expect(DB::table('fixtures')->orderBy('id')->get()->all())->toEqual($beforeFixtures);
    $this->assertDatabaseCount('squads', 0);
    $this->assertDatabaseCount('transfer_batches', 0);
});

it('classifies exact deadline and kickoff boundaries and paginates deterministically across equal times', function () {
    $this->withToken($this->token);
    $season = $this->season;
    $future = DB::table('gameweeks')->insertGetId(['season_id' => $season, 'name' => 'SYNTHETIC Gameweek 2', 'deadline' => '2026-12-26 10:45:00']);
    $tie = DB::table('gameweeks')->insertGetId(['season_id' => $season, 'name' => 'SYNTHETIC Gameweek tie', 'deadline' => '2026-12-26 10:45:00']);
    $this->travelTo(CarbonImmutable::parse('2026-12-25 10:44:59', 'UTC'));
    $this->getJson("/api/v1/gameweeks/current?season_id=$season")->assertOk()->assertJsonPath('data.id', $this->week);
    $this->getJson("/api/v1/gameweeks?season_id=$season&deadline_status=open")->assertOk()->assertJsonCount(3, 'data');
    $this->travelTo(CarbonImmutable::parse('2026-12-25 10:45:00', 'UTC'));
    $this->getJson("/api/v1/gameweeks/current?season_id=$season")->assertOk()->assertJsonPath('data.id', $future);
    $this->getJson("/api/v1/gameweeks?season_id=$season&deadline_status=locked")->assertOk()
        ->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $this->week);
    $this->getJson("/api/v1/gameweeks?season_id=$season&deadline_status=open&per_page=1&page=2")->assertOk()
        ->assertJsonPath('data.0.id', $tie)->assertJsonPath('meta.current_page', 2)->assertJsonPath('meta.last_page', 2)
        ->assertJsonPath('meta.per_page', 1)->assertJsonPath('meta.total', 2);
    $this->travelTo(CarbonImmutable::parse('2026-12-25 12:15:00', 'UTC'));
    $this->getJson("/api/v1/fixtures?season_id=$season&kickoff_status=kickoff_passed")->assertOk()
        ->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $this->first);
    // Equal kickoff time, stable ID order.
    $third = DB::table('fixtures')->insertGetId(['season_id' => $season, 'gameweek_id' => $this->week,
        'home_id' => $this->clubs[0], 'away_id' => $this->clubs[2], 'kickoff' => '2026-12-25 13:15:00']);
    $this->getJson("/api/v1/fixtures?season_id=$season&per_page=1&page=2")->assertOk()->assertJsonPath('data.0.id', $this->second);
    $this->getJson("/api/v1/fixtures?season_id=$season&per_page=1&page=3")->assertOk()->assertJsonPath('data.0.id', $third)
        ->assertJsonPath('meta.total', 3);
    $this->getJson("/api/v1/fixtures?season_id=$season&per_page=1&page=4")->assertOk()->assertJsonCount(0, 'data');
});

it('validates season scope, filter values and pagination and returns an empty schedule normally', function () {
    $this->withToken($this->token);
    foreach (['fixtures', 'gameweeks'] as $path) {
        $this->getJson("/api/v1/$path")->assertUnprocessable()->assertJsonValidationErrors('season_id');
        $this->getJson("/api/v1/$path?season_id=999999")->assertUnprocessable()->assertJsonValidationErrors('season_id');
        $this->getJson("/api/v1/$path?season_id=$this->season&per_page=101&page=0")->assertUnprocessable()->assertJsonValidationErrors(['per_page', 'page']);
        $this->getJson("/api/v1/$path?season_id=$this->emptySeason")->assertOk()->assertJsonCount(0, 'data')->assertJsonPath('meta.total', 0);
    }
    $this->getJson("/api/v1/fixtures?season_id=$this->season&gameweek_id=$this->otherWeek")->assertUnprocessable()->assertJsonValidationErrors('gameweek_id');
    $this->getJson("/api/v1/fixtures?season_id=$this->season&kickoff_status=live")->assertUnprocessable()->assertJsonValidationErrors('kickoff_status');
    $this->getJson("/api/v1/gameweeks?season_id=$this->season&deadline_status=finished")->assertUnprocessable()->assertJsonValidationErrors('deadline_status');
});

it('requires real mobile bearer tokens including for locked and historical schedules', function () {
    $user = User::factory()->create();
    $paths = ["/api/v1/fixtures?season_id=$this->season", "/api/v1/gameweeks?season_id=$this->season"];
    foreach ($paths as $path) {
        $this->get($path)->assertUnauthorized()->assertJsonStructure(['message']);
    }
    foreach ([
        $user->createToken('other', ['mobile'])->plainTextToken,
        $user->createToken('mobile:wildcard', ['*'])->plainTextToken,
        $user->createToken('mobile:expired', ['mobile'], now()->subMinute())->plainTextToken,
        'not-a-valid-bearer-token',
    ] as $token) {
        foreach ($paths as $path) {
            Auth::forgetGuards();
            $this->withToken($token)->getJson($path)->assertUnauthorized();
        }
    }
    Auth::forgetGuards();
    $this->withToken($this->token)->getJson($paths[0])->assertOk();
    $this->postJson('/api/v1/auth/logout')->assertNoContent();
    foreach ($paths as $path) {
        Auth::forgetGuards();
        $this->getJson($path)->assertUnauthorized();
    }
});

it('does not accept a staff web session instead of a mobile token', function () {
    $user = User::factory()->create();
    DB::table('staff_access')->insert(['email' => $user->email, 'role' => 'admin']);
    $this->actingAs($user, 'web')->getJson("/api/v1/gameweeks?season_id=$this->season")->assertUnauthorized();
    $this->getJson("/api/v1/fixtures?season_id=$this->season")->assertUnauthorized();
});
