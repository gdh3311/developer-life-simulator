import { test } from 'node:test';
import assert from 'node:assert/strict';
import { route } from '../src/ops/alert_router.ts';

const owners = { payments: 'jiwoo', prices: 'mina' };
const a = (service: string, key: string, at: number) => ({ service, key, at });

test('[CI] 담당표의 담당자에게 보낸다', () => {
  assert.deepEqual(route([a('payments', 'timeout', 0), a('prices', 'stale', 1)], owners, 'platform-oncall').map((p) => p.to), ['jiwoo', 'mina']);
});

test('[CI] 담당이 없는 서비스는 팀 당번 채널로 간다', () => {
  assert.deepEqual(route([a('reports', 'late', 0)], owners, 'platform-oncall').map((p) => p.to), ['platform-oncall']);
});

test('[CI] 같은 알림은 마지막 호출 뒤 10분 안에 다시 부르지 않는다', () => {
  const pages = route([a('payments', 'timeout', 0), a('payments', 'timeout', 3), a('payments', 'timeout', 9)], owners, 'platform-oncall');
  assert.deepEqual(pages.map((p) => p.alert.at), [0]);
});

test('[CI] 계속되는 장애는 10분마다 다시 부른다', () => {
  const storm = [0, 4, 8, 12, 16, 20, 24].map((at) => a('payments', 'timeout', at));
  assert.deepEqual(route(storm, owners, 'platform-oncall').map((p) => p.alert.at), [0, 12, 24]);
  assert.deepEqual(route([a('payments', 'timeout', 0), a('payments', 'timeout', 10)], owners, 'x').map((p) => p.alert.at), [0, 10]);
});

test('[CI] 다른 알림은 따로 부른다', () => {
  const pages = route([a('payments', 'timeout', 0), a('payments', 'declined', 1), a('prices', 'timeout', 2)], owners, 'x');
  assert.equal(pages.length, 3);
});
