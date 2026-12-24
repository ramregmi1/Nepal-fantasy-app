<?php

use Illuminate\Support\Facades\DB;

it('runs the suite on the explicitly requested disposable CI database', function () {
    $expected = getenv('NEPAL_FANTASY_EXPECT_TEST_DB');

    if ($expected === false) {
        expect(in_array(DB::connection()->getDriverName(), ['sqlite', 'pgsql'], true))->toBeTrue();

        return;
    }

    expect(DB::connection()->getDriverName())->toBe($expected);
    expect(DB::connection()->getDatabaseName())->toBe($expected === 'sqlite' ? ':memory:' : 'fantasy_test');
});
