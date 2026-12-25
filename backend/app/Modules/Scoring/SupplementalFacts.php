<?php

declare(strict_types=1);

namespace App\Modules\Scoring;

use InvalidArgumentException;

/** Validate independently reported goal links and concession references against verified tuples. */
final class SupplementalFacts
{
    public function normalize(array $input, array $fixture, array $roster, array $events): array
    {
        if (($input['disposition'] ?? null) !== 'completed_regulation'
            || !is_int($input['home_score'] ?? null) || !is_int($input['away_score'] ?? null)
            || min($input['home_score'], $input['away_score']) < 0
            || !is_array($input['goals'] ?? null) || !array_is_list($input['goals'])
            || !is_array($input['concessions'] ?? null) || !array_is_list($input['concessions'])) {
            throw new InvalidArgumentException('Complete regulation facts required.');
        }
        $clubs = array_column($roster, 'club_id', 'id');
        $expected = [];
        foreach ($events as $row) {
            $e = $row['event'];
            if (in_array($e['type'], ['goal','own_goal','assist'], true)) {
                $key = $this->key($e['player_id'], $e['type'], $e['minute']);
                $expected[$key] = ($expected[$key] ?? 0) + $row['occurrences'];
            }
        }
        $actual = [];
        $goals = [];
        $beneficiary = [];
        $scores = [(int) $fixture['home_id'] => 0, (int) $fixture['away_id'] => 0];
        $lastMinute = -1;
        foreach ($input['goals'] as $index => $goal) {
            $id = $goal['scorer_id'] ?? null;
            $minute = $goal['minute'] ?? null;
            $own = $goal['own_goal'] ?? null;
            $assist = $goal['assist_id'] ?? null;
            if (!is_int($id) || !isset($clubs[$id]) || !is_int($minute) || $minute < 0 || $minute > 300
                || $minute < $lastMinute || !is_bool($own) || !array_key_exists('assist_id', $goal)
                || ($assist !== null && (!is_int($assist) || $assist === $id || $own
                    || !isset($clubs[$assist]) || $clubs[$assist] !== $clubs[$id]))) {
                throw new InvalidArgumentException('Invalid goal attribution.');
            }
            $lastMinute = $minute;
            $team = $clubs[$id];
            if (!array_key_exists($team, $scores)) throw new InvalidArgumentException('Foreign club.');
            if ($own) $team = $team === (int) $fixture['home_id'] ? (int) $fixture['away_id'] : (int) $fixture['home_id'];
            $scores[$team]++;
            $beneficiary[$index] = $team;
            $key = $this->key($id, $own ? 'own_goal' : 'goal', $minute);
            $actual[$key] = ($actual[$key] ?? 0) + 1;
            if ($assist !== null) {
                $key = $this->key($assist, 'assist', $minute);
                $actual[$key] = ($actual[$key] ?? 0) + 1;
            }
            $goals[] = ['scorer_id'=>$id,'minute'=>$minute,'own_goal'=>$own,'assist_id'=>$assist];
        }
        ksort($actual); ksort($expected);
        if ($actual !== $expected || $scores[$fixture['home_id']] !== $input['home_score']
            || $scores[$fixture['away_id']] !== $input['away_score']) {
            throw new InvalidArgumentException('Goal and assist evidence differs from verified events or score.');
        }
        $concessions = [];
        foreach ($input['concessions'] as $row) {
            $id = $row['player_id'] ?? null;
            $indexes = $row['goal_indexes'] ?? null;
            if (!is_int($id) || !isset($clubs[$id]) || isset($concessions[$id])
                || !is_array($indexes) || !array_is_list($indexes)) {
                throw new InvalidArgumentException('Invalid or duplicate player context.');
            }
            $seen = [];
            foreach ($indexes as $idx) {
                if (!is_int($idx) || !isset($beneficiary[$idx]) || isset($seen[$idx]) || $beneficiary[$idx] === $clubs[$id]) {
                    throw new InvalidArgumentException('Invalid conceded goal reference.');
                }
                $seen[$idx] = true;
            }
            sort($indexes, SORT_NUMERIC);
            $concessions[$id] = $indexes;
        }
        if (count($concessions) !== count($clubs)) throw new InvalidArgumentException('Every captured player needs context.');
        ksort($concessions, SORT_NUMERIC);
        return ['disposition'=>'completed_regulation','home_score'=>$input['home_score'],
            'away_score'=>$input['away_score'],'goals'=>$goals,'concessions'=>$concessions];
    }

    private function key(int $id, string $type, int $minute): string
    {
        return json_encode([$id,$type,$minute], JSON_THROW_ON_ERROR);
    }

    public function scoringContext(array $normalized): array
    {
        return ['complete'=>true,'goals_conceded'=>array_map('count',$normalized['concessions'])];
    }
}
