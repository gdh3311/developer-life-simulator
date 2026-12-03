import { test } from 'node:test';
import assert from 'node:assert/strict';
import { refundTotal } from '../src/orders/refund.ts';

test('할인 주문 전액 환불은 결제 금액을 넘지 않는다', () => {
  assert.equal(refundTotal(9999, 0.5), 4999);
});
