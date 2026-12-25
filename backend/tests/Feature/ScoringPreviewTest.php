<?php

use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

function scoringFactStaff(string $role): User
{
    $user = User::factory()->create(['google_id' => (string) Str::uuid()]);
    DB::table('staff_access')->insert(['email' => $user->email, 'role' => $role]);
    return $user;
}

beforeEach(function () {
    $this->first = scoringFactStaff('operator');
    $this->second = scoringFactStaff('operator');
    $this->other = scoringFactStaff('operator');
    $this->verifier = scoringFactStaff('verifier');
    $this->admin = scoringFactStaff('admin');
    $league = DB::table('competitions')->insertGetId(['name' => 'SYNTHETIC facts']);
    $season = DB::table('seasons')->insertGetId(['competition_id' => $league, 'name' => 'Test']);
    $clubs = [];
    foreach (['Home', 'Away'] as $i => $name) {
        $clubs[] = DB::table('clubs')->insertGetId(['season_id' => $season, 'name' => $name, 'source_id' => 'C'.$i]);
    }
    $ids = [];
    foreach (['MID', 'FWD', 'DEF'] as $i => $position) {
        $ids[] = DB::table('players')->insertGetId(['season_id' => $season, 'club_id' => $clubs[$i === 2 ? 1 : 0],
            'name' => 'Synthetic P'.$i, 'source_id' => 'P'.$i, 'position' => $position, 'price' => 6, 'status' => 'active']);
    }
    [$this->mid, $this->fwd, $this->def] = $ids;
    $week = DB::table('gameweeks')->insertGetId(['season_id' => $season, 'name' => 'W1', 'deadline' => '2027-01-01 12:00:00']);
    $fixture = DB::table('fixtures')->insertGetId(['season_id' => $season, 'gameweek_id' => $week,
        'home_id' => $clubs[0], 'away_id' => $clubs[1], 'kickoff' => '2027-01-01 13:30:00']);
    $this->path = '/admin/fixtures/'.$fixture.'/events';
    $this->events = [
        ['player_id' => $this->mid, 'type' => 'minutes_played', 'minute' => null, 'value' => 90],
        ['player_id' => $this->fwd, 'type' => 'minutes_played', 'minute' => null, 'value' => 90],
        ['player_id' => $this->def, 'type' => 'minutes_played', 'minute' => null, 'value' => 60],
        ['player_id' => $this->fwd, 'type' => 'goal', 'minute' => 20, 'value' => 1],
        ['player_id' => $this->mid, 'type' => 'assist', 'minute' => 20, 'value' => 1],
    ];
    $this->facts = [
        'evidence_ref' => 'Synthetic report A', 'disposition' => 'completed_regulation',
        'home_score' => 1, 'away_score' => 0,
        'goals' => [['scorer_id' => $this->fwd, 'minute' => 20, 'own_goal' => false, 'assist_id' => $this->mid]],
        'concessions' => [
            ['player_id' => $this->mid, 'goal_indexes' => []],
            ['player_id' => $this->fwd, 'goal_indexes' => []],
            ['player_id' => $this->def, 'goal_indexes' => [0]],
        ],
    ];
    $this->seal = function (?array $events = null) {
        config(['fantasy.match_event_entry' => true, 'fantasy.scoring_preview' => true]);
        $events ??= $this->events;
        $this->actingAs($this->first)->postJson($this->path.'/entry', ['events' => $events])->assertOk();
        $this->actingAs($this->second)->postJson($this->path.'/entry', ['events' => array_reverse($events)])->assertOk();
        $this->actingAs($this->verifier)->postJson($this->path.'/finalize')->assertOk();
    };
});

it('keeps the scoring fact endpoints disabled by default and requires sealed events and original roles', function () {
    $this->getJson($this->path.'/scoring-facts')->assertUnauthorized();
    $this->actingAs($this->first)->getJson($this->path.'/scoring-facts')->assertServiceUnavailable();
    config(['fantasy.scoring_preview' => true]);
    $this->postJson($this->path.'/scoring-facts', $this->facts)->assertServiceUnavailable();
    config(['fantasy.match_event_entry' => true]);
    $this->getJson($this->path.'/scoring-facts')->assertConflict();
    ($this->seal)();
    $this->actingAs($this->other)->getJson($this->path.'/scoring-facts')->assertForbidden();
    $this->postJson($this->path.'/scoring-facts', $this->facts)->assertForbidden();
    $this->actingAs($this->verifier)->postJson($this->path.'/scoring-facts', $this->facts)->assertForbidden();
    $this->actingAs($this->admin)->getJson($this->path.'/scoring-preview')->assertForbidden();
    $this->assertDatabaseCount('scoring_fact_submissions', 0);
});

it('requires two matching immutable independent fact submissions before a verifier can preview points', function () {
    ($this->seal)();
    $this->actingAs($this->first)->getJson($this->path.'/scoring-facts')->assertOk()->assertJsonPath('data.my_submission', null);
    $ack = $this->postJson($this->path.'/scoring-facts', $this->facts)->assertOk()->json();
    $this->postJson($this->path.'/scoring-facts', $this->facts)->assertConflict();
    $this->getJson($this->path.'/scoring-facts')->assertJsonPath('data.my_submission.evidence_ref', 'Synthetic report A');
    $this->getJson($this->path.'/scoring-preview')->assertForbidden();
    $this->actingAs($this->verifier)->getJson($this->path.'/scoring-preview')->assertConflict();
    $this->actingAs($this->second)->getJson($this->path.'/scoring-facts')->assertOk()
        ->assertJsonPath('data.my_submission', null)->assertJsonMissingPath('data.originals');
    $b = array_replace($this->facts, ['evidence_ref' => 'Synthetic report B', 'concessions' => array_reverse($this->facts['concessions'])]);
    $this->postJson($this->path.'/scoring-facts', $b)->assertOk()->assertExactJson($ack);
    $this->actingAs($this->verifier)->getJson($this->path.'/scoring-preview')->assertOk()
        ->assertJsonPath('data.status', 'matching_test_preview')
        ->assertJsonCount(2, 'data.originals')
        ->assertJsonPath('data.preview.players.'.$this->mid.'.points', 6)
        ->assertJsonPath('data.preview.players.'.$this->fwd.'.points', 6)
        ->assertJsonPath('data.preview.players.'.$this->def.'.points', 2);
    $this->assertDatabaseCount('scoring_fact_submissions', 2);
    $this->assertDatabaseCount('verified_match_events', 5);
    $this->assertDatabaseCount('scoring_rule_sets', 0);
    DB::table('staff_access')->where('email', $this->first->email)->update(['role' => 'verifier']);
    $this->actingAs($this->first)->getJson($this->path.'/scoring-preview')->assertForbidden();
});

it('rejects invalid scores, links, missing player facts and non-regulation matches', function () {
    ($this->seal)();
    $this->actingAs($this->first);
    $invalid = [
        array_replace($this->facts, ['home_score' => 2]),
        array_replace($this->facts, ['disposition' => 'abandoned']),
        array_replace($this->facts, ['concessions' => array_slice($this->facts['concessions'], 1)]),
        array_replace($this->facts, ['goals' => [array_replace($this->facts['goals'][0], ['assist_id' => $this->def])]]),
    ];
    $ownClub = $this->facts;
    $ownClub['concessions'][0]['goal_indexes'] = [0];
    $invalid[] = $ownClub;
    foreach ($invalid as $facts) {
        $this->postJson($this->path.'/scoring-facts', $facts)->assertUnprocessable();
    }
    $this->assertDatabaseCount('scoring_fact_submissions', 0);
});

it('holds disagreement without calculating or altering either original', function () {
    ($this->seal)();
    $this->actingAs($this->first)->postJson($this->path.'/scoring-facts', $this->facts)->assertOk();
    $second = $this->facts;
    $second['evidence_ref'] = 'Synthetic conflicting report';
    $second['concessions'][2]['goal_indexes'] = [];
    $this->actingAs($this->second)->postJson($this->path.'/scoring-facts', $second)->assertOk();
    $this->actingAs($this->verifier)->getJson($this->path.'/scoring-preview')->assertOk()
        ->assertJsonPath('data.status', 'disagreement')->assertJsonPath('data.preview', null)
        ->assertJsonCount(2, 'data.originals');
    $this->assertDatabaseCount('scoring_fact_submissions', 2);
});

it('does not mistake sealed empty events for a completed scoreable match', function () {
    ($this->seal)([]);
    $facts = array_replace($this->facts, ['home_score' => 0, 'goals' => []]);
    $facts['concessions'][2]['goal_indexes'] = [];
    $this->actingAs($this->first)->postJson($this->path.'/scoring-facts', $facts)->assertUnprocessable();
    $this->assertDatabaseCount('scoring_fact_submissions', 0);
});
