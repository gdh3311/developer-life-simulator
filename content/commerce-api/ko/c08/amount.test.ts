import { test } from 'node:test';
import assert from 'node:assert/strict';
import { parseAmount } from '../src/legacy/amount.ts';

test('쉼표와 ’원’을 빼고 정수로 읽는다', () => {
  assert.equal(parseAmount('12,900원'), 12900);
  assert.equal(parseAmount('0원'), 0);
});

test('환불(음수) 금액도 읽는다', () => {
  assert.equal(parseAmount('-3,000원'), -3000);
});
