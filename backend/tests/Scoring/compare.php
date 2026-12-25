<?php
// CLI only, reads explicitly supplied synthetic or independently calculated JSON.
// Never queries or writes application data.
declare(strict_types=1);

use App\Modules\Scoring\PlayerMatchScorer;
use App\Modules\Scoring\ScoringRules;

if (PHP_SAPI !== 'cli' || $argc !== 2) {
    exit(2);
}
require __DIR__.'/../../vendor/autoload.php';
try {
    $fixture = json_decode(file_get_contents($argv[1]), true, 512, JSON_THROW_ON_ERROR);
    if (!is_string($fixture['match'] ?? null) || !is_array($fixture['expected'] ?? null)) {
        throw new InvalidArgumentException('Match label and independent expected points required.');
    }
    $actual = (new PlayerMatchScorer())->score($fixture['roster'], $fixture['events'], $fixture['context'], ScoringRules::pilot())['players'];
    $expected = $fixture['expected'];
    $failed = false;
    foreach (array_unique(array_merge(array_keys($actual), array_keys($expected))) as $id) {
        $want = $expected[$id] ?? null;
        $got = $actual[$id]['points'] ?? null;
        $ok = is_int($want) && $want === $got;
        $failed = $failed || !$ok;
        printf("%s | player %s | expected %s | actual %s | %s\n",
            $fixture['match'], $id, json_encode($want), json_encode($got), $ok ? 'PASS' : 'FAIL');
    }
    exit($failed ? 1 : 0);
} catch (Throwable $e) {
    fwrite(STDERR, "Scoring comparison failed: invalid or incomplete fixture.\n");
    exit(2);
}
