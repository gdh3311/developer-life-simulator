import { test } from 'node:test';
import assert from 'node:assert/strict';
import { exchange } from '../src/mosaic/exchange.ts';

const row = {orderId:'M-17',status:'paid',currency:'JPY',minor:123,email:'demo@example.invalid',note:'private'};
test('Support fields and settlement expiry', () => {
  assert.deepEqual(exchange(row,'support',0), {orderId:'M-17',status:'paid'});
  assert.equal(exchange(row,'settlement',30), null);
});
