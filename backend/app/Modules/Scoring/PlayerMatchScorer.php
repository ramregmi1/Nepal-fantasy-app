<?php

declare(strict_types=1);

namespace App\Modules\Scoring;

use InvalidArgumentException;

/** Pure calculation only. No DB, HTTP, queue, or authorization side effects. */
final class PlayerMatchScorer
{
    /**
     * @param array $roster Captured player rows: id and position.
     * @param array $events Canonical verified tuple shape: event + occurrences.
     * @param array $context Explicit complete official regulation-match facts:
     *                       complete=true, goals_conceded keyed by every roster player ID.
     *                       Relevant concessions include post-dismissal team goals.
     * No absence is inferred from a missing aggregate. Caller must prove completeness.
     */
    public function score(array $roster, array $events, array $context, ScoringRules $rules): array
    {
        if (($context['complete'] ?? false) !== true || !is_array($context['goals_conceded'] ?? null) || !$roster) {
            throw new InvalidArgumentException('Complete match context is required.');
        }
        $d = $rules->definition;
        $players = [];
        foreach ($roster as $row) {
            $id = $row['id'] ?? null;
            $position = $row['position'] ?? null;
            if (!is_int($id) || $id < 1 || isset($players[$id]) || !is_string($position) || !isset($d['goal'][$position])) {
                throw new InvalidArgumentException('Invalid or duplicate registered player.');
            }
            $players[$id] = ['position' => $position, 'minutes_played' => null, 'saves' => null,
                'goal' => 0, 'assist' => 0, 'yellow' => 0, 'red' => 0, 'own_goal' => 0,
                'penalty_missed' => 0, 'penalty_saved' => 0];
        }
        $seen = [];
        foreach ($events as $row) {
            $event = $row['event'] ?? null;
            $count = $row['occurrences'] ?? null;
            if (!is_array($event) || !is_int($count) || $count < 1 || $count > 1000) {
                throw new InvalidArgumentException('Invalid canonical event.');
            }
            $id = $event['player_id'] ?? null;
            $type = $event['type'] ?? null;
            $value = $event['value'] ?? null;
            $minute = $event['minute'] ?? null;
            if (!is_int($id) || !isset($players[$id]) || !is_string($type) || $type === 'position'
                || !array_key_exists($type, $players[$id]) || !is_int($value) || !array_key_exists('minute', $event)) {
                throw new InvalidArgumentException('Invalid player event.');
            }
            $key = json_encode([$id, $type, $minute, $value], JSON_THROW_ON_ERROR);
            if (isset($seen[$key])) {
                throw new InvalidArgumentException('Duplicate canonical tuple.');
            }
            $seen[$key] = true;
            if (in_array($type, ['minutes_played', 'saves'], true)) {
                if ($minute !== null || $count !== 1 || $value < 0 || $value > ($type === 'minutes_played' ? 90 : 1000)
                    || $players[$id][$type] !== null) {
                    throw new InvalidArgumentException('Invalid or repeated match total.');
                }
                $players[$id][$type] = $value;
            } else {
                // Minute labels are not used to infer playing intervals. Extra time/shootouts
                // are excluded from this regulation-only normalized input.
                if (!is_int($minute) || $minute < 0 || $minute > 300 || $value !== 1) {
                    throw new InvalidArgumentException('Invalid timed occurrence.');
                }
                $players[$id][$type] += $count;
            }
        }
        if (count($context['goals_conceded']) !== count($players)) {
            throw new InvalidArgumentException('Complete player concession context is required.');
        }
        $points = [];
        ksort($players);
        foreach ($players as $id => $p) {
            $position = $p['position'];
            $minutes = $p['minutes_played'];
            $conceded = $context['goals_conceded'][$id] ?? null;
            $saves = $p['saves'];
            if ($minutes === null || !is_int($conceded) || $conceded < 0 || $conceded > 1000
                || ($position === 'GK' && $saves === null)) {
                throw new InvalidArgumentException('Missing player minutes, saves or concession context.');
            }
            $saves ??= 0;
            $red = $p['red'] > 0;
            if ($p['red'] > 1 || $p['yellow'] > 2 || ($p['yellow'] === 2 && !$red)
                || ($position !== 'GK' && ($saves > 0 || $p['penalty_saved'] > 0))
                || $p['penalty_saved'] > $saves
                || ($minutes === 0 && ($p['goal'] + $p['assist'] + $p['own_goal'] + $p['penalty_missed'] + $saves > 0
                    || (!$red && $conceded > 0)))) {
                throw new InvalidArgumentException('Inconsistent match facts; reconciliation required.');
            }
            $eligible = $minutes >= $d['appearance_threshold'];
            $defensive = in_array($position, ['GK', 'DEF'], true);
            $breakdown = [
                'appearance' => $minutes === 0 ? 0 : $d['appearance'][$eligible ? 1 : 0],
                'goals' => $p['goal'] * $d['goal'][$position],
                'assists' => $p['assist'] * $d['assist'],
                'clean_sheet' => $eligible && $conceded === 0 ? $d['clean_sheet'][$position] : 0,
                'saves' => $position === 'GK' ? intdiv($saves, $d['save_group']) * $d['save_points'] : 0,
                'penalties_saved' => $p['penalty_saved'] * $d['penalty_saved'],
                'goals_conceded' => $defensive ? intdiv($conceded, $d['conceded_group']) * $d['conceded_points'] : 0,
                'discipline' => $red ? $d['red'] : $p['yellow'] * $d['yellow'],
                'own_goals' => $p['own_goal'] * $d['own_goal'],
                'penalties_missed' => $p['penalty_missed'] * $d['penalty_missed'],
            ];
            $points[$id] = ['points' => array_sum($breakdown), 'minutes_played' => $minutes,
                'dismissed' => $red, 'breakdown' => $breakdown];
        }
        return ['rule_version' => $rules->version, 'rule_hash' => $rules->hash(), 'players' => $points];
    }
}
