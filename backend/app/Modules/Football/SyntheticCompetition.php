<?php

namespace App\Modules\Football;

use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\DB;
use DomainException;

class SyntheticCompetition
{
    const COMPETITION = 'SYNTHETIC Nepal Fantasy';
    const SEASON = '2026/27 Test Season';
    const WEEK = 'SYNTHETIC Gameweek 1';
    const SHA256 = '461a758a8cffda835860f55851bfb0f8842656c7b1fec51984d85c3283852354';

    public function seed(): array
    {
        // Defense in depth: this is a local/testing-only operator command,
        // never a production endpoint or default database seeder.
        $host = parse_url((string) config('app.url'), PHP_URL_HOST);
        $connection = config('database.default');
        $dbHost = config('database.connections.'.$connection.'.host');
        if (! app()->environment(['local', 'testing'])
            || ! in_array(config('app.env'), ['local', 'testing'], true)
            || ! in_array($host, ['localhost', '127.0.0.1', '[::1]'], true)
            || ! ($connection === 'sqlite' || ($connection === 'pgsql' && in_array($dbHost, ['db', 'localhost', '127.0.0.1'], true)))) {
            throw new DomainException('Synthetic data can only be loaded into a local or test database.');
        }

        $path = resource_path('fixtures/phase4-synthetic-roster.csv');
        $contents = is_file($path) ? file_get_contents($path) : false;
        if ($contents === false || hash('sha256', str_replace("\r\n", "\n", $contents)) !== self::SHA256) {
            throw new DomainException('Synthetic fixture is missing or has changed; restore the checked-in file.');
        }

        return DB::transaction(function () use ($path) {
            // Use exact reserved names and never edit another competition.
            DB::table('competitions')->insertOrIgnore(['name' => self::COMPETITION]);
            $competition = DB::table('competitions')->where('name', self::COMPETITION)->lockForUpdate()->first();
            DB::table('seasons')->insertOrIgnore(['competition_id' => $competition->id, 'name' => self::SEASON]);
            $season = DB::table('seasons')->where('competition_id', $competition->id)->where('name', self::SEASON)->lockForUpdate()->first();
            $seasonId = $season->id;
            $roster = app(RosterImport::class);
            $preview = $roster->import($path, $seasonId, false);
            $playerCodes = array_column($preview['rows'], 'player_id');
            $clubCodes = array_unique(array_column($preview['rows'], 'club_id'));
            if (DB::table('clubs')->where('season_id', $seasonId)->whereNotIn('source_id', $clubCodes)->exists()
                || DB::table('players')->where('season_id', $seasonId)->whereNotIn('source_id', $playerCodes)->exists()) {
                throw new DomainException('The reserved synthetic season contains unexpected data. No changes made.');
            }
            $counts = $roster->import($path, $seasonId, true);
            $week = DB::table('gameweeks')->where('season_id', $seasonId)->where('name', self::WEEK)->first();
            if (! $week) {
                $kickoff = CarbonImmutable::now('Asia/Kathmandu')->addDay()->setTime(18, 0);
                $weekId = DB::table('gameweeks')->insertGetId([
                    'season_id' => $seasonId, 'name' => self::WEEK,
                    'deadline' => $kickoff->subMinutes(90)->utc()->toDateTimeString(),
                ]);
                $week = DB::table('gameweeks')->find($weekId);
            }
            // Preserve the original schedule on rerun, including expired deadlines.
            $kickoff = CarbonImmutable::parse($week->deadline, 'UTC')->addMinutes(90);
            $clubs = DB::table('clubs')->where('season_id', $seasonId)->pluck('id', 'source_id');
            foreach ([['SYN-A', 'SYN-B'], ['SYN-C', 'SYN-D']] as $index => [$home, $away]) {
                DB::table('fixtures')->insertOrIgnore([
                    'season_id' => $seasonId, 'gameweek_id' => $week->id,
                    'home_id' => $clubs[$home], 'away_id' => $clubs[$away],
                    'kickoff' => $kickoff->addHours($index)->toDateTimeString(),
                ]);
            }
            return [
                'season_id' => $seasonId,
                'clubs' => $counts['clubs'],
                'players' => $counts['players'],
                'fixtures' => DB::table('fixtures')->where('gameweek_id', $week->id)->count(),
                'deadline_nepal' => CarbonImmutable::parse($week->deadline, 'UTC')->setTimezone('Asia/Kathmandu')->format('Y-m-d H:i'),
                'expired' => CarbonImmutable::parse($week->deadline, 'UTC')->lte(CarbonImmutable::now('UTC')),
            ];
        });
    }
}
