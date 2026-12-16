import { test } from 'node:test';
import assert from 'node:assert/strict';
import { total } from '../src/mosaic/money.ts';

test('통화와 최소 단위', () => {
  assert.deepEqual(total('KRW', ['1200', '-250']), {currency:'KRW', minor:950});
  assert.deepEqual(total('USD', ['1.2', '0.05']), {currency:'USD', minor:125});
});
