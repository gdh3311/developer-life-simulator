import { test } from 'node:test';
import assert from 'node:assert/strict';
import { route } from '../src/ops/alert_router.ts';

test('알림은 누군가에게 간다', () => {
  const pages = route([{ service: 'payments', key: 'timeout', at: 540 }], {}, 'platform-oncall');
  assert.equal(pages.length, 1);
  assert.ok(pages[0].to.length > 0);
});
