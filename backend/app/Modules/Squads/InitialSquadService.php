<?php

namespace App\Modules\Squads;

use App\Modules\Football\PilotDeadlinePolicy;
use Carbon\CarbonImmutable as Time;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/** Isolated first checkpoint. No later-round roster or transfer mutations. */
final class InitialSquadService
{
    public static function enabled(): bool
    {
        return app()->environment('testing') && config('fantasy.initial_squad_persistence') === true;
    }

    /** Explicit local-only scope. The existing automated-test gate is unchanged. */
    public static function localPilotConfigured(): bool
    {
        $id = filter_var(config('fantasy.local_synthetic_squad_season_id'), FILTER_VALIDATE_INT);
        $host = parse_url((string) config('app.url'), PHP_URL_HOST);
        return app()->environment('local') && config('app.debug') === true
            && in_array($host, ['localhost', '127.0.0.1', '[::1]'], true)
            && $id !== false && $id > 0;
    }

    public static function enabledForSeason(int $seasonId): bool
    {
        if (self::enabled()) {
            return true;
        }
        return self::localPilotConfigured()
            && $seasonId === (int) config('fantasy.local_synthetic_squad_season_id')
            && DB::table('seasons as s')->join('competitions as c', 'c.id', '=', 's.competition_id')
                ->where('s.id', $seasonId)->where('s.is_synthetic', true)
                ->where('c.is_synthetic', true)->exists();
    }

    public function save(Request $request, SquadValidator $validator, PilotSquadRules $rules): array
    {
        abort_unless(self::enabled() || self::localPilotConfigured(), 503, 'Squad saving is not yet available.');
        $input = $request->validate([
            'season_id' => 'required|integer|exists:seasons,id',
            'expected_version' => 'required|integer|min:0',
        ]);
        $seasonId = (int) $input['season_id'];
        $userId = (int) $request->user()->id;

        return DB::transaction(function () use ($request, $validator, $rules, $seasonId, $userId, $input) {
            // Shared with staff roster writes, deadline edits, and the local seed.
            abort_unless(DB::table('seasons')->where('id', $seasonId)->lockForUpdate()->first(), 404);
            abort_unless(self::enabledForSeason($seasonId), 503, 'Squad saving is not available for this season.');
            $squad = DB::table('squads')->where('user_id', $userId)->where('season_id', $seasonId)->first();
            $existing = $squad ? DB::table('squad_gameweeks')->where('squad_id', $squad->id)
                ->where('gameweek_id', $squad->initial_gameweek_id)->first() : null;
            abort_if($squad && ! $existing, 409, 'Initial selection cannot be restored.');
            $actualVersion = $existing ? (int) $existing->version : 0;
            abort_unless((int) $input['expected_version'] === $actualVersion, 409, 'Squad changed. Refresh before retrying.');

            $validated = $validator->validate($request, $rules);
            $weekId = $validated['gameweek_id'];
            $week = DB::table('gameweeks')->where('season_id', $seasonId)->where('id', $weekId)->first();
            abort_unless($week, 404);
            abort_unless(app(PilotDeadlinePolicy::class)->validSchedule($week), 409, 'Gameweek fixture deadline is not ready.');
            $deadline = Time::parse($week->deadline, 'UTC');
            // The initial gameweek must be the next open gameweek (late entry allowed).
            if (! $squad) {
                $next = DB::table('gameweeks')->where('season_id', $seasonId)
                    ->where('deadline', '>', now()->utc()->toDateTimeString())
                    ->orderBy('deadline')->orderBy('id')->first();
                if (! $next || (int) $next->id !== $weekId) {
                    throw ValidationException::withMessages(['gameweek_id' => 'Choose the next open gameweek.']);
                }
            } else {
                abort_unless((int) $squad->initial_gameweek_id === $weekId, 409, 'Later gameweeks require the transfer workflow.');
                // Never open the initial selection again after a schedule edit.
                $original = Time::parse($existing->deadline, 'UTC');
                abort_unless($deadline->equalTo($original), 409, 'The saved deadline has changed. Selection is locked.');
            }
            // Use server time after validation and after acquiring the season lock.
            abort_if(now()->utc()->greaterThanOrEqualTo($deadline), 409, 'The gameweek deadline has passed.');
            $now = now()->utc();
            if (! $squad) {
                $squadId = DB::table('squads')->insertGetId([
                    'user_id' => $userId, 'season_id' => $seasonId,
                    'initial_gameweek_id' => $weekId, 'created_at' => $now, 'updated_at' => $now,
                ]);
            } else {
                $squadId = (int) $squad->id;
                DB::table('squads')->where('id', $squadId)->update(['updated_at' => $now]);
            }
            $record = [
                'season_id' => $seasonId, 'squad_id' => $squadId, 'gameweek_id' => $weekId,
                'captain_id' => $validated['captain_id'], 'vice_captain_id' => $validated['vice_captain_id'],
                'deadline' => $deadline->toDateTimeString(), 'version' => $actualVersion + 1,
                'cost_half_credits' => $validated['cost_half_credits'], 'rules_version' => PilotSquadRules::VERSION,
                'updated_at' => $now,
            ];
            if ($existing) {
                $snapshotId = (int) $existing->id;
                DB::table('squad_gameweeks')->where('id', $snapshotId)->update($record);
                DB::table('squad_players')->where('squad_gameweek_id', $snapshotId)->delete();
            } else {
                $snapshotId = DB::table('squad_gameweeks')->insertGetId($record + ['created_at' => $now]);
            }

            DB::table('squad_players')->insert(self::selectionRows($validated, $seasonId, $snapshotId));

            // Roll back if the deadline elapsed during the write itself.
            abort_if(now()->utc()->greaterThanOrEqualTo($deadline), 409, 'The gameweek deadline has passed.');
            return $this->load($userId, $seasonId, $weekId);
        }, 3);
    }

    public static function selectionRows(array $validated, int $seasonId, int $snapshotId): array
    {
        $players = array_column($validated['players'], null, 'id');
        $rows = [];
        foreach ([
            'starter' => $validated['starter_ids'],
            'reserve_keeper' => [$validated['reserve_keeper_id']],
            'outfield_bench' => $validated['outfield_bench_ids'],
        ] as $role => $ids) {
            foreach ($ids as $order => $id) {
                $rows[] = [
                    'season_id' => $seasonId, 'squad_gameweek_id' => $snapshotId, 'player_id' => $id,
                    'price_half_credits' => $validated['price_half_credits_by_player_id'][$id],
                    'position' => $players[$id]['position'], 'status' => $players[$id]['status'],
                    'role' => $role, 'selection_order' => $order,
                ];
            }
        }
        return $rows;
    }

    public function restore(Request $request): ?array
    {
        abort_unless(self::enabled() || self::localPilotConfigured(), 503, 'Squad saving is not yet available.');
        $scope = $request->validate(['season_id' => 'required|integer|exists:seasons,id', 'gameweek_id' => 'sometimes|integer|min:1']);
        $seasonId = (int) $scope['season_id'];
        return DB::transaction(function () use ($request, $seasonId, $scope) {
            abort_unless(DB::table('seasons')->where('id', $seasonId)->lockForUpdate()->first(), 404);
            abort_unless(self::enabledForSeason($seasonId), 503, 'Squad saving is not available for this season.');
            return $this->load((int) $request->user()->id, $seasonId, isset($scope['gameweek_id']) ? (int) $scope['gameweek_id'] : null);
        });
    }

    public function load(int $userId, int $seasonId, ?int $weekId = null): ?array
    {
        $squad = DB::table('squads')->where('user_id', $userId)->where('season_id', $seasonId)->first();
        if (! $squad) {
            return null;
        }
        $query = DB::table('squad_gameweeks')->where('squad_id', $squad->id);
        $round = $weekId === null ? $query->orderByDesc('deadline')->orderByDesc('gameweek_id')->first() : $query->where('gameweek_id', $weekId)->first();
        if (! $round) {
            return null;
        }
        $week = DB::table('gameweeks')->where('season_id', $seasonId)->where('id', $round->gameweek_id)->first();
        $deadline = Time::parse($round->deadline, 'UTC');
        $locked = ! $week || ! Time::parse($week->deadline, 'UTC')->equalTo($deadline)
            || ! app(PilotDeadlinePolicy::class)->validSchedule($week)
            || now()->utc()->greaterThanOrEqualTo($deadline);
        $players = DB::table('squad_players')->where('squad_gameweek_id', $round->id)
            ->orderBy('role')->orderBy('selection_order')->get()->map(fn ($p) => [
                'player_id' => (int) $p->player_id, 'position' => $p->position, 'status' => $p->status,
                'price_half_credits' => (int) $p->price_half_credits, 'role' => $p->role,
                'selection_order' => (int) $p->selection_order,
            ]);
        $ids = fn ($role) => $players->where('role', $role)->pluck('player_id')->values()->all();
        return [
            'id' => (int) $squad->id, 'season_id' => $seasonId, 'gameweek_id' => (int) $round->gameweek_id,
            'version' => (int) $round->version, 'rules_version' => $round->rules_version,
            'deadline' => $deadline->toIso8601String(), 'deadline_nepal' => $deadline->setTimezone('Asia/Kathmandu')->toIso8601String(),
            'locked' => $locked, 'cost_half_credits' => (int) $round->cost_half_credits,
            'remaining_half_credits' => PilotSquadRules::BUDGET_HALF_CREDITS - (int) $round->cost_half_credits,
            'player_ids' => $players->pluck('player_id')->values()->all(),
            'starter_ids' => $ids('starter'), 'reserve_keeper_id' => $ids('reserve_keeper')[0],
            'outfield_bench_ids' => $ids('outfield_bench'), 'captain_id' => (int) $round->captain_id,
            'vice_captain_id' => (int) $round->vice_captain_id, 'players' => $players->values()->all(),
            'free_transfers_start' => (int) $round->free_transfers_start, 'free_transfers_remaining' => (int) $round->free_transfers_remaining,
            'transfer_count' => (int) $round->transfer_count, 'transfer_deduction' => (int) $round->transfer_deduction,
        ];
    }
}
