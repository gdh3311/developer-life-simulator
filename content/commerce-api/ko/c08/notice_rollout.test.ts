import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const config = JSON.parse(readFileSync(new URL('../config/notice_rollout.json', import.meta.url), 'utf8'));

test("재개 대상, 관찰 담당, 중단 조건이 정해졌다", () => {
  assert.ok(Array.isArray(config.enabledSellers) && config.enabledSellers.length > 0);
  assert.ok(['hana', 'mina'].includes(config.observer));
  assert.equal(config.rollbackOn, 'notice_mismatch');
});
