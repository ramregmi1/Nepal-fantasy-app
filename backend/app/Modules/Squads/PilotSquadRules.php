<?php

namespace App\Modules\Squads;

/**
 * Pure Phase 3 rule-validation preparation for the owner-approved pilot.
 * No database access, persistence, request wiring, transfers or scoring.
 * Callers must load authoritative player records from the selected season.
 * Normalize database DECIMAL prices to exact strings (never rounded floats).
 */
final class PilotSquadRules
{
    public const VERSION = '1.0';

    public const BUDGET_HALF_CREDITS = 200;

    public const QUOTAS = ['GK' => 2, 'DEF' => 5, 'MID' => 5, 'FWD' => 3];

    private const STARTER_LIMITS = ['GK' => [1, 1], 'DEF' => [3, 5], 'MID' => [2, 5], 'FWD' => [1, 3]];

    public function validate(
        int $seasonId,
        array $players,
        array $starterIds,
        int $reserveKeeperId,
        array $outfieldBenchIds,
        int $captainId,
        int $viceCaptainId,
    ): array {
        $errors = [];
        $roster = [];
        $counts = array_fill_keys(array_keys(self::QUOTAS), 0);
        $injured = [];
        $cost = 0;
        $prices = [];
        $completeCost = true;

        if (! array_is_list($players) || count($players) !== 15) {
            $errors['squad_size'][] = 'Select exactly 15 players.';
        }
        foreach ($players as $player) {
            if (! is_array($player) || ! is_int($player['id'] ?? null) || $player['id'] <= 0
                || ! is_int($player['season_id'] ?? null) || $player['season_id'] !== $seasonId
                || ! is_string($player['position'] ?? null) || ! isset(self::QUOTAS[$player['position']])
                || ! in_array($player['status'] ?? null, ['active', 'injured'], true)) {
                $errors['eligibility'][] = 'Every player must be registered in the selected season with a valid position and status.';
                $completeCost = false;
                continue;
            }

            $id = $player['id'];
            if (isset($roster[$id])) {
                $errors['duplicates'][] = 'A player may only appear once in the squad.';
                $completeCost = false;
                continue;
            }
            $roster[$id] = $player;
            $counts[$player['position']]++;
            if ($player['status'] === 'injured') {
                $injured[] = $id;
            }
            $units = self::halfCredits($player['price'] ?? null);
            if ($units === null) {
                $errors['price'][] = 'Every registered price must be in nonnegative half-credit increments.';
                $completeCost = false;
            } else {
                $cost += $units;
                $prices[$id] = $units;
            }
        }
        if ($counts !== self::QUOTAS) {
            $errors['position_quotas'][] = 'Select 2 GK, 5 DEF, 5 MID and 3 FWD.';
        }
        if ($completeCost && $cost > self::BUDGET_HALF_CREDITS) {
            $errors['budget'][] = 'The squad exceeds 100 virtual credits.';
        }

        $starterSet = $this->selection($starterIds, $roster, 11, 'starters', $errors);
        $formation = array_fill_keys(array_keys(self::QUOTAS), 0);
        foreach (array_keys($starterSet) as $id) {
            $formation[$roster[$id]['position']]++;
        }
        foreach (self::STARTER_LIMITS as $position => [$minimum, $maximum]) {
            if ($formation[$position] < $minimum || $formation[$position] > $maximum) {
                $errors['formation'][] = 'Starting XI must have 1 GK, 3–5 DEF, 2–5 MID and 1–3 FWD.';
                break;
            }
        }

        $bench = $this->selection($outfieldBenchIds, $roster, 3, 'bench', $errors);
        foreach (array_keys($bench) as $id) {
            if ($roster[$id]['position'] === 'GK') {
                $errors['bench'][] = 'The ordered outfield bench cannot contain a goalkeeper.';
            }
        }
        if (! isset($roster[$reserveKeeperId]) || $roster[$reserveKeeperId]['position'] !== 'GK'
            || isset($bench[$reserveKeeperId])) {
            $errors['bench'][] = 'Choose one distinct reserve goalkeeper from the squad.';
        }
        $reserve = isset($roster[$reserveKeeperId]) ? [$reserveKeeperId => true] : [];
        $bench += $reserve;
        if (array_intersect_key($starterSet, $bench) !== [] || count($bench) !== 4
            || count($starterSet + $bench) !== count($roster)) {
            $errors['bench'][] = 'The bench must be exactly the four non-starting squad players.';
        }
        if (! isset($starterSet[$captainId])) {
            $errors['captain'][] = 'Captain must be in the starting XI.';
        }
        if (! isset($starterSet[$viceCaptainId]) || $viceCaptainId === $captainId) {
            $errors['vice_captain'][] = 'Vice-captain must be a different starting player.';
        }

        return [
            'valid' => $errors === [],
            'errors' => $errors,
            'cost_half_credits' => $completeCost ? $cost : null,
            'position_counts' => $counts,
            'price_half_credits_by_player_id' => $prices,
            'formation' => $formation,
            'injured_player_ids' => $injured,
        ];
    }

    /** Parse authoritative DECIMAL values without floating-point rounding. */
    public static function halfCredits(mixed $value): ?int
    {
        if (! is_string($value) && ! is_int($value)) {
            return null;
        }
        if (! preg_match('/\A([0-9]{1,8})(?:\.(0|00|5|50))?\z/', (string) $value, $parts)) {
            return null;
        }

        return 2 * (int) $parts[1] + (in_array($parts[2] ?? '', ['5', '50'], true) ? 1 : 0);
    }

    /** Preserve list order and reject duplicates, foreign IDs and non-integer IDs. */
    private function selection(array $ids, array $roster, int $size, string $field, array &$errors): array
    {
        $selected = [];
        if (! array_is_list($ids) || count($ids) !== $size) {
            $errors[$field][] = "Select exactly $size distinct players.";
        }
        foreach ($ids as $id) {
            if (! is_int($id) || ! isset($roster[$id]) || isset($selected[$id])) {
                $errors[$field][] = 'Selection must contain unique player IDs from the squad.';
                continue;
            }
            $selected[$id] = true;
        }

        return $selected;
    }
}
