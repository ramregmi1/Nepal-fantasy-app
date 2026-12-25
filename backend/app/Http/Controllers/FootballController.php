<?php

namespace App\Http\Controllers;

use App\Modules\Football\RosterImport;
use App\Modules\MatchEvents\MatchEventService;
use App\Modules\Football\PilotDeadlinePolicy;
use App\Modules\Football\PilotRosterPricePolicy;
use App\Modules\Squads\InitialSquadService;
use Carbon\CarbonImmutable as Time;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;
use Inertia\Inertia;

class FootballController extends Controller
{
    const TABLES = ['competitions', 'seasons', 'clubs', 'players', 'gameweeks', 'fixtures'];

    const PLAYER = RosterImport::PLAYER;

    const NAME = RosterImport::NAME;

    const CODE = RosterImport::CODE;

    public function index(Request $request)
    {
        $data = [];
        foreach (self::TABLES as $table) {
            $rows = DB::table($table)->orderBy('id')->get();
            foreach ($rows as $row) {
                foreach (['deadline', 'kickoff'] as $key) {
                    if (isset($row->$key)) {
                        $row->$key = Time::parse($row->$key, 'UTC')->setTimezone('Asia/Kathmandu')->format('Y-m-d\TH:i');
                    }
                }
            }
            $data[$table] = $rows;
        }

        return Inertia::render('Dashboard', [
            'records' => $data,
            'staff' => ['name' => $request->user()->name, 'role' => $request->user()->staffRole()],
            'eventWorkspace' => MatchEventService::enabled()
                && ($request->user()->can('enter-events') || $request->user()->can('verify-events')),
        ]);
    }

    public function save(Request $r, string $table, ?int $id = null)
    {
        return DB::transaction(fn () => $this->saveRecord($r, $table, $id));
    }

    private function saveRecord(Request $r, string $table, ?int $id): array
    {
        $old = $id ? DB::table($table)->find($id) : null;
        abort_if($id !== null && ! $old, 404);
        $rules = [];
        $scope = [];
        if ($table != 'competitions') {
            $key = $table == 'seasons' ? 'competition_id' : 'season_id';
            $parent = $table == 'seasons' ? 'competitions' : 'seasons';
            $scope = $r->validate([$key => ['required', 'integer', "exists:$parent,id", ...($old ? [Rule::in([$old->$key])] : [])]]);
        }
        // Use the same parent/season lock as the roster importer and synthetic seed.
        if ($table === 'competitions' && $id !== null) {
            DB::table('competitions')->where('id', $id)->lockForUpdate()->first();
        } elseif ($table === 'seasons') {
            DB::table('competitions')->where('id', $scope['competition_id'])->lockForUpdate()->first();
            if ($id !== null) DB::table('seasons')->where('id', $id)->lockForUpdate()->first();
        } elseif ($table !== 'competitions') {
            DB::table('seasons')->where('id', $scope['season_id'])->lockForUpdate()->first();
        }
        // Reload after the season lock so a waiting staff edit cannot use stale schedule or roster state.
        if ($id !== null && in_array($table, ['gameweeks', 'fixtures', 'players'], true)) {
            $old = DB::table($table)->find($id);
            abort_unless($old, 404);
        }
        $pilot = (InitialSquadService::enabled() || (isset($scope['season_id']) && InitialSquadService::enabledForSeason((int) $scope['season_id'])))
            ? app(PilotDeadlinePolicy::class) : null;
        $unique = fn ($field) => Rule::unique($table, $field)->where(fn ($q) => $q->where($scope))->ignore($id);
        if ($table != 'fixtures') {
            $rules['name'] = [...explode('|', self::NAME), ...($table == 'players' ? [] : [$unique('name')])];
        }
        if (in_array($table, ['players', 'clubs'])) {
            $rules['source_id'] = [...explode('|', self::CODE), $unique('source_id'), ...($old ? [Rule::in([$old->source_id])] : [])];
        }
        $club = fn () => ['required', 'integer', Rule::exists('clubs', 'id')->where(fn ($q) => $q->where($scope))];
        $date = 'required|date_format:Y-m-d\TH:i';
        $rules += match ($table) {
            'players' => self::PLAYER + ['club_id' => $club()],
            'gameweeks' => ['deadline' => $date],
            'fixtures' => ['home_id' => $club(), 'away_id' => [...$club(), 'different:home_id'], 'gameweek_id' => ['required', 'integer', Rule::exists('gameweeks', 'id')->where(fn ($q) => $q->where($scope))], 'kickoff' => $date],
            default => []
        };
        $row = $scope + $r->validate($rules);
        foreach (['kickoff', 'deadline'] as $field) {
            if (isset($row[$field])) {
                $row[$field] = Time::parse($row[$field], 'Asia/Kathmandu')->utc()->toDateTimeString();
            }
        }
        // Once an initial squad exists, its recorded deadline must not be silently reopened.
        // Read the current record after acquiring the shared season lock above.
        if ($table === 'gameweeks' && $id !== null
            && DB::table('squad_gameweeks')->where('gameweek_id', $id)->exists()) {
            $current = DB::table('gameweeks')->where('id', $id)->first();
            if (! Time::parse($current->deadline, 'UTC')->equalTo(Time::parse($row['deadline'], 'UTC'))) {
                throw ValidationException::withMessages(['deadline' => 'A gameweek with a saved squad cannot change its deadline.']);
            }
        }
        if ($pilot && $table === 'players') {
            app(PilotRosterPricePolicy::class)->validatePlayer((int) $row['season_id'], $row['source_id'], $row['price']);
        }
        if ($pilot && $table === 'gameweeks') {
            $pilot->validateGameweek($row, $old);
        } elseif ($pilot && $table === 'fixtures') {
            $pilot->validateFixtureMembership($row, $old);
        }
        try {
            if ($old) {
                DB::table($table)->where('id', $id)->update($row);
            } else {
                $id = DB::table($table)->insertGetId($row);
            }
        } catch (UniqueConstraintViolationException) {
            throw ValidationException::withMessages(['record' => 'This record already exists in the selected schedule.']);
        }

        if ($pilot && $table === 'fixtures') {
            $pilot->fixtureChanged($row, $old);
        }
        return ['id' => $id];
    }

    public function roster(Request $r)
    {
        $r->validate(['season_id' => 'required|integer|exists:seasons,id', 'file' => 'required|file|max:1024', 'confirm' => 'required|boolean']);
        $season = $r->integer('season_id');
        return app(RosterImport::class)->import($r->file('file')->path(), $season, $r->boolean('confirm'));
    }
}
