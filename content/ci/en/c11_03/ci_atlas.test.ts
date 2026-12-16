import { test } from 'node:test';
import assert from 'node:assert/strict';
import { reconcile } from '../src/mosaic/atlas.ts';

const first = {shopId:'M17',orderId:'O17',requestKey:'buy-17',eventId:'a',kind:'paid' as const,
  happenedAt:'2026-04-01T01:00Z', receivedAt:'2026-04-01T01:01Z'};
const late = {...first, eventId:'b',orderId:'LEGACY-17',receivedAt:'2026-06-05T01:15Z'};

test('[CI] Whitespace, shop and order boundaries', () => {
  assert.equal(reconcile([first, {...late,requestKey:' buy-17 '}]).count, 1);
  for (const change of [{shopId:'M18'}, {orderId:'O18'}])
    assert.equal(reconcile([first, {...late, ...change}]).count, 2);
  assert.equal(reconcile([{...first,shopId:'A:B',orderId:'C'}, {...late,shopId:'A',orderId:'B:C'}]).count,2);
});
