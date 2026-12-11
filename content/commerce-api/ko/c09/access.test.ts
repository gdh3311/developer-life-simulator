import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const access = JSON.parse(readFileSync(new URL('../config/access.json', import.meta.url), 'utf8'));

test("권한 설정의 형식이 맞다", () => {
  assert.ok(Array.isArray(access.deployApprovers) && Array.isArray(access.repoAdmins));
  assert.equal(typeof access.oncall, 'object');
  assert.equal(typeof access.deployToken.owner, 'string');
});
