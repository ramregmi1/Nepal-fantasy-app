<?php

declare(strict_types=1);

namespace App\Modules\Scoring;

use InvalidArgumentException;

/** Pure final-gameweek calculation from a locked snapshot and complete verified totals. */
final class GameweekScorer
{
    public function score(array $snapshot, array $totals, ScoringRules $rules): array
    {
        $positions = $snapshot['positions'] ?? null;
        $starters = $snapshot['starters'] ?? null;
        $bench = $snapshot['bench'] ?? null;
        $captain = $snapshot['captain'] ?? null;
        $vice = $snapshot['vice'] ?? null;
        $deduction = $snapshot['transfer_deduction'] ?? null;
        if (!is_array($positions) || !is_array($starters) || !is_array($bench)
            || !array_is_list($starters) || !array_is_list($bench)
            || count($positions) !== 15 || count($starters) !== 11 || count($bench) !== 4
            || !is_int($deduction) || $deduction < 0 || $deduction % abs($rules->definition['extra_transfer']) !== 0) {
            throw new InvalidArgumentException('Invalid locked squad snapshot.');
        }
        $ids = array_merge($starters, $bench);
        foreach ($ids as $id) {
            if (!is_int($id) || $id < 1 || !isset($positions[$id])) {
                throw new InvalidArgumentException('Invalid snapshot player.');
            }
        }
        foreach ($positions as $position) {
            if (!is_string($position) || !isset($rules->definition['goal'][$position])) {
                throw new InvalidArgumentException('Invalid snapshot position.');
            }
        }
        $quota = array_count_values($positions);
        if (count(array_unique($ids)) !== 15 || count($quota) !== 4
            || ($quota['GK'] ?? 0) !== 2 || ($quota['DEF'] ?? 0) !== 5
            || ($quota['MID'] ?? 0) !== 5 || ($quota['FWD'] ?? 0) !== 3
            || !$this->legal($starters, $positions) || $positions[$bench[0]] !== 'GK'
            || $captain === $vice || !in_array($captain, $starters, true) || !in_array($vice, $starters, true)) {
            throw new InvalidArgumentException('Illegal lineup, bench or captain selection.');
        }
        foreach ($ids as $id) {
            $t = $totals[$id] ?? null;
            if (!is_array($t) || !is_int($t['points'] ?? null) || !is_int($t['minutes_played'] ?? null)
                || $t['minutes_played'] < 0 || !is_bool($t['dismissed'] ?? null)) {
                throw new InvalidArgumentException('Complete gameweek totals are required for every selected player.');
            }
        }
        $active = fn (int $id): bool => $totals[$id]['minutes_played'] > 0 || $totals[$id]['dismissed'];
        $played = fn (int $id): bool => $totals[$id]['minutes_played'] > 0;
        $lineup = $starters;
        $subs = [];
        foreach ($bench as $reserve) {
            if (!$played($reserve)) continue;
            $missing = array_values(array_filter($starters, fn (int $id) =>
                in_array($id, $lineup, true) && !$active($id)
                && (($positions[$reserve] === 'GK') === ($positions[$id] === 'GK'))));
            sort($missing, SORT_NUMERIC);
            foreach ($missing as $out) {
                $candidate = $lineup;
                $candidate[array_search($out, $lineup, true)] = $reserve;
                if (!$this->legal($candidate, $positions)) continue;
                $lineup = $candidate;
                $subs[] = ['out' => $out, 'in' => $reserve];
                break;
            }
        }
        // The approved proposal keeps a dismissed captain's multiplier even at zero minutes.
        // Vice fallback still requires positive playing time, as defined in the pilot rules.
        $effective = $active($captain) ? $captain : ($played($vice) ? $vice : null);
        $base = array_sum(array_map(fn (int $id): int => $totals[$id]['points'], $lineup));
        $bonus = $effective === null ? 0 : $totals[$effective]['points'] * ($rules->definition['captain_multiplier'] - 1);
        return ['rule_version' => $rules->version, 'rule_hash' => $rules->hash(), 'lineup' => $lineup,
            'substitutions' => $subs, 'effective_captain' => $effective, 'base_points' => $base,
            'captain_bonus' => $bonus, 'transfer_deduction' => $deduction, 'points' => $base + $bonus - $deduction];
    }

    private function legal(array $lineup, array $positions): bool
    {
        $counts = array_count_values(array_map(fn (int $id): string => $positions[$id], $lineup));
        return ($counts['GK'] ?? 0) === 1 && ($counts['DEF'] ?? 0) >= 3 && ($counts['DEF'] ?? 0) <= 5
            && ($counts['MID'] ?? 0) >= 2 && ($counts['MID'] ?? 0) <= 5
            && ($counts['FWD'] ?? 0) >= 1 && ($counts['FWD'] ?? 0) <= 3;
    }
}
