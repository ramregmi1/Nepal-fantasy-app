<?php

use App\Modules\Scoring\ScoringRules;
use Tests\Scoring\BatchEvidenceAudit;

require_once __DIR__.'/../Scoring/BatchEvidenceAudit.php';

function scoringAuditBatch(): array
{
    return json_decode(file_get_contents(__DIR__.'/../Scoring/synthetic-batch.json'), true, 512, JSON_THROW_ON_ERROR);
}

it('matches independent synthetic arithmetic and never treats it as real evidence', function () {
    $batch = scoringAuditBatch();
    $report = (new BatchEvidenceAudit())->compare($batch, 'synthetic');
    expect($report['status'])->toBe('synthetic_only')
        ->and($report['matching_synthetic_matches'])->toBe(1)
        ->and($report['players_checked'])->toBe(3)
        ->and($report['player_mismatches'])->toBe(0)
        ->and($report['numerical_target_met'])->toBeFalse()
        ->and($report['acceptance_gate_cleared'])->toBeFalse();
    $batch['matches'] = array_map(function ($index) use ($batch) {
        return array_replace($batch['matches'][0], ['match_id' => "SYNTHETIC-$index", 'source_ref' => "synthetic source $index"]);
    }, range(1, 20));
    $report = (new BatchEvidenceAudit())->compare($batch, 'evidence');
    expect($report['matching_synthetic_matches'])->toBe(20)
        ->and($report['matching_candidate_matches'])->toBe(0)
        ->and($report['status'])->toBe('insufficient_candidates')
        ->and($report['numerical_target_met'])->toBeFalse();
});

it('reports individual differences and blocks the numerical target on any mismatch', function () {
    $batch = scoringAuditBatch();
    $batch['matches'][0]['expected'][0]['points'] = 99;
    $report = (new BatchEvidenceAudit())->compare($batch, 'synthetic');
    expect($report['status'])->toBe('mismatch')
        ->and($report['player_mismatches'])->toBe(1)
        ->and($report['matches'][0]['differences'])->toBe([['player_id' => 1, 'expected' => 99, 'actual' => 6]])
        ->and($report['numerical_target_met'])->toBeFalse();
});

it('rejects duplicate match IDs, source locators and non-independent labels', function () {
    $batch = scoringAuditBatch();
    $audit = new BatchEvidenceAudit();
    $duplicate = $batch;
    $duplicate['matches'][] = array_replace($batch['matches'][0], ['source_ref' => 'other fictional source']);
    expect(fn () => $audit->compare($duplicate, 'synthetic'))->toThrow(InvalidArgumentException::class);
    $duplicate['matches'][1] = array_replace($batch['matches'][0], ['match_id' => 'SYNTHETIC-TWO']);
    expect(fn () => $audit->compare($duplicate, 'synthetic'))->toThrow(InvalidArgumentException::class);
    $batch['matches'][0]['expected_calculator'] = strtoupper($batch['matches'][0]['facts_preparer']);
    expect(fn () => $audit->compare($batch, 'synthetic'))->toThrow(InvalidArgumentException::class);
});

it('requires exact rules, complete expected roster and valid supplemental facts', function () {
    $audit = new BatchEvidenceAudit();
    $batch = scoringAuditBatch();
    $batch['rule_hash'] = str_repeat('0', 64);
    expect(fn () => $audit->compare($batch, 'synthetic'))->toThrow(InvalidArgumentException::class);
    $batch = scoringAuditBatch();
    array_pop($batch['matches'][0]['expected']);
    expect(fn () => $audit->compare($batch, 'synthetic'))->toThrow(InvalidArgumentException::class);
    $batch = scoringAuditBatch();
    $batch['matches'][0]['expected'][] = $batch['matches'][0]['expected'][0];
    expect(fn () => $audit->compare($batch, 'synthetic'))->toThrow(InvalidArgumentException::class);
    $batch = scoringAuditBatch();
    $batch['matches'][0]['facts']['home_score'] = 2;
    expect(fn () => $audit->compare($batch, 'synthetic'))->toThrow(InvalidArgumentException::class);
    $batch = scoringAuditBatch();
    $batch['matches'][0]['facts']['disposition'] = 'abandoned';
    expect(fn () => $audit->compare($batch, 'synthetic'))->toThrow(InvalidArgumentException::class);
});

it('separates candidate arithmetic thresholds from human acceptance even with twenty claimed records', function () {
    // Fictional in-memory records simulate metadata labels; they are never real evidence.
    $batch = scoringAuditBatch();
    $batch['matches'] = array_map(function ($index) use ($batch) {
        return array_replace($batch['matches'][0], ['kind' => 'official_regulation',
            'match_id' => "MOCK-$index", 'source_ref' => "MOCK source $index"]);
    }, range(1, 20));
    $audit = new BatchEvidenceAudit();
    expect(fn () => $audit->compare($batch, 'synthetic'))->toThrow(InvalidArgumentException::class);
    $report = $audit->compare($batch, 'evidence');
    expect($report['status'])->toBe('candidate_threshold_met_review_required')
        ->and($report['matching_candidate_matches'])->toBe(20)
        ->and($report['numerical_target_met'])->toBeTrue()
        ->and($report['human_review_required'])->toBeTrue()
        ->and($report['acceptance_gate_cleared'])->toBeFalse();
    array_pop($batch['matches']);
    expect($audit->compare($batch, 'evidence')['status'])->toBe('insufficient_candidates');
});

it('runs the offline CLI with explicit success and insufficient-evidence exit codes', function () {
    $script = __DIR__.'/../Scoring/audit-batch.php';
    $fixture = __DIR__.'/../Scoring/synthetic-batch.json';
    $info = new \Symfony\Component\Process\Process([PHP_BINARY, $script, '--rule-info']);
    $info->mustRun();
    expect(json_decode($info->getOutput(), true, 512, JSON_THROW_ON_ERROR)['rule_hash'])->toBe(ScoringRules::pilot()->hash());
    $synthetic = new \Symfony\Component\Process\Process([PHP_BINARY, $script, 'synthetic', $fixture]);
    $synthetic->mustRun();
    $report = json_decode($synthetic->getOutput(), true, 512, JSON_THROW_ON_ERROR);
    expect($report['input_sha256'])->toBe(hash_file('sha256', $fixture))
        ->and($report['acceptance_gate_cleared'])->toBeFalse();
    $evidence = new \Symfony\Component\Process\Process([PHP_BINARY, $script, 'evidence', $fixture]);
    expect($evidence->run())->toBe(3);
    expect(json_decode($evidence->getOutput(), true, 512, JSON_THROW_ON_ERROR)['numerical_target_met'])->toBeFalse();
    $invalid = new \Symfony\Component\Process\Process([PHP_BINARY, $script, 'unknown', $fixture]);
    expect($invalid->run())->toBe(2);
});
