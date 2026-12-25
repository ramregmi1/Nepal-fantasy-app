<?php

namespace App\Modules\MatchEvents;

use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

final class MatchEventService
{
    public const TYPES = ['goal', 'assist', 'yellow', 'red', 'own_goal', 'penalty_missed',
        'penalty_saved', 'minutes_played', 'saves'];

    private const TOTALS = ['minutes_played', 'saves'];

    public static function enabled(): bool
    {
        return app()->environment('testing') && config('fantasy.match_event_entry') === true;
    }

    /** Lock the same season row as football staff writes, followed by the fixture. */
    private function context(int $fixtureId): array
    {
        abort_unless(self::enabled(), 503, 'Match event entry is not available yet.');
        $fixture = DB::table('fixtures')->find($fixtureId);
        abort_unless($fixture, 404);
        abort_unless(DB::table('seasons')->where('id', $fixture->season_id)->lockForUpdate()->first(), 404);
        $fixture = DB::table('fixtures')->where('id', $fixtureId)->lockForUpdate()->first();
        abort_unless($fixture, 404);
        $context = [
            'id' => (int) $fixture->id, 'season_id' => (int) $fixture->season_id,
            'gameweek_id' => (int) $fixture->gameweek_id, 'home_id' => (int) $fixture->home_id,
            'away_id' => (int) $fixture->away_id, 'kickoff' => (string) $fixture->kickoff,
        ];
        $batch = DB::table('match_event_batches')->where('fixture_id', $fixtureId)->first();
        if ($batch) {
            abort_unless(json_decode($batch->fixture_context, true, 512, JSON_THROW_ON_ERROR) == $context,
                409, 'Fixture context changed. Reconciliation is required.');
            $roster = json_decode($batch->roster_context, true, 512, JSON_THROW_ON_ERROR);
        } else {
            $roster = DB::table('players')->where('season_id', $fixture->season_id)
                ->whereIn('club_id', [$fixture->home_id, $fixture->away_id])->orderBy('id')
                ->get(['id', 'name', 'club_id', 'position'])->map(fn ($p) => [
                    'id' => (int) $p->id, 'name' => $p->name, 'club_id' => (int) $p->club_id,
                    'position' => $p->position,
                ])->all();
        }

        return [$batch, $context, $roster];
    }

    private function submissions(int $batchId)
    {
        return DB::table('match_event_submissions')->where('batch_id', $batchId)->orderBy('entry_round')->get();
    }

    private function original($submission): array
    {
        return [
            'entry_round' => (int) $submission->entry_round, 'entered_by' => (int) $submission->entered_by,
            'submitted_at' => (string) $submission->submitted_at,
            'events' => DB::table('match_events')->where('submission_id', $submission->id)
                ->orderBy('ordinal')->get()->map(fn ($row) => $this->payload($row))->all(),
        ];
    }

    private function payload($row): array
    {
        return ['player_id' => (int) $row->player_id, 'type' => $row->event_type,
            'minute' => $row->minute === null ? null : (int) $row->minute, 'value' => (int) $row->value];
    }

    private function normalize(array $events, array $roster): array
    {
        $allowed = array_fill_keys(array_column($roster, 'id'), true);
        $totals = [];
        $rows = [];
        foreach ($events as $index => $e) {
            $id = (int) $e['player_id'];
            $type = $e['type'];
            $minute = isset($e['minute']) ? (int) $e['minute'] : null;
            $value = (int) $e['value'];
            if (! isset($allowed[$id])) {
                throw ValidationException::withMessages(["events.$index.player_id" => 'Player is not in the captured fixture roster.']);
            }
            if (in_array($type, self::TOTALS, true)) {
                $key = "$id:$type";
                if ($minute !== null || isset($totals[$key])) {
                    throw ValidationException::withMessages(["events.$index" => 'A total has no minute and may occur once per player and kind.']);
                }
                $totals[$key] = true;
            } elseif ($minute === null || $value !== 1) {
                throw ValidationException::withMessages(["events.$index" => 'A timed occurrence requires a minute and value 1.']);
            }
            $payload = ['player_id' => $id, 'type' => $type, 'minute' => $minute, 'value' => $value];
            $rows[] = ['player_id' => $id, 'event_type' => $type, 'minute' => $minute,
                'value' => $value, 'signature' => hash('sha256', json_encode($payload, JSON_THROW_ON_ERROR)),
                'ordinal' => $index];
        }

        return $rows;
    }

    /** Multiset: equal repeated events are counted, never silently deduplicated. */
    private function compare(int $batchId): array
    {
        $sets = [];
        foreach ($this->submissions($batchId) as $submission) {
            foreach (DB::table('match_events')->where('submission_id', $submission->id)->get() as $row) {
                $key = $row->signature;
                $sets[$key] ??= ['event' => $this->payload($row), 'first_count' => 0, 'second_count' => 0];
                $count = (int) $submission->entry_round === 1 ? 'first_count' : 'second_count';
                $sets[$key][$count]++;
            }
        }
        ksort($sets);

        return $sets;
    }

    public function entry(int $fixtureId, int $userId): array
    {
        return DB::transaction(function () use ($fixtureId, $userId) {
            [$batch, $context, $roster] = $this->context($fixtureId);
            $own = $batch ? DB::table('match_event_submissions')->where('batch_id', $batch->id)
                ->where('entered_by', $userId)->first() : null;
            // Deliberately omit other identity, round, row count, conflicts and status.
            return ['fixture' => $context, 'roster' => $roster,
                'my_events' => $own ? $this->original($own)['events'] : null];
        });
    }

    public function submit(int $fixtureId, int $userId, array $events): array
    {
        return DB::transaction(function () use ($fixtureId, $userId, $events) {
            [$batch, $context, $roster] = $this->context($fixtureId);
            $rows = $this->normalize($events, $roster);
            $batchId = $batch ? (int) $batch->id : DB::table('match_event_batches')->insertGetId([
                'fixture_id' => $fixtureId, 'season_id' => $context['season_id'],
                'fixture_context' => json_encode($context, JSON_THROW_ON_ERROR),
                'roster_context' => json_encode($roster, JSON_THROW_ON_ERROR),
                'created_at' => now(), 'updated_at' => now(),
            ]);
            $submissions = $this->submissions($batchId);
            abort_if($submissions->count() >= 2 || $submissions->contains(fn ($s) => (int) $s->entered_by === $userId),
                409, 'Submission is no longer available.');
            $round = $submissions->count() + 1;
            $submissionId = DB::table('match_event_submissions')->insertGetId([
                'batch_id' => $batchId, 'entered_by' => $userId, 'entry_round' => $round,
                'row_count' => count($rows), 'submitted_at' => now(),
            ]);
            foreach ($rows as $row) {
                DB::table('match_events')->insert($row + [
                    'submission_id' => $submissionId, 'entered_by' => $userId, 'entry_round' => $round,
                ]);
            }
            if ($round === 2) {
                foreach ($this->compare($batchId) as $key => $pair) {
                    if ($pair['first_count'] !== $pair['second_count']) {
                        DB::table('event_conflicts')->insert([
                            'batch_id' => $batchId, 'signature' => $key,
                            'event' => json_encode($pair['event'], JSON_THROW_ON_ERROR),
                            'first_count' => $pair['first_count'], 'second_count' => $pair['second_count'],
                        ]);
                    }
                }
            }

            // Identical acknowledgement for either operator, no other entry details.
            return ['submitted' => true];
        });
    }

    private function reviewContext(int $fixtureId, int $userId): array
    {
        [$batch, $context, $roster] = $this->context($fixtureId);
        abort_unless($batch, 409, 'Two independent submissions are required.');
        $submissions = $this->submissions((int) $batch->id);
        abort_if($submissions->contains(fn ($s) => (int) $s->entered_by === $userId), 403);
        abort_unless($submissions->count() === 2, 409, 'Two independent submissions are required.');

        return [$batch, $context, $roster, $submissions];
    }

    public function review(int $fixtureId, int $userId): array
    {
        return DB::transaction(function () use ($fixtureId, $userId) {
            [$batch, $context, $roster, $submissions] = $this->reviewContext($fixtureId, $userId);
            $conflicts = DB::table('event_conflicts')->where('batch_id', $batch->id)->orderBy('id')->get();
            return ['fixture' => $context, 'roster' => $roster,
                'submissions' => $submissions->map(fn ($s) => $this->original($s))->all(),
                'conflicts' => $conflicts->map(fn ($c) => [
                    'id' => (int) $c->id, 'event' => json_decode($c->event, true, 512, JSON_THROW_ON_ERROR),
                    'first_count' => (int) $c->first_count, 'second_count' => (int) $c->second_count,
                    'resolved_count' => $c->resolved_count === null ? null : (int) $c->resolved_count,
                    'resolution_version' => (int) $c->resolution_version,
                    'resolutions' => DB::table('event_conflict_resolutions')->where('event_conflict_id', $c->id)
                        ->orderBy('version')->get(),
                ])->all(),
                'verified' => $batch->verified_at !== null,
                'verified_by' => $batch->verified_by === null ? null : (int) $batch->verified_by,
                'verified_events' => DB::table('verified_match_events')->where('batch_id', $batch->id)
                    ->orderBy('signature')->get()->map(fn ($row) => [
                        'event' => json_decode($row->event, true, 512, JSON_THROW_ON_ERROR),
                        'occurrences' => (int) $row->occurrences,
                    ])->all()];
        });
    }

    public function resolve(int $fixtureId, int $conflictId, int $userId, int $version, int $count, string $reason): array
    {
        return DB::transaction(function () use ($fixtureId, $conflictId, $userId, $version, $count, $reason) {
            [$batch] = $this->reviewContext($fixtureId, $userId);
            abort_if($batch->verified_at !== null, 409, 'Verified events are immutable.');
            $conflict = DB::table('event_conflicts')->where('batch_id', $batch->id)->where('id', $conflictId)->first();
            abort_unless($conflict, 404);
            abort_unless((int) $conflict->resolution_version === $version, 409, 'Conflict resolution changed.');
            if (! in_array($count, [(int) $conflict->first_count, (int) $conflict->second_count], true)
                || trim($reason) === '') {
                throw ValidationException::withMessages(['resolution' => 'Choose one submitted count and provide a reason.']);
            }
            DB::table('event_conflict_resolutions')->insert([
                'event_conflict_id' => $conflictId, 'version' => $version + 1, 'chosen_count' => $count,
                'resolved_by' => $userId, 'reason' => trim($reason), 'resolved_at' => now(),
            ]);
            DB::table('event_conflicts')->where('id', $conflictId)->update([
                'resolved_count' => $count, 'resolution_version' => $version + 1,
            ]);

            return ['resolution_version' => $version + 1];
        });
    }

    public function finalize(int $fixtureId, int $userId): array
    {
        return DB::transaction(function () use ($fixtureId, $userId) {
            [$batch] = $this->reviewContext($fixtureId, $userId);
            abort_if($batch->verified_at !== null, 409, 'Verified events are immutable.');
            $conflicts = DB::table('event_conflicts')->where('batch_id', $batch->id)->get()->keyBy('signature');
            $totals = [];
            $verified = [];
            foreach ($this->compare((int) $batch->id) as $key => $pair) {
                $count = $pair['first_count'];
                if ($pair['first_count'] !== $pair['second_count']) {
                    $conflict = $conflicts->get($key);
                    abort_unless($conflict && $conflict->resolved_count !== null, 409, 'Resolve every conflict first.');
                    $count = (int) $conflict->resolved_count;
                }
                if ($count === 0) {
                    continue;
                }
                $event = $pair['event'];
                if (in_array($event['type'], self::TOTALS, true)) {
                    $totalKey = $event['player_id'].':'.$event['type'];
                    abort_if($count !== 1 || isset($totals[$totalKey]), 409, 'Choose only one value for each player total.');
                    $totals[$totalKey] = true;
                }
                $verified[] = ['batch_id' => $batch->id, 'signature' => $key,
                    'event' => json_encode($event, JSON_THROW_ON_ERROR), 'occurrences' => $count];
            }
            if ($verified !== []) {
                DB::table('verified_match_events')->insert($verified);
            }
            DB::table('match_event_batches')->where('id', $batch->id)->update([
                'verified_by' => $userId, 'verified_at' => now(), 'updated_at' => now(),
            ]);

            return ['verified' => true];
        });
    }
}
