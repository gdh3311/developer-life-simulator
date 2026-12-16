import { test } from 'node:test';
import assert from 'node:assert/strict';
import { total } from '../src/mosaic/money.ts';

test('[CI] Floating point drift and yen refunds', () => {
  assert.deepEqual(total('USD',['0.1','0.2']), {currency:'USD', minor:30});
  assert.equal(total('USD',['-0.01','-1.2','2']).minor,79);
  assert.equal(total('USD',['80000000000000.01','-80000000000000.00']).minor,1);
  assert.deepEqual(total('JPY',['700','-5']), {currency:'JPY', minor:695});
  assert.equal(total('KRW',[]).minor,0);
});
