import { test } from 'node:test';
import assert from 'node:assert/strict';
import { replay } from '../src/mosaic/replay.ts';

const paid = {eventId:'A', kind:'paid' as const, happenedAt:'2027-04-02T00:10:00+09:00', receivedAt:'2027-04-01T16:03:00Z'};
const refund = {eventId:'B', kind:'refunded' as const, happenedAt:'2027-04-01T08:20:00-07:00', receivedAt:'2027-04-01T16:01:00Z'};
test('[CI] Retries, early refunds, ties and terminal state', () => {
  const retry = {...paid, receivedAt:'2027-04-01T18:00:00Z'};
  assert.deepEqual(replay([retry, refund, paid]), {state:'refunded', count:2, lastReceived:Date.parse(retry.receivedAt)});
  assert.equal(replay([refund]).state, 'pending');
  assert.equal(replay([paid, {...refund, happenedAt:'2027-04-01T15:09:00Z'}]).state, 'paid');
  assert.equal(replay([refund, {...paid, happenedAt:refund.happenedAt}]).state, 'refunded');
  assert.equal(replay([refund, paid, {...retry,eventId:'C',happenedAt:retry.receivedAt}]).state,'refunded');
  assert.deepEqual(replay([]), {state:'pending', count:0, lastReceived:0});
});
