import { test } from 'node:test';
import assert from 'node:assert/strict';
import { normalizePhone } from '../src/legacy/phone.ts';

test('A mobile number with hyphens', () => {
  assert.equal(normalizePhone('010-1234-5678'), '+821012345678');
});

test('A Seoul landline', () => {
  assert.equal(normalizePhone('02-345-6789'), '+8223456789');
});
