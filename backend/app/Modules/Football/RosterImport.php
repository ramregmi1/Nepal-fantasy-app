<?php

namespace App\Modules\Football;

use App\Modules\Squads\InitialSquadService;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\ValidationException;

class RosterImport
{
    const PLAYER = ['position' => 'required|in:GK,DEF,MID,FWD', 'price' => 'required|numeric|decimal:0,2|min:0|max:99999999.99', 'status' => 'required|in:active,injured'];

    const NAME = 'required|string|max:100';

    const CODE = 'required|string|alpha_dash:ascii|max:48';

    public function import(string $path, int $season, bool $confirm): array
    {
        $file = fopen($path, 'r');
        if (! is_resource($file)) {
            throw ValidationException::withMessages(['file' => 'Cannot read roster CSV.']);
        }
        try {
            $read = fn () => fgetcsv($file, 0, ',', '"', '');
            $header = $read();
            if ($header) {
                $header[0] = preg_replace('/^\xEF\xBB\xBF/', '', $header[0]);
            }
            if ($header !== ['club_id', 'club_name', 'player_id', 'player_name', 'position', 'price', 'status']) {
                throw ValidationException::withMessages(['file' => 'Use the exact column names and order in the sample CSV.']);
            }
            $clubs = [];
            $players = [];
            $errors = [];
            $line = 1;
            while (($values = $read()) !== false) {
                $line++;
                if ($values === [null]) {
                    continue;
                }
                if (count($values) != 7 || ! mb_check_encoding($values, 'UTF-8')) {
                    $errors[] = "Row $line needs seven UTF-8 fields.";

                    continue;
                }
                $row = array_combine($header, array_map('trim', $values));
                $validation = Validator::make($row, self::PLAYER + ['club_id' => self::CODE, 'club_name' => self::NAME, 'player_id' => self::CODE, 'player_name' => self::NAME]);
                if ($validation->fails()) {
                    $errors[] = "Row $line: ".implode(' ', $validation->errors()->all());

                    continue;
                }
                $c = $row['club_id'];
                $p = $row['player_id'];
                if (isset($players[$p])) {
                    $errors[] = "Row $line repeats player $p.";
                }
                if (isset($clubs[$c]) && $clubs[$c] !== $row['club_name']) {
                    $errors[] = "Row $line conflicts with club $c.";
                }
                $clubs[$c] = $row['club_name'];
                $players[$p] = $row;
            }
        } finally {
            fclose($file);
        }
        if (! $players && ! $errors) {
            $errors[] = 'No players found.';
        }
        if ($errors) {
            throw ValidationException::withMessages(['file' => $errors]);
        }
        $result = ['clubs' => count($clubs), 'players' => count($players), 'rows' => array_values($players)];
        try {
            DB::transaction(function () use ($clubs, $players, $season, $confirm) {
                DB::table('seasons')->where('id', $season)->lockForUpdate()->first();
                if (InitialSquadService::enabledForSeason($season)) {
                    // Both preview and confirmation check the same locked authoritative prices.
                    app(PilotRosterPricePolicy::class)->validateImport($season, array_values($players));
                }
                $ids = [];
                foreach ($clubs as $code => $name) {
                    $key = ['season_id' => $season, 'source_id' => (string) $code];
                    if (DB::table('clubs')->where($key)->where('name', '!=', $name)->exists()) {
                        throw ValidationException::withMessages(['file' => "Club $code has a different name. Edit it first."]);
                    }
                    if ($confirm) {
                        DB::table('clubs')->updateOrInsert($key, ['name' => $name]);
                        $ids[$code] = DB::table('clubs')->where($key)->value('id');
                    }
                }
                if (! $confirm) {
                    return;
                }
                foreach ($players as $row) {
                    DB::table('players')->updateOrInsert(['season_id' => $season, 'source_id' => $row['player_id']], ['club_id' => $ids[$row['club_id']], 'name' => $row['player_name'], 'price' => $row['price'], 'position' => $row['position'], 'status' => $row['status']]);
                }
            });
        } catch (UniqueConstraintViolationException) {
            throw ValidationException::withMessages(['file' => 'A club name belongs to another source ID. Check the roster.']);
        }

        return $result;
    }
}
