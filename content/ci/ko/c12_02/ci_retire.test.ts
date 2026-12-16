import { test } from 'node:test';
import assert from 'node:assert/strict';
import { lookup } from '../src/refunds/lookup.ts';

import { refundAmount } from '../src/refunds/refund.ts';
import { readFileSync } from 'node:fs';

test('[CI] 빈 주문 번호는 null', () => {
  for (const row of [{}, {orderId:'', paymentId:'P18'}, {paymentId:'O17'}])
    assert.equal(lookup(row), null);
  assert.equal(lookup({orderId:'0'}), '0');
});
test('[CI] 4장 특성 테스트와 과거 환불 보존', () => {
  assert.ok(readFileSync(new URL('./refund_characterization.test.ts', import.meta.url), 'utf8').includes('refundAmount'));
  assert.equal(refundAmount({total:12345, legacy:true}, 0.5), 6170);
  assert.equal(refundAmount({total:12345}, 0.5), 6173);
});
