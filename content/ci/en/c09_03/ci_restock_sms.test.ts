import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { shouldSend } from '../src/preorder/restock_sms.ts';

const limited = { mode: 'limited' as const, sellers: ['mosaic'], noticeDays: 30 };

test('[CI] off sends to no one', () => {
  const off = { mode: 'off' as const, sellers: ['mosaic'], noticeDays: 30 };
  assert.equal(shouldSend(off, 'mosaic', 0), false);
  assert.equal(shouldSend(off, 'moonlight', 0), false);
});

test('[CI] limited sends only to listed sellers', () => {
  assert.equal(shouldSend(limited, 'mosaic', 0), true);
  assert.equal(shouldSend(limited, 'moonlight', 0), false);
});

test('[CI] from the day the notice period ends, listed sellers get nothing either', () => {
  assert.equal(shouldSend(limited, 'mosaic', 29), true);
  assert.equal(shouldSend(limited, 'mosaic', 30), false);
  assert.equal(shouldSend(limited, 'mosaic', 90), false);
});

test('[CI] config: one core seller, notice of at least one pre-order cycle', () => {
  const config = JSON.parse(readFileSync(new URL('../config/restock_sms.json', import.meta.url), 'utf8'));
  assert.deepEqual(Object.keys(config).sort(), ['mode', 'noticeDays', 'sellers']);
  assert.equal(config.mode, 'limited');
  assert.deepEqual(config.sellers, ['mosaic']);
  assert.ok(Number.isInteger(config.noticeDays) && config.noticeDays >= 28);
});
