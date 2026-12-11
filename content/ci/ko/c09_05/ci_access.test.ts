import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const read = (f: string) => JSON.parse(readFileSync(new URL('../config/' + f, import.meta.url), 'utf8'));
const access = read('access.json');
const { leaving, issuedAt } = read('offboarding.json');

test('[CI] 떠나는 사람은 어떤 권한에도 남지 않는다', () => {
  const holders = [...access.deployApprovers, ...Object.values(access.oncall), ...access.repoAdmins, access.deployToken.owner];
  assert.ok(!holders.includes(leaving));
});

test('[CI] 모든 역할에 사람이 남아 있다 (관리자 2명 이상)', () => {
  assert.ok(access.deployApprovers.length >= 1);
  assert.ok(new Set(access.repoAdmins).size >= 2);
  for (const area of ['payments', 'platform', 'storefront']) {
    assert.ok(typeof access.oncall[area] === 'string' && access.oncall[area] !== '');
  }
});

test('[CI] 배포 토큰은 서비스 계정으로 옮기고 새로 발급한다', () => {
  assert.equal(access.deployToken.owner, 'platform-bot');
  assert.match(access.deployToken.issuedAt, /^\d{4}-\d{2}-\d{2}$/);
  assert.notEqual(access.deployToken.issuedAt, issuedAt);
});
