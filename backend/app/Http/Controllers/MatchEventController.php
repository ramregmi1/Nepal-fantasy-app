<?php

namespace App\Http\Controllers;

use App\Modules\MatchEvents\MatchEventService;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

final class MatchEventController extends Controller
{
    private function guard(): void
    {
        abort_unless(MatchEventService::enabled(), 503, 'Match event entry is not available yet.');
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
