import { test } from 'node:test';
import assert from 'node:assert/strict';
import { shouldSend } from '../src/preorder/restock_sms.ts';

test('켜져 있으면 모든 판매자에게 보낸다', () => {
  const config = { mode: 'on' as const, sellers: [], noticeDays: 0 };
  assert.equal(shouldSend(config, 'moonlight', 0), true);
  assert.equal(shouldSend(config, 'mosaic', 45), true);
});
