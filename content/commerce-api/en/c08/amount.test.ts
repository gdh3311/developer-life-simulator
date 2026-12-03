import { test } from 'node:test';
import assert from 'node:assert/strict';
import { parseAmount } from '../src/legacy/amount.ts';

test('Reads digits without commas and ’원’', () => {
  assert.equal(parseAmount('12,900원'), 12900);
  assert.equal(parseAmount('0원'), 0);
});

test('Reads refunds (negative amounts)', () => {
  assert.equal(parseAmount('-3,000원'), -3000);
});
