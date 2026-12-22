import {test} from 'node:test';
import assert from 'node:assert/strict';
import {selectRecommendations,validPreferences} from '../_shared/recommendation.mjs';

test('accepts only bounded, nonempty preferences', () => {
  assert.equal(validPreferences('  nhac jazz  '), true);
  assert.equal(validPreferences('  a '), false);
  assert.equal(validPreferences('x'.repeat(501)), false);
  assert.equal(validPreferences(null), false);
});
test('rejects invented, duplicate and empty recommendations', () => {
  const data={recommendations:[{id:'fake',reason:'invented'},{id:'a',reason:' First '},{id:'a',reason:'repeat'},{id:'b',reason:' '},{id:'c',reason:'Match'}]};
  assert.deepEqual(selectRecommendations(data,['a','b','c']),[{id:'a',reason:'First'},{id:'c',reason:'Match'}]);
  assert.deepEqual(selectRecommendations({recommendations:'bad'},['a']),[]);
});
test('limits count and reason length', () => {
  const data={recommendations:['a','b','c','d'].map(id=>({id,reason:'x'.repeat(300)}))};
  const result=selectRecommendations(data,['a','b','c','d']);
  assert.equal(result.length,3);
  assert.equal(result[0].reason.length,240);
});
