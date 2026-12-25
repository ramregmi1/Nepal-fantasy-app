<?php

use App\Modules\Scoring\GameweekScorer;
use App\Modules\Scoring\PlayerMatchScorer;
use App\Modules\Scoring\ScoringRules;

function scoringEvent(int $id, string $type, int $value = 1, ?int $minute = null, int $count = 1): array
{
    return ['event' => ['player_id' => $id, 'type' => $type, 'minute' => $minute, 'value' => $value], 'occurrences' => $count];
}

function scoreFacts(string $position, int $minutes, int $conceded, array $extra = [], ?int $saves = null): array
{
    $events = [scoringEvent(1, 'minutes_played', $minutes), ...$extra];
    if ($saves !== null) $events[] = scoringEvent(1, 'saves', $saves);
    return (new PlayerMatchScorer())->score([['id'=>1, 'position'=>$position]], $events,
        ['complete'=>true, 'goals_conceded'=>[1=>$conceded]], ScoringRules::pilot())['players'][1];
}

it('awards exact appearance and positional goal points', function () {
    foreach (['GK'=>10,'DEF'=>6,'MID'=>5,'FWD'=>4] as $position=>$goal) {
        $saves = $position === 'GK' ? 0 : null;
        expect(scoreFacts($position, 59, 0, [], $saves)['points'])->toBe(1);
        expect(scoreFacts($position, 0, 0, [], $saves)['points'])->toBe(0);
        $clean = ['GK'=>4,'DEF'=>4,'MID'=>1,'FWD'=>0][$position];
        expect(scoreFacts($position, 60, 0, [scoringEvent(1,'goal',1,30)],$saves)['points'])->toBe(2+$goal+$clean);
    }
});

it('scores repeats, negative events, save groups, penalties and dismissal override', function () {
    $events = [scoringEvent(1,'goal',1,15,2), scoringEvent(1,'assist',1,22),
        scoringEvent(1,'yellow',1,30), scoringEvent(1,'yellow',1,40), scoringEvent(1,'red',1,40),
        scoringEvent(1,'own_goal',1,32), scoringEvent(1,'penalty_missed',1,35), scoringEvent(1,'penalty_saved',1,36)];
    $r = scoreFacts('GK', 70, 5, $events, 7);
    expect($r['points'])->toBe(23)->and($r['dismissed'])->toBeTrue()
        ->and($r['breakdown']['discipline'])->toBe(-3)->and($r['breakdown']['saves'])->toBe(2);
    expect(scoreFacts('DEF', 90, 0, [scoringEvent(1,'yellow',1,20)])['points'])->toBe(5);
    expect(scoreFacts('DEF', 0, 2, [scoringEvent(1,'red',1,0)])['points'])->toBe(-4);
});

it('fails closed on missing data, duplicates and contradictory facts', function () {
    expect(fn () => scoreFacts('GK', 90, 0))->toThrow(InvalidArgumentException::class);
    expect(fn () => scoreFacts('MID', 90, 0, [scoringEvent(1,'minutes_played',90)]))->toThrow(InvalidArgumentException::class);
    expect(fn () => scoreFacts('GK',90,0,[scoringEvent(1,'penalty_saved',1,30)],0))->toThrow(InvalidArgumentException::class);
    expect(fn () => scoreFacts('MID',0,0,[scoringEvent(1,'goal',1,20)]))->toThrow(InvalidArgumentException::class);
    expect(fn () => (new PlayerMatchScorer())->score([['id'=>1,'position'=>'MID']],[],['complete'=>false],ScoringRules::pilot()))->toThrow(InvalidArgumentException::class);
    expect(fn () => (new PlayerMatchScorer())->score([['id'=>1,'position'=>'MID']],[],['complete'=>true,'goals_conceded'=>[1=>0]],ScoringRules::pilot()))->toThrow(InvalidArgumentException::class);
});

function scoringSquad(): array
{
    $positions = array_combine(range(1,15), ['GK','DEF','DEF','DEF','MID','MID','MID','MID','FWD','FWD','FWD','GK','MID','DEF','DEF']);
    return ['positions'=>$positions, 'starters'=>range(1,11), 'bench'=>[12,13,14,15], 'captain'=>5, 'vice'=>6,'transfer_deduction'=>4];
}

it('preserves legal formation, respects bench order and applies vice and transfer deduction', function () {
    $totals = array_fill_keys(range(1,15), ['points'=>2,'minutes_played'=>90,'dismissed'=>false]);
    foreach ([1,2,5] as $id) $totals[$id] = ['points'=>0,'minutes_played'=>0,'dismissed'=>false];
    $totals[6]['points'] = 5;
    $result = (new GameweekScorer())->score(scoringSquad(),$totals,ScoringRules::pilot());
    // MID may replace missing MID, never the third defender; DEF replaces DEF.
    expect($result['substitutions'])->toBe([['out'=>1,'in'=>12],['out'=>5,'in'=>13],['out'=>2,'in'=>14]])
        ->and($result['effective_captain'])->toBe(6)->and($result['points'])->toBe(26);
});

it('keeps dismissed captain and doubles negative points, rejects incomplete totals', function () {
    $totals = array_fill_keys(range(1,15), ['points'=>2,'minutes_played'=>90,'dismissed'=>false]);
    $totals[5] = ['points'=>-3,'minutes_played'=>0,'dismissed'=>true];
    $scorer = new GameweekScorer();
    $r = $scorer->score(scoringSquad(),$totals,ScoringRules::pilot());
    expect($r['effective_captain'])->toBe(5)->and($r['captain_bonus'])->toBe(-3)->and($r['points'])->toBe(10);
    unset($totals[15]);
    expect(fn () => $scorer->score(scoringSquad(),$totals,ScoringRules::pilot()))->toThrow(InvalidArgumentException::class);
});

it('accepts all eight formations and leaves multiplier unset if neither plays', function () {
    $s = scoringSquad();
    $positions = $s['positions'];
    $by = [];
    foreach ($positions as $id=>$position) $by[$position][] = $id;
    $totals = array_fill_keys(range(1,15), ['points'=>0,'minutes_played'=>0,'dismissed'=>false]);
    foreach ([[3,4,3],[3,5,2],[4,3,3],[4,4,2],[4,5,1],[5,2,3],[5,3,2],[5,4,1]] as [$def,$mid,$fwd]) {
        $s['starters'] = [1,...array_slice($by['DEF'],0,$def),...array_slice($by['MID'],0,$mid),...array_slice($by['FWD'],0,$fwd)];
        $s['bench'] = array_values(array_diff([12,...$by['DEF'],...$by['MID'],...$by['FWD']],$s['starters']));
        $s['captain'] = $s['starters'][1];
        $s['vice'] = $s['starters'][2];
        $r = (new GameweekScorer())->score($s,$totals,ScoringRules::pilot());
        expect($r['effective_captain'])->toBeNull()->and($r['points'])->toBe(-4)->and($r['substitutions'])->toBe([]);
    }
});
