<?php

namespace App\Modules\Squads;

use Illuminate\Validation\ValidationException;

/** Pure approved pilot transfer arithmetic and explicit same-position delta. */
final class TransferRules
{
    public function allowance(int $previousRemaining): int
    {
        return 2 + min(1, max(0, $previousRemaining));
    }

    public function evaluate(array $old, array $new, array $pairs, int $remaining, int $count, int $deduction): array
    {
        $removed = array_diff_key($old, $new);
        $added = array_diff_key($new, $old);
        $matchedOut = [];
        $matchedIn = [];
        foreach ($pairs as $pair) {
            $out = (int) $pair['outgoing_player_id'];
            $in = (int) $pair['incoming_player_id'];
            if (! isset($removed[$out], $added[$in]) || isset($matchedOut[$out]) || isset($matchedIn[$in])
                || $removed[$out]['position'] !== $added[$in]['position']) {
                throw ValidationException::withMessages(['replacements' => 'Each removed player must be paired once with a new player of the same position.']);
            }
            $matchedOut[$out] = true;
            $matchedIn[$in] = true;
        }
        if (count($removed) !== count($matchedOut) || count($added) !== count($matchedIn)) {
            throw ValidationException::withMessages(['replacements' => 'Replacements must match the complete roster change.']);
        }
        foreach (array_intersect_key($old, $new) as $id => $player) {
            if ($new[$id]['position'] !== $player['position'] || $new[$id]['price_half_credits'] !== $player['price_half_credits']) {
                throw ValidationException::withMessages(['player_ids' => 'A retained player has changed price or position. Staff reconciliation is required.']);
            }
        }
        $number = count($pairs);
        $extra = max(0, $number - $remaining);
        return [
            'batch_count' => $number, 'batch_deduction' => 4 * $extra,
            'free_transfers_remaining' => max(0, $remaining - $number),
            'transfer_count' => $count + $number, 'transfer_deduction' => $deduction + 4 * $extra,
        ];
    }
}
