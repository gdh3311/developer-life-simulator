import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const read = (f: string) => JSON.parse(readFileSync(new URL('../config/' + f, import.meta.url), 'utf8'));
const access = read('access.json');
const { leaving, issuedAt } = read('offboarding.json');

test('[CI] The person leaving holds no role', () => {
  const holders = [...access.deployApprovers, ...Object.values(access.oncall), ...access.repoAdmins, access.deployToken.owner];
  assert.ok(!holders.includes(leaving));
});

test('[CI] Every role still has someone (at least 2 admins)', () => {
  assert.ok(access.deployApprovers.length >= 1);
  assert.ok(new Set(access.repoAdmins).size >= 2);
  for (const area of ['payments', 'platform', 'storefront']) {
    assert.ok(typeof access.oncall[area] === 'string' && access.oncall[area] !== '');
  }
});

test('[CI] The deploy token moves to the service account and is reissued', () => {
  assert.equal(access.deployToken.owner, 'platform-bot');
  assert.match(access.deployToken.issuedAt, /^\d{4}-\d{2}-\d{2}$/);
  assert.notEqual(access.deployToken.issuedAt, issuedAt);
});
