<?php

namespace App\Modules\Squads;

use App\Modules\Football\PilotDeadlinePolicy;
use Carbon\CarbonImmutable as Time;
use Illuminate\Support\Facades\DB;

/** Materialize missing closed rounds without changing saved selections or scoring. */
final class SquadRoundFinalizer
{
    public function finalizeSeason(int $seasonId, TransferRules $rules): int
    {
        if (! InitialSquadService::enabledForSeason($seasonId)) {
            throw new \DomainException('Squad finalization is disabled.');
        }

        return DB::transaction(function () use ($seasonId, $rules) {
            if (! DB::table('seasons')->where('id', $seasonId)->lockForUpdate()->first()) {
                throw new \DomainException('Season not found.');
            }
            if (! InitialSquadService::enabledForSeason($seasonId)) {
                throw new \DomainException('Squad finalization is disabled for this season.');
            }
            // Use a single server-time cutoff after taking the same lock as squad writes.
            $cutoff = now()->utc()->toDateTimeString();
            $weeks = DB::table('gameweeks')->where('season_id', $seasonId)
                ->orderBy('deadline')->orderBy('id')->get();
            $created = 0;
            DB::table('squads')->where('season_id', $seasonId)->orderBy('id')
                ->chunkById(100, function ($squads) use ($weeks, $cutoff, $rules, &$created) {
                    foreach ($squads as $squad) {
                        $snapshots = DB::table('squad_gameweeks')->where('squad_id', $squad->id)
                            ->get()->keyBy('gameweek_id');
                        $initial = $snapshots->get($squad->initial_gameweek_id);
                        if (! $initial) {
                            throw new \DomainException('Initial squad snapshot is missing.');
                        }
                        // Fail closed for inconsistent schedule history; never rewrite it.
                        foreach ($snapshots as $snapshot) {
                            $week = $weeks->firstWhere('id', $snapshot->gameweek_id);
                            if (! $week || ! Time::parse($week->deadline, 'UTC')->equalTo(Time::parse($snapshot->deadline, 'UTC'))) {
                                throw new \DomainException('Saved gameweek deadline differs from the schedule.');
                            }
                            if (! app(PilotDeadlinePolicy::class)->validSchedule($week)) {
                                throw new \DomainException('Saved gameweek fixture deadline is not ready.');
                            }
                        }
                        $prior = null;
                        $entered = false;
                        $latest = $snapshots->sortBy([
                            ['deadline', 'desc'], ['gameweek_id', 'desc'],
                        ])->first();
                        foreach ($weeks as $week) {
                            if ((int) $week->id === (int) $squad->initial_gameweek_id) {
                                $entered = true;
                            }
                            if (! $entered) {
                                continue;
                            }
                            $existing = $snapshots->get($week->id);
                            if ($existing) {
                                $prior = $existing;
                                continue;
                            }
                            if ($week->deadline < $latest->deadline
                                || ($week->deadline === $latest->deadline && (int) $week->id < (int) $latest->gameweek_id)) {
                                throw new \DomainException('A gap exists before a saved gameweek; staff reconciliation is required.');
                            }
                            if (Time::parse($week->deadline, 'UTC')->greaterThan(Time::parse($cutoff, 'UTC'))) {
                                break;
                            }
                            if (! app(PilotDeadlinePolicy::class)->validSchedule($week)) {
                                throw new \DomainException('Closed gameweek fixture deadline is not ready.');
                            }
                            if (! $prior) {
                                throw new \DomainException('Prior squad snapshot is missing.');
                            }
                            $allowance = $rules->allowance((int) $prior->free_transfers_remaining);
                            $record = [
                                'season_id' => $squad->season_id, 'squad_id' => $squad->id,
                                'gameweek_id' => $week->id, 'deadline' => $week->deadline, 'version' => 1,
                                'captain_id' => $prior->captain_id, 'vice_captain_id' => $prior->vice_captain_id,
                                'cost_half_credits' => $prior->cost_half_credits, 'rules_version' => $prior->rules_version,
                                'free_transfers_start' => $allowance, 'free_transfers_remaining' => $allowance,
                                'transfer_count' => 0, 'transfer_deduction' => 0,
                                'created_at' => $cutoff, 'updated_at' => $cutoff,
                            ];
                            $players = DB::table('squad_players')->where('squad_gameweek_id', $prior->id)
                                ->get(['season_id', 'player_id', 'price_half_credits', 'position', 'status', 'role', 'selection_order']);
                            if ($players->count() !== 15) {
                                throw new \DomainException('Prior squad roster is incomplete.');
                            }
                            $id = DB::table('squad_gameweeks')->insertGetId($record);
                            DB::table('squad_players')->insert($players->map(fn ($player) =>
                                (array) $player + ['squad_gameweek_id' => $id])->all());
                            $prior = (object) ($record + ['id' => $id]);
                            $created++;
                        }
                    }
                });
            return $created;
        }, 3);
    }
}
