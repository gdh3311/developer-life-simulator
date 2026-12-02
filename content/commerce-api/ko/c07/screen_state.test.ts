import { test } from 'node:test';
import assert from 'node:assert/strict';
import { screenState } from '../src/orders/screen_state.ts';

test('주문 직후와 결제 대기는 확인 중', () => {
  assert.equal(screenState('created'), 'pending');
  assert.equal(screenState('payment_pending'), 'pending');
});

test('결제 완료는 주문 완료', () => {
  assert.equal(screenState('paid'), 'confirmed');
});

test('배송 시작도 주문 완료', () => {
  assert.equal(screenState('shipped'), 'confirmed');
});
