<?php

namespace App\Http\Controllers;

use App\Modules\MatchEvents\MatchEventService;
use Carbon\CarbonImmutable;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Inertia\Inertia;
use Illuminate\Validation\Rule;

final class MatchEventController extends Controller
{
    private function guard(): void
    {
        abort_unless(MatchEventService::enabled(), 503, 'Match event entry is not available yet.');
    }

    public function workspace(Request $request)
    {
        $this->guard();
        abort_unless($request->user()->can('enter-events') || $request->user()->can('verify-events'), 403);
        // Only fixture metadata: no submission count, batch status or event data.
        $fixtures = DB::table('fixtures as f')
            ->join('seasons as s', 's.id', '=', 'f.season_id')
            ->join('competitions as c', 'c.id', '=', 's.competition_id')
            ->join('gameweeks as g', 'g.id', '=', 'f.gameweek_id')
            ->join('clubs as h', 'h.id', '=', 'f.home_id')
            ->join('clubs as a', 'a.id', '=', 'f.away_id')
            ->orderByDesc('f.kickoff')->orderByDesc('f.id')
            ->get(['f.id', 'f.kickoff', 's.name as season', 'c.name as competition',
                'g.name as gameweek', 'h.name as home', 'a.name as away'])
            ->map(fn ($f) => [
                'id' => (int) $f->id, 'competition' => $f->competition, 'season' => $f->season,
                'gameweek' => $f->gameweek, 'home' => $f->home, 'away' => $f->away,
                'kickoff_nepal' => CarbonImmutable::parse($f->kickoff, 'UTC')->setTimezone('Asia/Kathmandu')->format('Y-m-d H:i'),
            ])->all();

        return Inertia::render('MatchEvents', [
            'staff' => ['name' => $request->user()->name, 'role' => $request->user()->staffRole()],
            'fixtures' => $fixtures,
            'eventTypes' => MatchEventService::TYPES,
        ]);
    }

    public function entry(Request $request, int $fixture, MatchEventService $events)
    {
        $this->guard();
        return response()->json(['data' => $events->entry($fixture, (int) $request->user()->id)]);
    }

    public function submit(Request $request, int $fixture, MatchEventService $events)
    {
        $this->guard();
        $input = $request->validate([
            'events' => ['present', 'array', 'list', 'max:1000'],
            'events.*' => ['required', 'array:player_id,type,minute,value'],
            'events.*.player_id' => ['required', 'integer', 'min:1'],
            'events.*.type' => ['required', Rule::in(MatchEventService::TYPES)],
            'events.*.minute' => ['nullable', 'integer', 'min:0', 'max:300'],
            'events.*.value' => ['required', 'integer', 'min:0', 'max:1000'],
        ]);
        return response()->json(['data' => $events->submit($fixture, (int) $request->user()->id, $input['events'])]);
    }

    public function review(Request $request, int $fixture, MatchEventService $events)
    {
        $this->guard();
        return response()->json(['data' => $events->review($fixture, (int) $request->user()->id)]);
    }

    public function resolve(Request $request, int $fixture, int $conflict, MatchEventService $events)
    {
        $this->guard();
        $input = $request->validate([
            'expected_version' => ['required', 'integer', 'min:0'],
            'chosen_count' => ['required', 'integer', 'min:0', 'max:1000'],
            'reason' => ['required', 'string', 'max:1000'],
        ]);
        return response()->json(['data' => $events->resolve($fixture, $conflict, (int) $request->user()->id,
            (int) $input['expected_version'], (int) $input['chosen_count'], $input['reason'])]);
    }

    public function finalize(Request $request, int $fixture, MatchEventService $events)
    {
        $this->guard();
        return response()->json(['data' => $events->finalize($fixture, (int) $request->user()->id)]);
    }
}
