<?php

namespace App\Modules\Football;

use Carbon\CarbonImmutable as Time;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/** Draft pilot scheduling policy. Call mutations only under the season lock. */
final class PilotDeadlinePolicy
{
    private function fail(string $field, string $message): never
    {
        throw ValidationException::withMessages([$field => $message]);
    }

    private function firstCutoff(int $weekId): ?Time
    {
        $first = DB::table('fixtures')->where('gameweek_id', $weekId)->min('kickoff');
        return $first === null ? null : Time::parse($first, 'UTC')->subMinutes(90);
    }

    private function isProtected(object $week): bool
    {
        return now()->utc()->greaterThanOrEqualTo(Time::parse($week->deadline, 'UTC'))
            || DB::table('squad_gameweeks')->where('gameweek_id', $week->id)->exists();
    }

    /** Preserve established chronological order once users have entered the season. */
    private function checkOrder(int $season, ?object $week, Time $new): void
    {
        if (! DB::table('squads')->where('season_id', $season)->exists()) {
            return;
        }
        $latest = DB::table('squad_gameweeks')->where('season_id', $season)->max('deadline');
        if (! $week) {
            if ($latest && $new->lessThanOrEqualTo(Time::parse($latest, 'UTC'))) {
                $this->fail('deadline', 'New gameweeks must follow saved gameweeks.');
            }
            return;
        }
        $old = Time::parse($week->deadline, 'UTC');
        if ($old->equalTo($new)) {
            return;
        }
        foreach (DB::table('gameweeks')->where('season_id', $season)->where('id', '!=', $week->id)->get() as $other) {
            $time = Time::parse($other->deadline, 'UTC');
            $wasBefore = $old->lessThan($time) || ($old->equalTo($time) && (int) $week->id < (int) $other->id);
            $willBeBefore = $new->lessThan($time) || ($new->equalTo($time) && (int) $week->id < (int) $other->id);
            if ($wasBefore !== $willBeBefore) {
                $this->fail('deadline', 'A changed deadline cannot reorder an entered season.');
            }
        }
    }

    public function validateGameweek(array $row, ?object $current): void
    {
        $new = Time::parse($row['deadline'], 'UTC');
        if ($current && $new->equalTo(Time::parse($current->deadline, 'UTC'))) {
            return; // A name-only edit cannot reopen a round.
        }
        if ($current && $this->isProtected($current)) {
            $this->fail('deadline', 'A closed gameweek or gameweek with a saved squad cannot change its deadline.');
        }
        if (now()->utc()->greaterThanOrEqualTo($new)) {
            $this->fail('deadline', 'The deadline must be in the future.');
        }
        $canonical = $current ? $this->firstCutoff((int) $current->id) : null;
        if ($canonical && ! $canonical->equalTo($new)) {
            $this->fail('deadline', 'Use the deadline 90 minutes before the first fixture. Reschedule fixtures to change it.');
        }
        $this->checkOrder((int) $row['season_id'], $current, $new);
    }

    /** Reject changes to protected membership before attempting a fixture write. */
    public function validateFixtureMembership(array $row, ?object $previous): void
    {
        $ids = array_unique([(int) $row['gameweek_id'], (int) ($previous->gameweek_id ?? $row['gameweek_id'])]);
        foreach ($ids as $id) {
            $week = DB::table('gameweeks')->where('season_id', $row['season_id'])->where('id', $id)->first();
            abort_unless($week, 404);
            if ($this->isProtected($week) && (! $previous
                || (int) $previous->gameweek_id !== (int) $row['gameweek_id']
                || (int) $previous->home_id !== (int) $row['home_id']
                || (int) $previous->away_id !== (int) $row['away_id'])) {
                $this->fail('kickoff', 'Fixture membership is fixed for a saved or closed gameweek.');
            }
        }
    }

    /** Called after tentative fixture write; any error rolls back the whole staff transaction. */
    public function fixtureChanged(array $row, ?object $previous): void
    {
        $ids = array_unique([(int) $row['gameweek_id'], (int) ($previous->gameweek_id ?? $row['gameweek_id'])]);
        foreach ($ids as $id) {
            $week = DB::table('gameweeks')->where('season_id', $row['season_id'])->where('id', $id)->first();
            abort_unless($week, 404);
            $old = Time::parse($week->deadline, 'UTC');
            $canonical = $this->firstCutoff($id);
            if ($this->isProtected($week)) {
                // Keep the original cutoff even after a postponement. Only existing
                // fixtures may be rescheduled in place; membership is immutable here.
                if (! $previous || (int) $previous->gameweek_id !== (int) $row['gameweek_id']
                    || (int) $previous->home_id !== (int) $row['home_id']
                    || (int) $previous->away_id !== (int) $row['away_id']
                    || ! $canonical || $canonical->lessThan($old)) {
                    $this->fail('kickoff', 'The saved or closed schedule cannot be reopened or brought inside its 90-minute cutoff.');
                }
                continue;
            }
            if (! $canonical) {
                $this->fail('gameweek_id', 'A reschedule cannot leave the original gameweek without a fixture.');
            }
            if (now()->utc()->greaterThanOrEqualTo($canonical)) {
                $this->fail('kickoff', 'The first fixture must leave a future 90-minute cutoff.');
            }
            $this->checkOrder((int) $row['season_id'], $week, $canonical);
            DB::table('gameweeks')->where('id', $id)->update(['deadline' => $canonical->toDateTimeString()]);
        }
    }

    /** Check persisted scheduling before using a round for selection or finalization. */
    public function validSchedule(object $week): bool
    {
        $canonical = $this->firstCutoff((int) $week->id);
        if (! $canonical) {
            return false;
        }
        $deadline = Time::parse($week->deadline, 'UTC');
        return $canonical->equalTo($deadline)
            || ($this->isProtected($week) && $canonical->greaterThan($deadline));
    }
}
