import { test } from 'node:test';
import assert from 'node:assert/strict';
import { lookup } from '../src/refunds/lookup.ts';

test('Look up by order ID only', () => {
  assert.equal(lookup({orderId:'O17', paymentId:'P17'}), 'O17');
  assert.equal(lookup({paymentId:'P17'}), null);
});
