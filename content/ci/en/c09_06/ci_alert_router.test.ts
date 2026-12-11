import { test } from 'node:test';
import assert from 'node:assert/strict';
import { route } from '../src/ops/alert_router.ts';

const owners = { payments: 'jiwoo', prices: 'mina' };
const a = (service: string, key: string, at: number) => ({ service, key, at });

test('[CI] Pages the owner from the owner table', () => {
  assert.deepEqual(route([a('payments', 'timeout', 0), a('prices', 'stale', 1)], owners, 'platform-oncall').map((p) => p.to), ['jiwoo', 'mina']);
});

test('[CI] A service with no owner goes to the team on-call channel', () => {
  assert.deepEqual(route([a('reports', 'late', 0)], owners, 'platform-oncall').map((p) => p.to), ['platform-oncall']);
});

test('[CI] The same alert isn’t paged again within 10 minutes of the last page', () => {
  const pages = route([a('payments', 'timeout', 0), a('payments', 'timeout', 3), a('payments', 'timeout', 9)], owners, 'platform-oncall');
  assert.deepEqual(pages.map((p) => p.alert.at), [0]);
});

test('[CI] An ongoing incident pages again every 10 minutes', () => {
  const storm = [0, 4, 8, 12, 16, 20, 24].map((at) => a('payments', 'timeout', at));
  assert.deepEqual(route(storm, owners, 'platform-oncall').map((p) => p.alert.at), [0, 12, 24]);
  assert.deepEqual(route([a('payments', 'timeout', 0), a('payments', 'timeout', 10)], owners, 'x').map((p) => p.alert.at), [0, 10]);
});

test('[CI] Different alerts page separately', () => {
  const pages = route([a('payments', 'timeout', 0), a('payments', 'declined', 1), a('prices', 'timeout', 2)], owners, 'x');
  assert.equal(pages.length, 3);
});
