<?php

use App\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Inertia\Testing\AssertableInertia as Assert;

function workspaceStaff(string $role): User
{
    $user = User::factory()->create(['google_id' => (string) Str::uuid()]);
    DB::table('staff_access')->insert(['email' => $user->email, 'role' => $role]);
    return $user;
}

it('gates the event workspace and the dashboard link by staff role and test configuration', function () {
    $this->withoutVite();
    $operator = workspaceStaff('operator');
    $verifier = workspaceStaff('verifier');
    $admin = workspaceStaff('admin');
    $competition = DB::table('competitions')->insertGetId(['name' => 'SYNTHETIC workspace league']);
    $season = DB::table('seasons')->insertGetId(['competition_id' => $competition, 'name' => 'Test season']);
    $home = DB::table('clubs')->insertGetId(['season_id' => $season, 'source_id' => 'H', 'name' => 'Home']);
    $away = DB::table('clubs')->insertGetId(['season_id' => $season, 'source_id' => 'A', 'name' => 'Away']);
    $week = DB::table('gameweeks')->insertGetId(['season_id' => $season, 'name' => 'Round 1', 'deadline' => '2027-01-01 12:00:00']);
    $fixture = DB::table('fixtures')->insertGetId(['season_id' => $season, 'gameweek_id' => $week,
        'home_id' => $home, 'away_id' => $away, 'kickoff' => '2027-01-01 13:30:00']);
    $this->getJson('/admin/match-events')->assertUnauthorized();
    $this->actingAs($operator)->get('/admin/match-events')->assertServiceUnavailable();
    $this->get('/admin')->assertInertia(fn (Assert $page) => $page->component('Dashboard', false)->where('eventWorkspace', false)->etc());
    config(['fantasy.match_event_entry' => true]);
    $this->actingAs($admin)->get('/admin/match-events')->assertForbidden();
    $this->get('/admin')->assertInertia(fn (Assert $page) => $page->component('Dashboard', false)->where('eventWorkspace', false)->etc());
    $this->actingAs(User::factory()->create())->get('/admin/match-events')->assertForbidden();
    foreach ([$operator, $verifier] as $user) {
        $this->actingAs($user)->get('/admin')->assertInertia(fn (Assert $page) => $page->component('Dashboard', false)->where('eventWorkspace', true)->etc());
        $this->get('/admin/match-events')->assertOk()->assertInertia(fn (Assert $page) => $page
            ->component('MatchEvents', false)->where('staff.role', $user->staffRole())
            ->has('fixtures', 1)->where('fixtures.0', [
                'id' => (int) $fixture, 'competition' => 'SYNTHETIC workspace league', 'season' => 'Test season',
                'gameweek' => 'Round 1', 'home' => 'Home', 'away' => 'Away', 'kickoff_nepal' => '2027-01-01 19:15',
            ])->has('eventTypes', 9)->missing('submissions')->missing('conflicts')->etc());
    }
    $this->assertDatabaseCount('match_event_batches', 0);
    $this->assertDatabaseCount('scoring_rule_sets', 0);
});
