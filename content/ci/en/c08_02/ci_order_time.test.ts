import { test } from 'node:test';
import assert from 'node:assert/strict';
import { legacyTimeToIso } from '../src/legacy/order_time.ts';
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

test('[CI] Legacy times are Korean time (00:30 KST = 15:30 UTC the day before)', () => {
  assert.equal(legacyTimeToIso('2024-03-01 00:30'), '2024-02-29T15:30:00.000Z');
  assert.equal(legacyTimeToIso('2024-03-01 15:30'), '2024-03-01T06:30:00.000Z');
});

test('[CI] A late New Year’s Eve order doesn’t move to next year', () => {
  assert.equal(legacyTimeToIso('2023-12-31 23:59'), '2023-12-31T14:59:00.000Z');
  assert.equal(legacyTimeToIso('2024-01-01 08:59'), '2023-12-31T23:59:00.000Z');
});

test('[CI] A separate contract test written from the policy exists', () => {
  const dir = fileURLToPath(new URL('.', import.meta.url));
  const own = new Set(['legacy_order_time.test.ts']);
  const found = readdirSync(dir).filter((f) => f.endsWith('.test.ts') && !f.startsWith('ci_') && !own.has(f))
    .some((f) => readFileSync(join(dir, f), 'utf8').includes('legacyTimeToIso'));
  assert.ok(found);
});
