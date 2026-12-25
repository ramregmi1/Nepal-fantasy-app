<?php

use Illuminate\Contracts\Console\Kernel;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Date;

require __DIR__.'/../../vendor/autoload.php';
$app = require __DIR__.'/../../bootstrap/app.php';
$app->make(Kernel::class)->bootstrap();

function integrationCheck(bool $condition, string $message): void
{
    if (! $condition) {
        throw new RuntimeException($message);
    }
}

$dir = realpath((string) getenv('NF_PHASE4_FIXTURE_DIR'));
$temp = realpath((string) getenv('RUNNER_TEMP'));
integrationCheck(getenv('CI') === 'true' && getenv('NF_PHASE4_HTTP_INTEGRATION') === '1'
    && $dir !== false && $temp !== false && str_starts_with($dir, $temp.DIRECTORY_SEPARATOR)
    && app()->environment('testing') && config('app.env') === 'testing'
    && DB::connection()->getDriverName() === 'pgsql'
    && DB::connection()->getDatabaseName() === 'fantasy_integration'
    && DB::connection()->getConfig('host') === '127.0.0.1'
    && ! filled(DB::connection()->getConfig('url')), 'Refusing non-disposable HTTP integration environment.');
config(['fantasy.initial_squad_persistence' => true, 'cache.default' => 'array',
    'session.driver' => 'array', 'app.debug' => false]);

// Only these three explicit instants are accepted. There is no HTTP clock route.
function integrationTime(string $dir): void
{
    $clock = trim((string) file_get_contents($dir.'/clock'));
    integrationCheck(in_array($clock, [
        '2030-01-01T12:00:00Z', '2030-01-01T12:15:00Z', '2030-01-02T12:15:00Z',
    ], true), 'Unexpected integration clock.');
    Date::setTestNow($clock);
}
