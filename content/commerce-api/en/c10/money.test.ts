import { test } from 'node:test';
import assert from 'node:assert/strict';
import { total } from '../src/mosaic/money.ts';

test('Currency and minor units', () => {
  assert.deepEqual(total('KRW', ['1200', '-250']), {currency:'KRW', minor:950});
  assert.deepEqual(total('USD', ['1.2', '0.05']), {currency:'USD', minor:125});
});
