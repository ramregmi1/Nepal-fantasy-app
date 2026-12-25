<?php

use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

function eventStaff(string $role): User
{
    $user = User::factory()->create(['google_id' => (string) Str::uuid()]);
    DB::table('staff_access')->insert(['email' => $user->email, 'role' => $role]);
    return $user;
}

function eventRow(int $id, string $type, ?int $minute, int $value = 1): array
{
    return ['player_id' => $id, 'type' => $type, 'minute' => $minute, 'value' => $value];
}

beforeEach(function () {
    $this->first = eventStaff('operator');
    $this->second = eventStaff('operator');
    $this->verifier = eventStaff('verifier');
    $this->admin = eventStaff('admin');
    $competition = DB::table('competitions')->insertGetId(['name' => 'SYNTHETIC event league']);
    $season = DB::table('seasons')->insertGetId(['competition_id' => $competition, 'name' => 'Synthetic season']);
    $clubs = [];
    foreach (['Home', 'Away', 'Other'] as $i => $name) {
        $clubs[] = DB::table('clubs')->insertGetId(['season_id' => $season, 'source_id' => 'C'.$i, 'name' => $name]);
    }
    $players = [];
    foreach ($clubs as $i => $club) {
        $players[] = DB::table('players')->insertGetId(['season_id' => $season, 'club_id' => $club,
            'source_id' => 'P'.$i, 'name' => 'Synthetic player '.$i, 'price' => '6.00', 'position' => 'MID', 'status' => 'active']);
    }
    [$this->player, $this->opponent, $this->foreignPlayer] = $players;
    $week = DB::table('gameweeks')->insertGetId(['season_id' => $season, 'name' => 'Round 1', 'deadline' => '2027-01-01 12:00:00']);
    $this->fixture = DB::table('fixtures')->insertGetId(['season_id' => $season, 'gameweek_id' => $week,
        'home_id' => $clubs[0], 'away_id' => $clubs[1], 'kickoff' => '2027-01-01 13:30:00']);
    $this->path = '/admin/fixtures/'.$this->fixture.'/events';
});

it('keeps event entry gated, restricted to staff roles, and scoring rules empty', function () {
    $this->getJson($this->path.'/entry')->assertUnauthorized();
    $this->actingAs($this->first)->getJson($this->path.'/entry')->assertServiceUnavailable();
    $this->postJson($this->path.'/entry', ['events' => []])->assertServiceUnavailable();
    $this->actingAs($this->verifier)->getJson($this->path.'/review')->assertServiceUnavailable();
    config(['fantasy.match_event_entry' => true]);
    $this->actingAs($this->admin)->postJson($this->path.'/entry', ['events' => []])->assertForbidden();
    $this->actingAs($this->verifier)->postJson($this->path.'/entry', ['events' => []])->assertForbidden();
    $this->actingAs($this->first)->getJson($this->path.'/review')->assertForbidden();
    $this->assertDatabaseCount('match_event_batches', 0);
    $this->assertDatabaseCount('scoring_rule_sets', 0);
});

it('compares blind independent unordered submissions as multisets and seals originals', function () {
    config(['fantasy.match_event_entry' => true]);
    $goal = eventRow($this->player, 'goal', 23);
    $minutes = eventRow($this->player, 'minutes_played', null, 90);
    $save = eventRow($this->opponent, 'saves', null, 0);
    $first = [$goal, $goal, $minutes, $save];
    $this->actingAs($this->first)->getJson($this->path.'/entry')->assertOk()->assertJsonCount(2, 'data.roster')
        ->assertJsonPath('data.my_events', null);
    $ack = $this->postJson($this->path.'/entry', ['events' => $first])->assertOk()->json();
    $this->assertDatabaseCount('match_events', 4);
    $this->getJson($this->path.'/entry')->assertOk()->assertJsonPath('data.my_events', $first);
    $this->postJson($this->path.'/entry', ['events' => []])->assertConflict();
    $this->actingAs($this->verifier)->getJson($this->path.'/review')->assertConflict();
    $this->actingAs($this->second)->getJson($this->path.'/entry')->assertOk()->assertJsonPath('data.my_events', null)
        ->assertJsonMissingPath('data.submissions')->assertJsonMissingPath('data.conflicts');
    $this->postJson($this->path.'/entry', ['events' => array_reverse($first)])->assertOk()->assertExactJson($ack);
    $this->assertDatabaseCount('match_event_submissions', 2);
    $this->assertDatabaseCount('event_conflicts', 0);
    $this->assertDatabaseCount('verified_match_events', 0);
    $this->actingAs($this->verifier)->getJson($this->path.'/review')->assertOk()
        ->assertJsonCount(2, 'data.submissions')->assertJsonPath('data.verified', false);
    $this->postJson($this->path.'/finalize')->assertOk()->assertJsonPath('data.verified', true);
    $this->assertDatabaseCount('verified_match_events', 3);
    $this->assertDatabaseHas('verified_match_events', ['occurrences' => 2]);
    $this->assertDatabaseCount('match_events', 8);
    $this->postJson($this->path.'/finalize')->assertConflict();
    $this->actingAs($this->second)->postJson($this->path.'/entry', ['events' => []])->assertConflict();
});

it('resolves missing repeats and changed totals with versioned reasons, preserves both originals and blocks inconsistent totals', function () {
    config(['fantasy.match_event_entry' => true]);
    $goal = eventRow($this->player, 'goal', 30);
    $a = [$goal, $goal, eventRow($this->player, 'minutes_played', null, 90)];
    $b = [$goal, eventRow($this->player, 'minutes_played', null, 80)];
    $this->actingAs($this->first)->postJson($this->path.'/entry', ['events' => $a])->assertOk();
    $this->actingAs($this->second)->postJson($this->path.'/entry', ['events' => $b])->assertOk();
    $this->actingAs($this->verifier);
    $review = $this->getJson($this->path.'/review')->assertOk()->assertJsonCount(3, 'data.conflicts')->json('data');
    $this->postJson($this->path.'/finalize')->assertConflict();
    $conflicts = collect($review['conflicts']);
    $goalConflict = $conflicts->first(fn ($c) => $c['event']['type'] === 'goal');
    $old = $conflicts->first(fn ($c) => $c['event']['value'] === 90);
    $new = $conflicts->first(fn ($c) => $c['event']['value'] === 80);
    $resolve = fn ($c, $version, $count, $reason) => $this->postJson($this->path.'/conflicts/'.$c['id'],
        ['expected_version' => $version, 'chosen_count' => $count, 'reason' => $reason]);
    $resolve($goalConflict, 0, 3, 'Invalid choice')->assertUnprocessable();
    $resolve($goalConflict, 0, 2, '')->assertUnprocessable();
    $resolve($goalConflict, 0, 2, 'Synthetic transcript confirms two goals')->assertOk();
    $resolve($goalConflict, 0, 1, 'Stale change')->assertConflict();
    $resolve($old, 0, 1, 'First report')->assertOk();
    $resolve($new, 0, 1, 'Second report')->assertOk();
    $this->postJson($this->path.'/finalize')->assertConflict(); // contradictory totals
    $this->assertDatabaseCount('verified_match_events', 0);
    $resolve($new, 1, 0, 'Reconciled minutes are 90')->assertOk()->assertJsonPath('data.resolution_version', 2);
    $this->postJson($this->path.'/finalize')->assertOk();
    $this->assertDatabaseCount('event_conflict_resolutions', 4);
    $this->assertDatabaseCount('match_events', 5);
    $this->assertDatabaseCount('verified_match_events', 2);
    $this->getJson($this->path.'/review')->assertOk()->assertJsonPath('data.submissions.0.events', $a)
        ->assertJsonPath('data.submissions.1.events', $b)->assertJsonPath('data.verified', true);
    $resolve($new, 2, 1, 'Attempt to edit verified history')->assertConflict();
});

it('rejects invalid roster events, duplicate totals and malformed occurrences without recording a partial batch', function () {
    config(['fantasy.match_event_entry' => true]);
    $this->actingAs($this->first);
    foreach ([
        [eventRow($this->foreignPlayer, 'goal', 20)],
        [eventRow($this->player, 'goal', null)],
        [eventRow($this->player, 'goal', 20, 2)],
        [eventRow($this->player, 'saves', 10, 4)],
        [eventRow($this->player, 'minutes_played', null, 90), eventRow($this->player, 'minutes_played', null, 90)],
        [eventRow($this->player, 'unsupported', 20)],
    ] as $rows) {
        $this->postJson($this->path.'/entry', ['events' => $rows])->assertUnprocessable();
        $this->assertDatabaseCount('match_event_batches', 0);
        $this->assertDatabaseCount('match_events', 0);
    }
    // Explicit empty submission is recorded, not mistaken for an absent submission.
    $this->postJson($this->path.'/entry', ['events' => []])->assertOk();
    $this->getJson($this->path.'/entry')->assertOk()->assertJsonPath('data.my_events', []);
    $this->actingAs($this->second)->postJson($this->path.'/entry', ['events' => []])->assertOk();
    $this->actingAs($this->verifier)->postJson($this->path.'/finalize')->assertOk();
    $this->assertDatabaseCount('match_event_submissions', 2);
    $this->assertDatabaseCount('verified_match_events', 0);
});

it('prevents a role-changed operator from verifying their own match and rejects fixture drift', function () {
    config(['fantasy.match_event_entry' => true]);
    $this->actingAs($this->first)->postJson($this->path.'/entry', ['events' => []])->assertOk();
    DB::table('fixtures')->where('id', $this->fixture)->update(['kickoff' => '2027-01-01 14:30:00']);
    $this->actingAs($this->second)->postJson($this->path.'/entry', ['events' => []])->assertConflict();
    $this->assertDatabaseCount('match_event_submissions', 1);
    DB::table('fixtures')->where('id', $this->fixture)->update(['kickoff' => '2027-01-01 13:30:00']);
    $this->postJson($this->path.'/entry', ['events' => []])->assertOk();
    DB::table('staff_access')->where('email', $this->first->email)->update(['role' => 'verifier']);
    $this->actingAs($this->first)->getJson($this->path.'/review')->assertForbidden();
    $this->postJson($this->path.'/finalize')->assertForbidden();
    $this->actingAs($this->verifier)->postJson($this->path.'/finalize')->assertOk();
});
