<?php

declare(strict_types=1);

use App\Modules\Scoring\ScoringRules;
use Tests\Scoring\BatchEvidenceAudit;

// Local CLI only. No app bootstrap, database, network or persistence.
if (PHP_SAPI !== 'cli') {
    exit(2);
}
require __DIR__.'/../../vendor/autoload.php';
require_once __DIR__.'/BatchEvidenceAudit.php';

if ($argc === 2 && $argv[1] === '--rule-info') {
    $rules = ScoringRules::pilot();
    echo json_encode(['schema_version' => 1, 'rule_version' => $rules->version,
        'rule_hash' => $rules->hash()], JSON_PRETTY_PRINT | JSON_THROW_ON_ERROR).PHP_EOL;
    exit(0);
}

try {
    if ($argc !== 3 || !in_array($argv[1], ['synthetic', 'evidence'], true)
        || !is_file($argv[2]) || !is_readable($argv[2])) {
        throw new InvalidArgumentException('Usage: php tests/Scoring/audit-batch.php synthetic|evidence <local-json-file>');
    }
    $raw = file_get_contents($argv[2], false, null, 0, 20_000_001);
    if ($raw === false || strlen($raw) > 20_000_000) {
        throw new InvalidArgumentException('Input exceeds the 20 MB limit or cannot be read.');
    }
    $report = (new BatchEvidenceAudit())->compare(json_decode($raw, true, 512, JSON_THROW_ON_ERROR), $argv[1]);
    $report['input_sha256'] = hash('sha256', $raw);
    echo json_encode($report, JSON_THROW_ON_ERROR | JSON_PRETTY_PRINT).PHP_EOL;
    exit(match ($report['status']) {
        'mismatch' => 1,
        'insufficient_candidates' => 3,
        default => 0,
    });
} catch (Throwable $e) {
    // Errors do not echo private input or source labels.
    fwrite(STDERR, "Invalid batch or evidence structure; no acceptance result.\n");
    exit(2);
}
