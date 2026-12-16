import { test } from 'node:test';
import assert from 'node:assert/strict';
import { reconcile } from '../src/mosaic/atlas.ts';

const first = {shopId:'M17',orderId:'O17',requestKey:'buy-17',eventId:'a',kind:'paid' as const,
  happenedAt:'2026-04-01T01:00Z', receivedAt:'2026-04-01T01:01Z'};
const late = {...first, eventId:'b',orderId:'LEGACY-17',receivedAt:'2026-06-05T01:15Z'};

test('[CI] Late payment retry preserves refund', () => {
  const refund = {...first, eventId:'c', requestKey:'refund-17', kind:'refunded' as const,
    happenedAt:'2026-04-01T01:10Z', receivedAt:'2026-04-01T01:11Z'};
  const result = reconcile([Object.freeze(late), refund, first]);
  assert.equal(result.state, 'refunded');
  assert.equal(result.count, 2);
  assert.equal(result.lastReceived, Date.parse(late.receivedAt));
  console.log('ATLAS_RESULT=' + JSON.stringify(result));
});
