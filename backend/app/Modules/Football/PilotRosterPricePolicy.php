<?php

namespace App\Modules\Football;

use App\Modules\Squads\PilotSquadRules;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/** Pilot registration freeze; callers must hold the shared season lock. */
final class PilotRosterPricePolicy
{
    /** Incoming values have already passed staff numeric/decimal validation. */
    private function error(mixed $price, ?string $registered): ?string
    {
        $requested = PilotSquadRules::halfCredits(is_float($price) ? (string) $price : $price);
        if ($requested === null) {
            return 'Player price must be a nonnegative multiple of 0.5 virtual credits.';
        }
        if ($registered !== null) {
            $current = PilotSquadRules::halfCredits($registered);
            if ($current === null) {
                return 'Registered price is invalid. Reconcile the roster before enabling pilot play.';
            }
            if ($requested !== $current) {
                return 'Registered player prices are fixed throughout the pilot.';
            }
        }

        return null;
    }

    public function validatePlayer(int $season, string $sourceId, mixed $price): void
    {
        $registered = DB::table('players')->where('season_id', $season)->where('source_id', $sourceId)
            ->selectRaw('CAST(price AS TEXT) AS exact_price')->first();
        $error = $this->error($price, $registered?->exact_price);
        if ($error !== null) {
            throw ValidationException::withMessages(['price' => $error]);
        }
    }

    public function validateImport(int $season, array $rows): void
    {
        $errors = [];
        // Bound query parameters for larger CSVs. Match the season-scoped stable source ID.
        foreach (array_chunk($rows, 500) as $chunk) {
            $registered = DB::table('players')->where('season_id', $season)
                ->whereIn('source_id', array_column($chunk, 'player_id'))
                ->select('source_id')->selectRaw('CAST(price AS TEXT) AS exact_price')
                ->pluck('exact_price', 'source_id');
            foreach ($chunk as $row) {
                $error = $this->error($row['price'], $registered->get($row['player_id']));
                if ($error !== null) {
                    $errors[] = 'Player '.$row['player_id'].': '.$error;
                }
            }
        }
        if ($errors !== []) {
            throw ValidationException::withMessages(['file' => $errors]);
        }
    }
}
