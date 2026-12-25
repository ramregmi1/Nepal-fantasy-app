<?php

namespace App\Http\Controllers;

use Carbon\CarbonImmutable as Time;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;

/** Read-only season schedule, independent of squad edit eligibility. */
class MobileScheduleController extends Controller
{
    public function gameweeks(Request $request)
    {
        $params = $request->validate($this->pageRules() + [
            'deadline_status' => 'sometimes|in:open,locked',
        ]);
        $now = Time::instance(now()->utc());
        $query = DB::table('gameweeks')->where('season_id', $params['season_id']);
        if (isset($params['deadline_status'])) {
            $query->where('deadline', $params['deadline_status'] === 'open' ? '>' : '<=', $now->toDateTimeString());
        }
        $page = $query->orderBy('deadline')->orderBy('id')
            ->paginate($params['per_page'] ?? 25, ['id', 'season_id', 'name', 'deadline'], 'page', $params['page'] ?? 1);

        return $this->pageResponse($page, fn ($week) => $this->week($week, $now));
    }

    public function fixtures(Request $request)
    {
        $params = $request->validate($this->pageRules() + [
            'kickoff_status' => 'sometimes|in:upcoming,kickoff_passed',
        ]);
        $params += $request->validate([
            'gameweek_id' => ['sometimes', 'bail', 'integer', 'min:1',
                Rule::exists('gameweeks', 'id')->where('season_id', $params['season_id'])],
        ]);
        $now = Time::instance(now()->utc());
        $query = DB::table('fixtures as f')
            ->join('gameweeks as w', fn ($join) => $join->on('w.id', '=', 'f.gameweek_id')->on('w.season_id', '=', 'f.season_id'))
            ->join('clubs as h', fn ($join) => $join->on('h.id', '=', 'f.home_id')->on('h.season_id', '=', 'f.season_id'))
            ->join('clubs as a', fn ($join) => $join->on('a.id', '=', 'f.away_id')->on('a.season_id', '=', 'f.season_id'))
            ->where('f.season_id', $params['season_id']);
        if (isset($params['gameweek_id'])) {
            $query->where('f.gameweek_id', $params['gameweek_id']);
        }
        if (isset($params['kickoff_status'])) {
            $query->where('f.kickoff', $params['kickoff_status'] === 'upcoming' ? '>' : '<=', $now->toDateTimeString());
        }
        $page = $query->orderBy('f.kickoff')->orderBy('f.id')->paginate($params['per_page'] ?? 25, [
            'f.id', 'f.season_id', 'f.gameweek_id', 'f.kickoff', 'f.home_id', 'f.away_id',
            'h.name as home_name', 'a.name as away_name', 'w.name as week_name', 'w.deadline',
        ], 'page', $params['page'] ?? 1);

        return $this->pageResponse($page, function ($fixture) use ($now) {
            $kickoff = Time::parse($fixture->kickoff, 'UTC');
            return [
                'id' => (int) $fixture->id,
                'season_id' => (int) $fixture->season_id,
                'gameweek_id' => (int) $fixture->gameweek_id,
                'kickoff' => $kickoff->toIso8601String(),
                'kickoff_nepal' => $kickoff->setTimezone('Asia/Kathmandu')->toIso8601String(),
                // Clock classification only. Do not infer live/final results from kickoff.
                'kickoff_status' => $kickoff->greaterThan($now) ? 'upcoming' : 'kickoff_passed',
                'home' => ['id' => (int) $fixture->home_id, 'name' => $fixture->home_name],
                'away' => ['id' => (int) $fixture->away_id, 'name' => $fixture->away_name],
                'gameweek' => $this->week((object) [
                    'id' => $fixture->gameweek_id, 'season_id' => $fixture->season_id,
                    'name' => $fixture->week_name, 'deadline' => $fixture->deadline,
                ], $now),
            ];
        });
    }

    private function pageRules(): array
    {
        return [
            'season_id' => 'required|integer|exists:seasons,id',
            'page' => 'sometimes|integer|min:1|max:100000',
            'per_page' => 'sometimes|integer|min:1|max:100',
        ];
    }

    private function week(object $week, Time $now): array
    {
        $deadline = Time::parse($week->deadline, 'UTC');
        return [
            'id' => (int) $week->id, 'season_id' => (int) $week->season_id, 'name' => $week->name,
            'deadline' => $deadline->toIso8601String(),
            'deadline_nepal' => $deadline->setTimezone('Asia/Kathmandu')->toIso8601String(),
            // This is schedule metadata, not permission to create or edit a squad.
            'deadline_status' => $deadline->greaterThan($now) ? 'open' : 'locked',
        ];
    }

    private function pageResponse(LengthAwarePaginator $page, callable $transform)
    {
        return response()->json([
            'data' => $page->getCollection()->map($transform)->values(),
            'meta' => [
                'current_page' => $page->currentPage(), 'last_page' => $page->lastPage(),
                'per_page' => $page->perPage(), 'total' => $page->total(),
            ],
        ]);
    }
}
