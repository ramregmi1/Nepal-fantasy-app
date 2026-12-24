<?php

namespace App\Modules\Squads;

use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class SquadValidator
{
    /** Structural and season-integrity checks only; no invented fantasy constraints. */
    public function validate(Request $request): array
    {
        $scope = $request->validate(['season_id' => 'required|integer|exists:seasons,id']);

        return $scope + $request->validate([
            'gameweek_id' => ['required', 'integer', Rule::exists('gameweeks', 'id')->where('season_id', $scope['season_id'])],
            'player_ids' => 'required|array|list|min:1|max:100', // Transport safety, not a roster-size rule.
            'player_ids.*' => ['required', 'integer', 'distinct', Rule::exists('players', 'id')->where('season_id', $scope['season_id'])],
        ]);
    }
}
