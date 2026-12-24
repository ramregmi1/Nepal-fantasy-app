<?php

use App\Modules\Squads\PilotSquadRules;

/** All players are fictional, with intentionally shared club membership. */
function pilotRoster(): array
{
    $positions = ['GK', 'GK', 'DEF', 'DEF', 'DEF', 'DEF', 'DEF', 'MID', 'MID', 'MID', 'MID', 'MID', 'FWD', 'FWD', 'FWD'];
    return array_map(fn ($position, $index) => [
        'id' => $index + 1, 'season_id' => 10, 'position' => $position,
        'club_id' => 99, 'price' => '6.50', 'status' => $index === 7 ? 'injured' : 'active',
    ], $positions, array_keys($positions));
}

function pilotSelection(array $players, int $def = 3, int $mid = 4, int $fwd = 3): array
{
    $starters = [1, ...array_slice(range(3, 7), 0, $def), ...array_slice(range(8, 12), 0, $mid), ...array_slice(range(13, 15), 0, $fwd)];
    $bench = array_values(array_diff(range(3, 15), $starters));
    return (new PilotSquadRules)->validate(10, $players, $starters, 2, $bench, 1, $starters[1]);
}

it('accepts every approved formation, injured players and unlimited club membership', function (int $def, int $mid, int $fwd) {
    $result = pilotSelection(pilotRoster(), $def, $mid, $fwd);
    expect($result['valid'])->toBeTrue()
        ->and($result['cost_half_credits'])->toBe(195)
        ->and($result['position_counts'])->toBe(PilotSquadRules::QUOTAS)
        ->and($result['injured_player_ids'])->toBe([8]);
})->with([[3,4,3], [3,5,2], [4,3,3], [4,4,2], [4,5,1], [5,2,3], [5,3,2], [5,4,1]]);

it('accepts exactly 100 credits and rejects one half-credit over budget', function () {
    $players = pilotRoster();
    $players[0]['price'] = '9.00';
    expect(pilotSelection($players)['valid'])->toBeTrue()
        ->and(pilotSelection($players)['cost_half_credits'])->toBe(200);
    $players[0]['price'] = '9.50';
    expect(pilotSelection($players)['errors'])->toHaveKey('budget')
        ->and(pilotSelection($players)['cost_half_credits'])->toBe(201);
});

it('rejects prices that are not half-credit amounts', function (mixed $price) {
    $players = pilotRoster();
    $players[0]['price'] = $price;
    $result = pilotSelection($players);
    expect($result['valid'])->toBeFalse()->and($result['errors'])->toHaveKey('price')
        ->and($result['cost_half_credits'])->toBeNull();
})->with([['6.25'], ['-1.00'], ['6.01'], ['6.500'], ['1e2'], ['bad'], [6.5], [null]]);

it('rejects short rosters, duplicate and foreign players and wrong quotas', function () {
    $players = pilotRoster();
    expect(pilotSelection(array_slice($players, 0, 14))['errors'])->toHaveKey('squad_size');
    $players[14] = $players[13];
    expect(pilotSelection($players)['errors'])->toHaveKey('duplicates');
    $players = pilotRoster();
    $players[0]['season_id'] = 11;
    expect(pilotSelection($players)['errors'])->toHaveKey('eligibility');
    $players = pilotRoster();
    $players[0]['position'] = 'MID';
    expect(pilotSelection($players)['errors'])->toHaveKey('position_quotas');
});

it('rejects illegal formation, duplicate starters, invalid bench and captain selections', function () {
    $players = pilotRoster();
    $rules = new PilotSquadRules;
    $validStarters = [1,3,4,5,8,9,10,11,13,14,15];
    $result = $rules->validate(10, $players, [1,2,3,4,8,9,10,11,13,14,15], 2, [5,6,7], 1, 2);
    expect($result['errors'])->toHaveKey('formation')->toHaveKey('bench');
    $result = $rules->validate(10, $players, [1,3,3,5,8,9,10,11,13,14,15], 2, [6,7,12], 1, 3);
    expect($result['errors'])->toHaveKey('starters');
    $result = $rules->validate(10, $players, $validStarters, 2, [6,7,12], 6, 6);
    expect($result['errors'])->toHaveKey('captain')->toHaveKey('vice_captain');
    $result = $rules->validate(10, $players, $validStarters, 2, [6,7,12], 1, 1);
    expect($result['errors'])->toHaveKey('vice_captain');
    $result = $rules->validate(10, $players, $validStarters, 1, [6,7,12], 1, 3);
    expect($result['errors'])->toHaveKey('bench');
});
