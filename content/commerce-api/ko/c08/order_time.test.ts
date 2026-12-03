import { test } from 'node:test';
import assert from 'node:assert/strict';
import { legacyTimeToIso } from '../src/legacy/order_time.ts';

test('레거시 시각을 ISO 문자열로 바꾼다', () => {
  assert.equal(legacyTimeToIso('2024-03-01 15:30'), '2024-03-01T15:30:00.000Z');
});

test('자정 직후 주문도 같은 날짜로 남는다', () => {
  assert.ok(legacyTimeToIso('2024-03-01 00:30').startsWith('2024-03-01'));
});
