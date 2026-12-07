import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const config = JSON.parse(readFileSync(new URL('../config/notice_rollout.json', import.meta.url), 'utf8'));

test("[CI] only Sunrise resumes and a mismatch stops the rollout", () => {
  assert.deepEqual(Object.keys(config).sort(), ['enabledSellers', 'observer', 'rollbackOn']);
  assert.deepEqual(config.enabledSellers, ['sunrise']);
  assert.ok(['hana', 'mina'].includes(config.observer));
  assert.equal(config.rollbackOn, 'notice_mismatch');
});
