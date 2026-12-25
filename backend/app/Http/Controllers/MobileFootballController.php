<?php

namespace App\Http\Controllers;

use App\Modules\Squads\InitialSquadService;
use App\Modules\Squads\PilotSquadRules;
use App\Modules\Squads\SquadValidator;
use Carbon\CarbonImmutable;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class MobileFootballController extends Controller
{
    public function competitions()
    {
        // One statement, so a concurrently committed competition cannot appear
        // without the season created in the same transaction.
        $rows = DB::table('competitions as c')->leftJoin('seasons as s', 's.competition_id', '=', 'c.id')
            ->orderBy('c.name')->orderBy('c.id')->orderBy('s.id')
            ->get(['c.id as competition_id', 'c.name as competition_name', 's.id as season_id', 's.name as season_name']);
        $competitions = $rows->groupBy('competition_id')->values()->map(fn ($group) => [
            'id' => $group->first()->competition_id,
            'name' => $group->first()->competition_name,
            'seasons' => $group->whereNotNull('season_id')->map(fn ($row) => [
                'id' => $row->season_id, 'competition_id' => $row->competition_id, 'name' => $row->season_name,
            ])->values(),
        ]);

        return response()->json(['data' => $competitions]);
    }

    public function currentGameweek(Request $request)
    {
        $params = $request->validate(['season_id' => 'required|integer|exists:seasons,id']);
        // Phase 3 definition: nearest strictly future deadline, deterministic tie-break.
        $week = DB::table('gameweeks')->where('season_id', $params['season_id'])
            ->where('deadline', '>', now()->utc()->toDateTimeString())
            ->orderBy('deadline')->orderBy('id')->first();
        if (! $week) {
            return response()->json(['data' => null]);
        }
        $fixtures = DB::table('fixtures as f')
            ->join('clubs as h', 'f.home_id', '=', 'h.id')->join('clubs as a', 'f.away_id', '=', 'a.id')
            ->where('f.gameweek_id', $week->id)->where('f.season_id', $week->season_id)
            ->orderBy('f.kickoff')->orderBy('f.id')
            ->get(['f.id', 'f.kickoff', 'f.home_id', 'f.away_id', 'h.name as home_name', 'a.name as away_name'])
            ->map(fn ($fixture) => [
                'id' => $fixture->id,
                'kickoff' => CarbonImmutable::parse($fixture->kickoff, 'UTC')->toIso8601String(),
                'home' => ['id' => $fixture->home_id, 'name' => $fixture->home_name],
                'away' => ['id' => $fixture->away_id, 'name' => $fixture->away_name],
            ]);

        return response()->json(['data' => [
            'id' => $week->id,
            'season_id' => $week->season_id,
            'name' => $week->name,
            'deadline' => CarbonImmutable::parse($week->deadline, 'UTC')->toIso8601String(),
            'deadline_nepal' => CarbonImmutable::parse($week->deadline, 'UTC')->setTimezone('Asia/Kathmandu')->toIso8601String(),
            'fixtures' => $fixtures,
        ]]);
    }

    public function players(Request $request)
    {
        $params = $request->validate([
            'season_id' => 'required|integer|exists:seasons,id',
            'search' => 'sometimes|nullable|string|max:100',
            'position' => 'sometimes|nullable|in:GK,DEF,MID,FWD',
            'club_id' => 'sometimes|nullable|integer',
            'page' => 'sometimes|integer|min:1|max:100000',
            'per_page' => 'sometimes|integer|min:1|max:100',
        ]);
        $query = DB::table('players as p')->join('clubs as c', 'p.club_id', '=', 'c.id')
            ->where('p.season_id', $params['season_id']);
        if (isset($params['search']) && trim($params['search']) !== '') {
            // Treat wildcard characters as literal user input across SQLite and PostgreSQL.
            $term = str_replace(['!', '%', '_'], ['!!', '!%', '!_'], mb_strtolower(trim($params['search'])));
            $query->whereRaw("LOWER(p.name) LIKE ? ESCAPE '!'", ['%'.$term.'%']);
        }
        if (! empty($params['position'])) {
            $query->where('p.position', $params['position']);
        }
        if (isset($params['club_id'])) {
            $query->where('p.club_id', $params['club_id']);
        }
        $page = $query->orderBy('p.name')->orderBy('p.id')
            ->paginate($params['per_page'] ?? 25, ['p.id', 'p.name', 'p.position', 'p.price', 'p.status', 'p.club_id', 'c.name as club_name']);
        $players = $page->getCollection()->map(fn ($p) => [
            'id' => $p->id, 'name' => $p->name, 'position' => $p->position,
            'price' => number_format((float) $p->price, 2, '.', ''), 'status' => $p->status,
            'club' => ['id' => $p->club_id, 'name' => $p->club_name],
            'form' => null, // No scoring data exists in this phase.
        ]);

        return response()->json(['data' => $players, 'meta' => [
            'current_page' => $page->currentPage(), 'last_page' => $page->lastPage(),
            'per_page' => $page->perPage(), 'total' => $page->total(),
        ]]);
    }

    public function restoreSquad(Request $request, InitialSquadService $service)
    {
        return response()->json(['data' => $service->restore($request)]);
    }

    public function squad(Request $request, SquadValidator $validator, PilotSquadRules $rules, InitialSquadService $service)
    {
        if (InitialSquadService::enabled() || InitialSquadService::localPilotConfigured()) {
            return response()->json(['data' => $service->save($request, $validator, $rules)]);
        }
        $validator->validate($request, $rules);
        // Approved selection rules are checked; saving remains disabled pending Phase 4.
        abort(503, 'Squad validation passed, but squad saving is not yet available.');
    }
}
