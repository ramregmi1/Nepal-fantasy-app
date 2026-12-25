<?php

namespace App\Http\Controllers;

use App\Modules\Scoring\ScoringPreviewService;
use Illuminate\Http\Request;

final class ScoringPreviewController extends Controller
{
    public function entry(Request $request, int $fixture, ScoringPreviewService $service)
    {
        return response()->json(['data' => $service->entry($fixture, (int) $request->user()->id)]);
    }

    public function submit(Request $request, int $fixture, ScoringPreviewService $service)
    {
        abort_unless(ScoringPreviewService::enabled(), 503);
        $input = $request->validate([
            'evidence_ref' => ['required', 'string', 'max:200'],
            'disposition' => ['required', 'in:completed_regulation'],
            'home_score' => ['required', 'integer', 'min:0', 'max:1000'],
            'away_score' => ['required', 'integer', 'min:0', 'max:1000'],
            'goals' => ['present', 'array', 'list', 'max:1000'],
            'goals.*' => ['required', 'array:scorer_id,minute,own_goal,assist_id'],
            'goals.*.scorer_id' => ['required', 'integer', 'min:1'],
            'goals.*.minute' => ['required', 'integer', 'min:0', 'max:300'],
            'goals.*.own_goal' => ['required', 'boolean'],
            'goals.*.assist_id' => ['present', 'nullable', 'integer', 'min:1'],
            'concessions' => ['present', 'array', 'list', 'max:1000'],
            'concessions.*' => ['required', 'array:player_id,goal_indexes'],
            'concessions.*.player_id' => ['required', 'integer', 'min:1'],
            'concessions.*.goal_indexes' => ['present', 'array', 'list', 'max:1000'],
            'concessions.*.goal_indexes.*' => ['required', 'integer', 'min:0', 'max:999'],
        ]);
        return response()->json(['data' => $service->submit($fixture, (int) $request->user()->id, $input)]);
    }

    public function preview(Request $request, int $fixture, ScoringPreviewService $service)
    {
        return response()->json(['data' => $service->preview($fixture, (int) $request->user()->id)]);
    }
}
