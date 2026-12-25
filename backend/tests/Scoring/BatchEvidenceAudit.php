<?php

declare(strict_types=1);

namespace Tests\Scoring;

use App\Modules\Scoring\PlayerMatchScorer;
use App\Modules\Scoring\ScoringRules;
use App\Modules\Scoring\SupplementalFacts;
use InvalidArgumentException;

/** Offline arithmetic evidence checker; never a publication or acceptance gate. */
final class BatchEvidenceAudit
{
    public const REQUIRED_MATCHES = 20;

    private static function require(bool $valid, string $message): void
    {
        if (!$valid) {
            throw new InvalidArgumentException($message);
        }
    }

    private static function label(mixed $value): string
    {
        self::require(is_string($value) && trim($value) !== '' && strlen($value) <= 300
            && !preg_match('/[\x00-\x1f\x7f]/', $value), 'Missing or invalid evidence label.');
        return trim($value);
    }

    public function compare(array $batch, string $mode): array
    {
        $rules = ScoringRules::pilot();
        self::require(in_array($mode, ['synthetic', 'evidence'], true), 'Unknown audit mode.');
        self::require(($batch['schema_version'] ?? null) === 1 && ($batch['rule_version'] ?? null) === $rules->version
            && ($batch['rule_hash'] ?? null) === $rules->hash(), 'Rule version or hash mismatch.');
        $matches = $batch['matches'] ?? null;
        self::require(is_array($matches) && array_is_list($matches) && count($matches) >= 1
            && count($matches) <= 1000, 'A nonempty match list is required.');
        $ids = $sources = [];
        $results = [];
        $candidateMatches = $syntheticMatches = $mismatches = $playerChecks = 0;
        foreach ($matches as $case) {
            self::require(is_array($case), 'Invalid match record.');
            $id = self::label($case['match_id'] ?? null);
            self::require((bool) preg_match('/^[a-zA-Z0-9][a-zA-Z0-9_.:-]{0,99}$/D', $id), 'Invalid match ID.');
            $kind = $case['kind'] ?? null;
            self::require(in_array($kind, ['synthetic', 'official_regulation'], true)
                && ($mode === 'evidence' || $kind === 'synthetic'), 'Unexpected evidence kind.');
            $source = self::label($case['source_ref'] ?? null);
            $calc = self::label($case['calculation_ref'] ?? null);
            $preparer = self::label($case['facts_preparer'] ?? null);
            $calculator = self::label($case['expected_calculator'] ?? null);
            self::require(strcasecmp($preparer, $calculator) !== 0 && strcasecmp($source, $calc) !== 0,
                'Separate preparer, calculator and calculation record are required.');
            self::require(!isset($ids[strtolower($id)]) && !isset($sources[strtolower($source)]),
                'Duplicate match ID or source locator.');
            $ids[strtolower($id)] = $sources[strtolower($source)] = true;

            $fixture = $case['fixture'] ?? null;
            $roster = $case['roster'] ?? null;
            $events = $case['events'] ?? null;
            $facts = $case['facts'] ?? null;
            $expected = $case['expected'] ?? null;
            self::require(is_array($fixture) && is_int($fixture['home_id'] ?? null)
                && is_int($fixture['away_id'] ?? null) && min($fixture['home_id'], $fixture['away_id']) > 0
                && $fixture['home_id'] !== $fixture['away_id'], 'Two distinct registered clubs are required.');
            self::require(is_array($roster) && array_is_list($roster) && count($roster) >= 2 && count($roster) <= 1000
                && is_array($events) && array_is_list($events) && count($events) <= 10000
                && is_array($facts) && is_array($expected) && array_is_list($expected), 'Invalid fixture structure.');
            $clubs = [];
            $players = [];
            foreach ($roster as $row) {
                self::require(is_array($row) && is_int($row['id'] ?? null) && $row['id'] > 0
                    && !isset($players[$row['id']]) && in_array($row['club_id'] ?? null,
                        [$fixture['home_id'], $fixture['away_id']], true), 'Invalid or duplicate roster player.');
                $players[$row['id']] = true;
                $clubs[$row['club_id']] = true;
            }
            self::require(count($clubs) === 2, 'Both clubs must be represented.');
            // Validate the event shape with the pure scorer after linked facts have been reconciled.
            // Reject malformed tuples before the supplemental validator can index them.
            foreach ($events as $row) {
                self::require(is_array($row) && is_array($row['event'] ?? null)
                    && is_int($row['occurrences'] ?? null)
                    && is_int($row['event']['player_id'] ?? null)
                    && is_string($row['event']['type'] ?? null)
                    && array_key_exists('minute', $row['event'])
                    && is_int($row['event']['value'] ?? null)
                    && ($row['event']['minute'] === null || is_int($row['event']['minute'])),
                    'Malformed event tuple.');
                if (in_array($row['event']['type'], ['goal', 'own_goal', 'assist'], true)) {
                    self::require(is_int($row['event']['minute']), 'Goal and assist minutes must be explicit.');
                }
            }
            foreach (['goals', 'concessions'] as $key) {
                self::require(is_array($facts[$key] ?? null) && array_is_list($facts[$key]), 'Malformed supplemental facts.');
                foreach ($facts[$key] as $row) {
                    self::require(is_array($row), 'Malformed supplemental row.');
                }
            }
            $validator = new SupplementalFacts();
            $normalized = $validator->normalize($facts, $fixture, $roster, $events);
            $actual = (new PlayerMatchScorer())->score($roster, $events, $validator->scoringContext($normalized), $rules)['players'];
            $want = [];
            foreach ($expected as $row) {
                self::require(is_array($row) && is_int($row['player_id'] ?? null)
                    && isset($players[$row['player_id']]) && !isset($want[$row['player_id']])
                    && is_int($row['points'] ?? null), 'Expected points must be unique integers for registered players.');
                $want[$row['player_id']] = $row['points'];
            }
            self::require(count($want) === count($actual), 'Expected points must cover every captured player.');
            $differences = [];
            foreach ($actual as $player => $result) {
                $playerChecks++;
                if ($result['points'] !== $want[$player]) {
                    $differences[] = ['player_id' => $player, 'expected' => $want[$player], 'actual' => $result['points']];
                }
            }
            $mismatches += count($differences);
            if ($differences === []) {
                if ($kind === 'synthetic') {
                    $syntheticMatches++;
                } else {
                    $candidateMatches++;
                }
            }
            $results[] = ['match_id' => $id, 'kind' => $kind, 'player_checks' => count($actual),
                'status' => $differences === [] ? 'matching' : 'mismatch', 'differences' => $differences];
        }
        $target = $mode === 'evidence' && $candidateMatches >= self::REQUIRED_MATCHES && $mismatches === 0;
        $status = $mismatches > 0 ? 'mismatch' : ($mode === 'synthetic' ? 'synthetic_only' :
            ($target ? 'candidate_threshold_met_review_required' : 'insufficient_candidates'));
        return [
            'rule_version' => $rules->version, 'rule_hash' => $rules->hash(), 'mode' => $mode,
            'status' => $status, 'matches_checked' => count($results), 'players_checked' => $playerChecks,
            'matching_synthetic_matches' => $syntheticMatches, 'matching_candidate_matches' => $candidateMatches,
            'player_mismatches' => $mismatches, 'required_candidate_matches' => self::REQUIRED_MATCHES,
            'numerical_target_met' => $target, 'human_review_required' => true, 'acceptance_gate_cleared' => false,
            'matches' => $results,
        ];
    }
}
