import { test } from 'node:test';
import assert from 'node:assert/strict';
import { normalizePhone } from '../src/legacy/phone.ts';

test('하이픈이 있는 휴대폰 번호', () => {
  assert.equal(normalizePhone('010-1234-5678'), '+821012345678');
});

test('서울 지역 번호', () => {
  assert.equal(normalizePhone('02-345-6789'), '+8223456789');
});
