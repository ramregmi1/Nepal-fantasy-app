<?php

namespace App\Modules\Squads;

use App\Modules\Football\PilotDeadlinePolicy;
use Carbon\CarbonImmutable as Time;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/** Draft checkpoint: sequential later rounds, deliberately not available outside tests. */
final class LaterSquadService
{
    public function transfer(Request $request, bool $commit, SquadValidator $validator, PilotSquadRules $rules, TransferRules $transfers, InitialSquadService $store): array
    {
        abort_unless(InitialSquadService::enabled() || InitialSquadService::localPilotConfigured(), 503, 'Transfers are not yet available.');
        $input = $request->validate([
            'season_id' => 'required|integer|exists:seasons,id',
            'gameweek_id' => 'required|integer|min:1',
            'expected_version' => 'required|integer|min:0',
            'replacements' => 'present|array|list|max:15',
            'replacements.*.outgoing_player_id' => 'required|integer|min:1',
            'replacements.*.incoming_player_id' => 'required|integer|min:1',
        ] + ($commit ? [
            'idempotency_key' => 'required|uuid',
            'preview_hash' => 'required|string|regex:/^[a-f0-9]{64}$/D',
        ] : []));
        $seasonId = (int) $input['season_id'];
        $weekId = (int) $input['gameweek_id'];
        $userId = (int) $request->user()->id;
        $requestHash = hash('sha256', json_encode($request->only([
            'season_id', 'gameweek_id', 'expected_version', 'replacements', 'preview_hash',
            'player_ids', 'starter_ids', 'reserve_keeper_id', 'outfield_bench_ids', 'captain_id', 'vice_captain_id',
        ]), JSON_THROW_ON_ERROR));

        return DB::transaction(function () use ($request, $commit, $validator, $rules, $transfers, $store, $input, $seasonId, $weekId, $userId, $requestHash) {
            abort_unless(DB::table('seasons')->where('id', $seasonId)->lockForUpdate()->first(), 404);
            abort_unless(InitialSquadService::enabledForSeason($seasonId), 503, 'Squad changes are not available for this season.');
            $squad = DB::table('squads')->where('user_id', $userId)->where('season_id', $seasonId)->first();
            abort_unless($squad, 409, 'Save an initial selection first.');
            if ($commit) {
                $replay = DB::table('transfer_batches')->where('squad_id', $squad->id)
                    ->where('idempotency_key', strtolower($input['idempotency_key']))->first();
                if ($replay) {
                    abort_unless(hash_equals($replay->request_hash, $requestHash), 409, 'Idempotency key was used for another request.');
                    return json_decode($replay->response, true, 512, JSON_THROW_ON_ERROR);
                }
            }
            abort_if((int) $squad->initial_gameweek_id === $weekId, 409, 'Use initial selection before the first deadline.');
            $prior = DB::table('squad_gameweeks')->where('squad_id', $squad->id)
                ->orderByDesc('deadline')->orderByDesc('gameweek_id')->first();
            abort_unless($prior, 409, 'Previous selection is missing.');
            $existing = (int) $prior->gameweek_id === $weekId ? $prior : null;
            $week = DB::table('gameweeks')->where('id', $weekId)->where('season_id', $seasonId)->first();
            abort_unless($week, 404);
            abort_unless(app(PilotDeadlinePolicy::class)->validSchedule($week), 409, 'Gameweek fixture deadline is not ready.');
            $deadline = Time::parse($week->deadline, 'UTC');
            if ($existing) {
                abort_unless($deadline->equalTo(Time::parse($existing->deadline, 'UTC')), 409, 'Saved deadline changed.');
                $start = (int) $existing->free_transfers_start;
                $remaining = (int) $existing->free_transfers_remaining;
                $count = (int) $existing->transfer_count;
                $deduction = (int) $existing->transfer_deduction;
            } else {
                abort_if(now()->utc()->lessThan(Time::parse($prior->deadline, 'UTC')), 409, 'The previous gameweek has not locked.');
                $next = DB::table('gameweeks')->where('season_id', $seasonId)->where(function ($q) use ($prior) {
                    $q->where('deadline', '>', $prior->deadline)->orWhere(fn ($tie) => $tie->where('deadline', $prior->deadline)->where('id', '>', $prior->gameweek_id));
                })->orderBy('deadline')->orderBy('id')->first();
                abort_unless($next && (int) $next->id === $weekId, 409, 'Sequential rollover required; wait for missed deadlines to be finalized.');
                $start = $remaining = $transfers->allowance((int) $prior->free_transfers_remaining);
                $count = $deduction = 0;
            }
            abort_if(now()->utc()->greaterThanOrEqualTo($deadline), 409, 'The gameweek deadline has passed.');
            $version = $existing ? (int) $existing->version : 0;
            abort_unless((int) $input['expected_version'] === $version, 409, 'Selection changed. Refresh and preview again.');

            $selection = $validator->validate($request, $rules);
            $old = [];
            foreach (DB::table('squad_players')->where('squad_gameweek_id', $prior->id)->get() as $p) {
                $old[(int) $p->player_id] = ['position' => $p->position, 'price_half_credits' => (int) $p->price_half_credits];
            }
            $new = [];
            foreach ($selection['players'] as $p) {
                $new[$p['id']] = ['position' => $p['position'], 'price_half_credits' => $selection['price_half_credits_by_player_id'][$p['id']], 'status' => $p['status']];
            }
            ksort($new);
            $impact = $transfers->evaluate($old, $new, $input['replacements'], $remaining, $count, $deduction);
            $previewHash = hash('sha256', json_encode([
                $squad->id, $prior->id, $prior->version, $weekId, $deadline->toIso8601String(),
                $new, $input['replacements'], $selection['starter_ids'], $selection['reserve_keeper_id'],
                $selection['outfield_bench_ids'], $selection['captain_id'], $selection['vice_captain_id'], $impact,
            ], JSON_THROW_ON_ERROR));
            if (! $commit) {
                return $impact + ['preview_hash' => $previewHash, 'expected_version' => $version, 'gameweek_id' => $weekId,
                    'free_transfers_start' => $start, 'cost_half_credits' => $selection['cost_half_credits']];
            }
            abort_unless(hash_equals($previewHash, $input['preview_hash']), 409, 'Preview is stale. Preview again.');
            abort_if(now()->utc()->greaterThanOrEqualTo($deadline), 409, 'The gameweek deadline has passed.');
            $record = [
                'season_id' => $seasonId, 'squad_id' => $squad->id, 'gameweek_id' => $weekId,
                'captain_id' => $selection['captain_id'], 'vice_captain_id' => $selection['vice_captain_id'],
                'version' => $version + 1, 'deadline' => $deadline->toDateTimeString(),
                'cost_half_credits' => $selection['cost_half_credits'], 'rules_version' => PilotSquadRules::VERSION,
                'free_transfers_start' => $start, 'free_transfers_remaining' => $impact['free_transfers_remaining'],
                'transfer_count' => $impact['transfer_count'], 'transfer_deduction' => $impact['transfer_deduction'],
                'updated_at' => now()->utc(),
            ];
            if ($existing) {
                $roundId = (int) $existing->id;
                DB::table('squad_gameweeks')->where('id', $roundId)->update($record);
                DB::table('squad_players')->where('squad_gameweek_id', $roundId)->delete();
            } else {
                $roundId = DB::table('squad_gameweeks')->insertGetId($record + ['created_at' => now()->utc()]);
            }
            DB::table('squad_players')->insert(InitialSquadService::selectionRows($selection, $seasonId, $roundId));
            $response = $store->load($userId, $seasonId, $weekId);
            DB::table('transfer_batches')->insert([
                'season_id' => $seasonId, 'squad_id' => $squad->id, 'squad_gameweek_id' => $roundId,
                'idempotency_key' => strtolower($input['idempotency_key']), 'request_hash' => $requestHash,
                'replacements' => json_encode($input['replacements'], JSON_THROW_ON_ERROR), 'deduction' => $impact['batch_deduction'],
                'response' => json_encode($response, JSON_THROW_ON_ERROR), 'created_at' => now()->utc(), 'updated_at' => now()->utc(),
            ]);
            abort_if(now()->utc()->greaterThanOrEqualTo($deadline), 409, 'The gameweek deadline has passed.');
            return $response;
        }, 3);
    }

    public function captain(Request $request, InitialSquadService $store): array
    {
        abort_unless(InitialSquadService::enabled() || InitialSquadService::localPilotConfigured(), 503, 'Captain changes are not yet available.');
        $input = $request->validate([
            'season_id' => 'required|integer|exists:seasons,id', 'gameweek_id' => 'required|integer|min:1',
            'expected_version' => 'required|integer|min:1', 'captain_id' => 'required|integer|min:1',
            'vice_captain_id' => 'required|integer|min:1|different:captain_id',
        ]);
        $seasonId = (int) $input['season_id'];
        $weekId = (int) $input['gameweek_id'];
        $userId = (int) $request->user()->id;
        return DB::transaction(function () use ($input, $seasonId, $weekId, $userId, $store) {
            abort_unless(DB::table('seasons')->where('id', $seasonId)->lockForUpdate()->first(), 404);
            abort_unless(InitialSquadService::enabledForSeason($seasonId), 503, 'Squad changes are not available for this season.');
            $current = $store->load($userId, $seasonId);
            abort_unless($current && $current['gameweek_id'] === $weekId && ! $current['locked'], 409, 'Selection missing or locked.');
            $week = DB::table('gameweeks')->where('season_id', $seasonId)->where('id', $weekId)->first();
            abort_unless($week && app(PilotDeadlinePolicy::class)->validSchedule($week), 409, 'Gameweek fixture deadline is not ready.');
            abort_unless($current['version'] === (int) $input['expected_version'], 409, 'Selection changed. Refresh.');
            $captain = (int) $input['captain_id'];
            $vice = (int) $input['vice_captain_id'];
            if ($captain === $vice || ! in_array($captain, $current['starter_ids'], true) || ! in_array($vice, $current['starter_ids'], true)) {
                throw \Illuminate\Validation\ValidationException::withMessages(['captain_id' => 'Choose two different starting players.']);
            }
            DB::table('squad_gameweeks')->where('squad_id', $current['id'])->where('gameweek_id', $weekId)->update([
                'captain_id' => $captain, 'vice_captain_id' => $vice, 'version' => $current['version'] + 1, 'updated_at' => now()->utc(),
            ]);
            abort_if(now()->utc()->greaterThanOrEqualTo(Time::parse($current['deadline'], 'UTC')), 409, 'The gameweek deadline has passed.');
            return $store->load($userId, $seasonId, $weekId);
        }, 3);
    }
}
