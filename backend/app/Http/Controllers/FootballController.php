<?php

namespace App\Http\Controllers;

use Carbon\CarbonImmutable as Time;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Validator;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;
use Inertia\Inertia;

class FootballController extends Controller
{
    const TABLES = ['competitions', 'seasons', 'clubs', 'players', 'gameweeks', 'fixtures'];

    const PLAYER = ['position' => 'required|in:GK,DEF,MID,FWD', 'price' => 'required|numeric|decimal:0,2|min:0|max:99999999.99', 'status' => 'required|in:active,injured'];

    const NAME = 'required|string|max:100';

    const CODE = 'required|string|alpha_dash:ascii|max:48';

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

        return Inertia::render('Dashboard', ['records' => $data, 'staff' => ['name' => $request->user()->name, 'role' => $request->user()->staffRole()]]);
    }

    public function save(Request $r, string $table, ?int $id = null)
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
        try {
            if ($old) {
                DB::table($table)->where('id', $id)->update($row);
            } else {
                $id = DB::table($table)->insertGetId($row);
            }
        } catch (UniqueConstraintViolationException) {
            throw ValidationException::withMessages(['record' => 'This record already exists in the selected schedule.']);
        }

        return ['id' => $id];
    }

    public function roster(Request $r)
    {
        $r->validate(['season_id' => 'required|integer|exists:seasons,id', 'file' => 'required|file|max:1024', 'confirm' => 'required|boolean']);
        $season = $r->integer('season_id');
        $file = fopen($r->file('file')->path(), 'r');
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
        if (! $players && ! $errors) {
            $errors[] = 'No players found.';
        }
        if ($errors) {
            throw ValidationException::withMessages(['file' => $errors]);
        }
        $result = ['clubs' => count($clubs), 'players' => count($players), 'rows' => array_values($players)];
        try {
            DB::transaction(function () use ($clubs, $players, $season, $r) {
                DB::table('seasons')->where('id', $season)->lockForUpdate()->first();
                $ids = [];
                foreach ($clubs as $code => $name) {
                    $key = ['season_id' => $season, 'source_id' => (string) $code];
                    if (DB::table('clubs')->where($key)->where('name', '!=', $name)->exists()) {
                        throw ValidationException::withMessages(['file' => "Club $code has a different name. Edit it first."]);
                    }
                    if ($r->boolean('confirm')) {
                        DB::table('clubs')->updateOrInsert($key, ['name' => $name]);
                        $ids[$code] = DB::table('clubs')->where($key)->value('id');
                    }
                }
                if (! $r->boolean('confirm')) {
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
