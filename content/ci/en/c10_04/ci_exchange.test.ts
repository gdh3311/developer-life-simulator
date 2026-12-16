import { test } from 'node:test';
import assert from 'node:assert/strict';
import { exchange } from '../src/mosaic/exchange.ts';

const row = {orderId:'M-17',status:'paid',currency:'JPY',minor:123,email:'demo@example.invalid',note:'private'};
test('[CI] Minimum fields per purpose and expiry boundaries', () => {
  const order = Object.freeze({...row, orderId:'M-18',minor:0,status:'refunded'});
  assert.deepEqual(exchange(order,'settlement',29), {orderId:'M-18',currency:'JPY',minor:0});
  assert.deepEqual(exchange(order,'support',6), {orderId:'M-18',status:'refunded'});
  assert.equal(exchange(order,'support',7),null);
  assert.equal(exchange(order,'settlement',31),null);
});
