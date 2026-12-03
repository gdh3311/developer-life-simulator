import { test } from 'node:test';
import assert from 'node:assert/strict';
import { refundTotal } from '../src/orders/refund.ts';

test('A discounted full refund never exceeds what was paid', () => {
  assert.equal(refundTotal(9999, 0.5), 4999);
});
