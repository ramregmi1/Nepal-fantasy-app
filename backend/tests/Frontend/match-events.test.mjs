import { test } from 'node:test';
import assert from 'node:assert/strict';
import {draftEvent, reviewAssessment, requestError} from '../../resources/js/match-events.mjs';
const roster=[{id:1}], types=['goal','minutes_played','saves'];
const row=(type,minute,value)=>({player_id:1,type,minute,value});
test('reject blanks, foreign players and invalid types; accept zero',()=>{
  assert.throws(()=>draftEvent(row('goal','',1),roster,types,[]));
  assert.throws(()=>draftEvent(row('saves',null,''),roster,types,[]));
  assert.throws(()=>draftEvent({...row('goal',1,1),player_id:2},roster,types,[]));
  assert.throws(()=>draftEvent(row('invalid',1,1),roster,types,[]));
  assert.deepEqual(draftEvent(row('saves',null,0),roster,types,[]),row('saves',null,0));
  assert.deepEqual(draftEvent(row('goal',0,1),roster,types,[]),row('goal',0,1));
});
test('timed repeats allowed, totals unique, edit existing total allowed',()=>{
  const goal=row('goal',30,1), saves=row('saves',null,2);
  assert.deepEqual(draftEvent(goal,roster,types,[goal]),goal);
  assert.throws(()=>draftEvent(saves,roster,types,[saves]));
  assert.deepEqual(draftEvent(saves,roster,types,[saves],0),saves);
});
test('review disallows unresolved and contradictory aggregate selections',()=>{
  const a=row('minutes_played',null,90), b=row('minutes_played',null,80);
  const review={verified:false,submissions:[{events:[a]},{events:[b]}],conflicts:[{event:a,resolved_count:null},{event:b,resolved_count:1}]};
  assert.equal(reviewAssessment(review).unresolved,1);
  review.conflicts[0].resolved_count=1;
  assert.equal(reviewAssessment(review).contradictory,true);
  review.conflicts[0].resolved_count=0;
  assert.equal(reviewAssessment(review).ready,true);
  review.verified=true; assert.equal(reviewAssessment(review).ready,false);
});
test('matching empty and repeated submissions are ready',()=>{
  for(const events of [[],[row('goal',20,1),row('goal',20,1)]]) {
    assert.equal(reviewAssessment({verified:false,submissions:[{events},{events}],conflicts:[]}).ready,true);
  }
});
test('server errors are safe and stale changes require refresh',()=>{
  assert.equal(requestError({response:{status:409,data:{message:'Conflict resolution changed.'}}}),'Conflict resolution changed.');
  assert.doesNotMatch(requestError({response:{status:500,data:{message:'private internal trace'}}}),/private/);
  assert.match(requestError({}),/Refresh/);
});
