<?php

declare(strict_types=1);

namespace App\Modules\Scoring;

/** Immutable approved pilot rule snapshot. Not an activation mechanism. */
final readonly class ScoringRules
{
    private function __construct(public string $version, public array $definition) {}

    public static function pilot(): self
    {
        return new self('NF-SCORING-v1.0', [
            'appearance' => [1, 2], 'appearance_threshold' => 60,
            'goal' => ['GK' => 10, 'DEF' => 6, 'MID' => 5, 'FWD' => 4],
            'assist' => 3, 'clean_sheet' => ['GK' => 4, 'DEF' => 4, 'MID' => 1, 'FWD' => 0],
            'save_group' => 3, 'save_points' => 1, 'penalty_saved' => 5,
            'conceded_group' => 2, 'conceded_points' => -1,
            'yellow' => -1, 'red' => -3, 'own_goal' => -2, 'penalty_missed' => -2,
            'captain_multiplier' => 2, 'extra_transfer' => -4,
        ]);
    }

    public function hash(): string
    {
        return hash('sha256', json_encode([$this->version, $this->definition], JSON_THROW_ON_ERROR));
    }
}
