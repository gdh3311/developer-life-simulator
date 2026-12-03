import { test } from 'node:test';
import assert from 'node:assert/strict';
import { NoticeCache } from '../src/sellers/notice_cache.ts';

const source = (notices: Record<string, string>) => {
  const s = { reads: 0, async get(seller: string, slug: string) { s.reads += 1; return notices[seller + '/' + slug] ?? ''; }, notices };
  return s;
};
const clock = () => { let t = 0; return { now: () => t, advance: (ms: number) => { t += ms; } }; };

test('Notices are read from the cache', async () => {
  const src = source({ 'moon/tea-set': '3/5까지 배송 지연' });
  const cache = new NoticeCache(src, clock());
  await cache.notice('moon', 'tea-set');
  assert.equal(await cache.notice('moon', 'tea-set'), '3/5까지 배송 지연');
  assert.equal(src.reads, 1);
});

test('Editing a notice re-reads it', async () => {
  const src = source({ 'moon/tea-set': 'old' });
  const cache = new NoticeCache(src, clock());
  await cache.notice('moon', 'tea-set');
  src.notices['moon/tea-set'] = 'new';
  cache.invalidate('moon', 'tea-set');
  assert.equal(await cache.notice('moon', 'tea-set'), 'new');
});
