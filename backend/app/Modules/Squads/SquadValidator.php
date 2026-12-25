<?php

namespace App\Modules\Squads;

use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

class SquadValidator
{
    /** Read-only validation. Persistence must independently revalidate inside its transaction. */
    public function validate(Request $request, PilotSquadRules $rules): array
    {
        $scope = $request->validate(['season_id' => 'required|integer|exists:seasons,id']);
        $seasonId = (int) $scope['season_id'];

        $selection = $request->validate([
            'gameweek_id' => ['required', 'integer', Rule::exists('gameweeks', 'id')->where('season_id', $seasonId)],
            'player_ids' => 'bail|required|array|list|size:15',
            'player_ids.*' => ['required', 'integer', 'min:1', 'distinct'],
            'starter_ids' => 'bail|required|array|list|size:11',
            'starter_ids.*' => ['required', 'integer', 'min:1', 'distinct'],
            'reserve_keeper_id' => 'required|integer|min:1',
            'outfield_bench_ids' => 'bail|required|array|list|size:3',
            'outfield_bench_ids.*' => ['required', 'integer', 'min:1', 'distinct'],
            'captain_id' => 'required|integer|min:1',
            'vice_captain_id' => 'required|integer|min:1',
        ]);
        $playerIds = array_map('intval', $selection['player_ids']);

        // Ignore request-supplied price, position, status and club metadata.
        // Both PostgreSQL and SQLite support CAST AS TEXT; preserve stored decimals
        // without rounding invalid quarter-credit prices into legal half credits.
        $players = DB::table('players')->where('season_id', $seasonId)
            ->whereIn('id', $playerIds)
            ->select('id', 'season_id', 'position', 'status')
            ->selectRaw('CAST(price AS TEXT) AS price')
            ->get()->map(fn ($player) => [
                'id' => (int) $player->id,
                'season_id' => (int) $player->season_id,
                'position' => $player->position,
                'status' => $player->status,
                'price' => $player->price,
            ])->all();

        // A foreign/missing ID (including concurrent deletion) must fail closed.
        if (count($players) !== count($playerIds)) {
            throw ValidationException::withMessages([
                'player_ids' => ['Every squad player must exist in the selected season.'],
            ]);
        }

        $result = $rules->validate(
            $seasonId,
            $players,
            array_map('intval', $selection['starter_ids']),
            (int) $selection['reserve_keeper_id'],
            array_map('intval', $selection['outfield_bench_ids']),
            (int) $selection['captain_id'],
            (int) $selection['vice_captain_id'],
        );

        if (! $result['valid']) {
            throw ValidationException::withMessages($result['errors']);
        }

        return $result + [
            'season_id' => $seasonId,
            'gameweek_id' => (int) $selection['gameweek_id'],
            'players' => $players,
            'starter_ids' => array_map('intval', $selection['starter_ids']),
            'reserve_keeper_id' => (int) $selection['reserve_keeper_id'],
            'outfield_bench_ids' => array_map('intval', $selection['outfield_bench_ids']),
            'captain_id' => (int) $selection['captain_id'],
            'vice_captain_id' => (int) $selection['vice_captain_id'],
        ];
    }
}
