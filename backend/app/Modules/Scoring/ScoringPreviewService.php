<?php

namespace App\Modules\Scoring;

use App\Modules\MatchEvents\MatchEventService;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;
use InvalidArgumentException;

final class ScoringPreviewService
{
    public static function enabled(): bool
    {
        return MatchEventService::enabled() && config('fantasy.scoring_preview') === true;
    }

    private function context(int $fixtureId): array
    {
        abort_unless(self::enabled(), 503, 'Scoring preview is not available.');
        $fixture = DB::table('fixtures')->find($fixtureId);
        abort_unless($fixture, 404);
        abort_unless(DB::table('seasons')->where('id',$fixture->season_id)->lockForUpdate()->first(),404);
        $fixture = DB::table('fixtures')->where('id',$fixtureId)->lockForUpdate()->first();
        abort_unless($fixture,404);
        $context = ['id'=>(int)$fixture->id,'season_id'=>(int)$fixture->season_id,
            'gameweek_id'=>(int)$fixture->gameweek_id,'home_id'=>(int)$fixture->home_id,
            'away_id'=>(int)$fixture->away_id,'kickoff'=>(string)$fixture->kickoff];
        $batch = DB::table('match_event_batches')->where('fixture_id',$fixtureId)->first();
        abort_unless($batch && $batch->verified_at !== null,409,'Sealed verified events are required.');
        abort_unless(json_decode($batch->fixture_context,true,512,JSON_THROW_ON_ERROR) == $context,409,'Fixture context changed.');
        $operators = DB::table('match_event_submissions')->where('batch_id',$batch->id)->pluck('entered_by')
            ->map(fn ($id)=>(int)$id)->all();
        abort_unless(count(array_unique($operators)) === 2,409,'Two independent operators required.');
        $roster = json_decode($batch->roster_context,true,512,JSON_THROW_ON_ERROR);
        $events = DB::table('verified_match_events')->where('batch_id',$batch->id)->orderBy('signature')->get()
            ->map(fn ($row)=>['event'=>json_decode($row->event,true,512,JSON_THROW_ON_ERROR),'occurrences'=>(int)$row->occurrences])->all();
        return [$batch,$context,$roster,$events,$operators];
    }

    private function original($row): array
    {
        return ['entered_by'=>(int)$row->entered_by,'evidence_ref'=>$row->evidence_ref,
            'facts'=>json_decode($row->facts,true,512,JSON_THROW_ON_ERROR),
            'facts_hash'=>$row->facts_hash,'submitted_at'=>(string)$row->submitted_at];
    }

    public function entry(int $fixture, int $actor): array
    {
        return DB::transaction(function () use ($fixture,$actor) {
            [$batch,$context,$roster,,$operators] = $this->context($fixture);
            abort_unless(in_array($actor,$operators,true),403);
            $own = DB::table('scoring_fact_submissions')->where('batch_id',$batch->id)->where('entered_by',$actor)->first();
            return ['fixture'=>$context,'roster'=>$roster,'my_submission'=>$own ? $this->original($own) : null];
        });
    }

    public function submit(int $fixture, int $actor, array $input): array
    {
        return DB::transaction(function () use ($fixture,$actor,$input) {
            [$batch,$context,$roster,$events,$operators] = $this->context($fixture);
            abort_unless(in_array($actor,$operators,true),403);
            abort_if(DB::table('scoring_fact_submissions')->where('batch_id',$batch->id)->where('entered_by',$actor)->exists(),
                409,'Submission is immutable.');
            try {
                $validator = new SupplementalFacts();
                $facts = $validator->normalize($input,$context,$roster,$events);
                (new PlayerMatchScorer())->score($roster,$events,$validator->scoringContext($facts),ScoringRules::pilot());
            } catch (InvalidArgumentException $e) {
                // Do not reveal the other operator's facts or verified canonical event details.
                throw ValidationException::withMessages(['facts'=>'Supplemental facts are incomplete or inconsistent with sealed match data.']);
            }
            $json = json_encode($facts, JSON_THROW_ON_ERROR);
            DB::table('scoring_fact_submissions')->insert(['batch_id'=>$batch->id,'entered_by'=>$actor,
                'evidence_ref'=>$input['evidence_ref'],'facts'=>$json,'facts_hash'=>hash('sha256',$json),'submitted_at'=>now()]);
            return ['submitted'=>true];
        });
    }

    public function preview(int $fixture, int $actor): array
    {
        return DB::transaction(function () use ($fixture,$actor) {
            [$batch,$context,$roster,$events,$operators] = $this->context($fixture);
            abort_if(in_array($actor,$operators,true),403);
            $rows = DB::table('scoring_fact_submissions')->where('batch_id',$batch->id)->orderBy('entered_by')->get();
            abort_unless($rows->count() === 2 && $rows->every(fn ($r)=>in_array((int)$r->entered_by,$operators,true)),
                409,'Two independent supplemental facts are required.');
            $originals = $rows->map(fn ($row)=>$this->original($row))->all();
            $result = ['fixture'=>$context,'roster'=>$roster,'originals'=>$originals,'status'=>'disagreement','preview'=>null];
            if ($originals[0]['facts_hash'] !== $originals[1]['facts_hash'] || $originals[0]['facts'] !== $originals[1]['facts']) {
                return $result;
            }
            $validator = new SupplementalFacts();
            // Revalidate the stored canonical facts rather than relying on saved scores.
            $facts = $originals[0]['facts'];
            $facts['concessions'] = array_map(fn ($id)=>['player_id'=>(int)$id,'goal_indexes'=>$facts['concessions'][$id]],array_keys($facts['concessions']));
            try {
                $normalized = $validator->normalize($facts,$context,$roster,$events);
                $result['preview'] = (new PlayerMatchScorer())->score($roster,$events,$validator->scoringContext($normalized),ScoringRules::pilot());
            } catch (InvalidArgumentException $e) {
                abort(409,'Sealed facts require reconciliation.');
            }
            $result['status'] = 'matching_test_preview';
            return $result;
        });
    }
}
