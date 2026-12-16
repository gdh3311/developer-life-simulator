import { test } from 'node:test';
import assert from 'node:assert/strict';
import { replay } from '../src/mosaic/replay.ts';

const paid = {eventId:'A', kind:'paid' as const, happenedAt:'2027-04-02T00:10:00+09:00', receivedAt:'2027-04-01T16:03:00Z'};
const refund = {eventId:'B', kind:'refunded' as const, happenedAt:'2027-04-01T08:20:00-07:00', receivedAt:'2027-04-01T16:01:00Z'};
test('Late payment', () => {
  assert.deepEqual(replay([refund, paid]), {state:'refunded', count:2, lastReceived:Date.parse(paid.receivedAt)});
});
