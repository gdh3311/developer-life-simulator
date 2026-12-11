import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const access = JSON.parse(readFileSync(new URL('../config/access.json', import.meta.url), 'utf8'));

test("the access config has its shape", () => {
  assert.ok(Array.isArray(access.deployApprovers) && Array.isArray(access.repoAdmins));
  assert.equal(typeof access.oncall, 'object');
  assert.equal(typeof access.deployToken.owner, 'string');
});
