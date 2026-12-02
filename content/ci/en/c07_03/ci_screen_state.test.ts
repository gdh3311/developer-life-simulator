import { test } from 'node:test';
import assert from 'node:assert/strict';
import { screenState } from '../src/orders/screen_state.ts';

test('[CI] An unrecognized status (payment_timeout) is unknown, never a failure', () => {
  assert.equal(screenState('payment_timeout'), 'unknown');
});

test('[CI] A missing status is unknown', () => {
  assert.equal(screenState(undefined), 'unknown');
  assert.equal(screenState(''), 'unknown');
});

test('[CI] No input produces failed', () => {
  for (const s of ['created', 'paid', 'shipped', 'refunded', 'payment_failed?', 'PAID', 'x']) {
    assert.notEqual(screenState(s), 'failed');
  }
});
