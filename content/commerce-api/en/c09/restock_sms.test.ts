import { test } from 'node:test';
import assert from 'node:assert/strict';
import { shouldSend } from '../src/preorder/restock_sms.ts';

test('Sends to every seller while it is on', () => {
  const config = { mode: 'on' as const, sellers: [], noticeDays: 0 };
  assert.equal(shouldSend(config, 'moonlight', 0), true);
  assert.equal(shouldSend(config, 'mosaic', 45), true);
});
