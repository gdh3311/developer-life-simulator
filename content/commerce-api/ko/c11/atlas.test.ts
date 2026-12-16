import { test } from 'node:test';
import assert from 'node:assert/strict';
import { reconcile } from '../src/mosaic/atlas.ts';

const first = {shopId:'M17',orderId:'O17',requestKey:'buy-17',eventId:'a',kind:'paid' as const,
  happenedAt:'2026-04-01T01:00Z', receivedAt:'2026-04-01T01:01Z'};
const late = {...first, eventId:'b',orderId:'LEGACY-17',receivedAt:'2026-06-05T01:15Z'};

test('별칭 재시도와 별도 요청', () => {
  assert.equal(reconcile([first, late]).count, 1);
  assert.equal(reconcile([first, {...late, requestKey:'other'}]).count, 2);
});
