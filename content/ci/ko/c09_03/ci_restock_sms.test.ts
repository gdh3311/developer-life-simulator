import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { shouldSend } from '../src/preorder/restock_sms.ts';

const limited = { mode: 'limited' as const, sellers: ['mosaic'], noticeDays: 30 };

test('[CI] off이면 아무에게도 보내지 않는다', () => {
  const off = { mode: 'off' as const, sellers: ['mosaic'], noticeDays: 30 };
  assert.equal(shouldSend(off, 'mosaic', 0), false);
  assert.equal(shouldSend(off, 'moonlight', 0), false);
});

test('[CI] limited이면 목록의 판매자에게만 보낸다', () => {
  assert.equal(shouldSend(limited, 'mosaic', 0), true);
  assert.equal(shouldSend(limited, 'moonlight', 0), false);
});

test('[CI] 공지 기간이 끝나는 날부터는 목록의 판매자에게도 보내지 않는다', () => {
  assert.equal(shouldSend(limited, 'mosaic', 29), true);
  assert.equal(shouldSend(limited, 'mosaic', 30), false);
  assert.equal(shouldSend(limited, 'mosaic', 90), false);
});

test('[CI] 설정: 핵심 판매자 한 곳, 예약 한 주기 이상 공지', () => {
  const config = JSON.parse(readFileSync(new URL('../config/restock_sms.json', import.meta.url), 'utf8'));
  assert.deepEqual(Object.keys(config).sort(), ['mode', 'noticeDays', 'sellers']);
  assert.equal(config.mode, 'limited');
  assert.deepEqual(config.sellers, ['mosaic']);
  assert.ok(Number.isInteger(config.noticeDays) && config.noticeDays >= 28);
});
