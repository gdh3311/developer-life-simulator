import { test } from 'node:test';
import assert from 'node:assert/strict';
import { legacyTimeToIso } from '../src/legacy/order_time.ts';

test('Converts a legacy time to an ISO string', () => {
  assert.equal(legacyTimeToIso('2024-03-01 15:30'), '2024-03-01T15:30:00.000Z');
});

test('An order just after midnight keeps its date', () => {
  assert.ok(legacyTimeToIso('2024-03-01 00:30').startsWith('2024-03-01'));
});
