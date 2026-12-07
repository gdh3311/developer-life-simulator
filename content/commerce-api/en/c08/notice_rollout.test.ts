import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const config = JSON.parse(readFileSync(new URL('../config/notice_rollout.json', import.meta.url), 'utf8'));

test("the rollout has sellers, an observer, and a stop condition", () => {
  assert.ok(Array.isArray(config.enabledSellers) && config.enabledSellers.length > 0);
  assert.ok(['hana', 'mina'].includes(config.observer));
  assert.equal(config.rollbackOn, 'notice_mismatch');
});
