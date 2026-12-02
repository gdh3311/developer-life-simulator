import { test } from 'node:test';
import assert from 'node:assert/strict';
import { screenState } from '../src/orders/screen_state.ts';

test('[CI] 모르는 상태(payment_timeout)는 unknown — 실패로 보이지 않는다', () => {
  assert.equal(screenState('payment_timeout'), 'unknown');
});

test('[CI] 상태가 비어 있으면 unknown', () => {
  assert.equal(screenState(undefined), 'unknown');
  assert.equal(screenState(''), 'unknown');
});

test('[CI] 어떤 입력도 failed를 내지 않는다', () => {
  for (const s of ['created', 'paid', 'shipped', 'refunded', 'payment_failed?', 'PAID', 'x']) {
    assert.notEqual(screenState(s), 'failed');
  }
});
