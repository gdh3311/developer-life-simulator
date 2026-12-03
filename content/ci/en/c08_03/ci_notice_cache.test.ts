import { test } from 'node:test';
import assert from 'node:assert/strict';
import { NoticeCache } from '../src/sellers/notice_cache.ts';
import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';

const source = (notices: Record<string, string>) => {
  const s = { reads: 0, async get(seller: string, slug: string) { s.reads += 1; return notices[seller + '/' + slug] ?? ''; }, notices };
  return s;
};
const clock = () => { let t = 0; return { now: () => t, advance: (ms: number) => { t += ms; } }; };

test('[CI] Each seller sees their own notice on the same product slug', async () => {
  const src = source({ 'moon/tea-set': '휴가 중', 'sun/tea-set': '' });
  const cache = new NoticeCache(src, clock());
  assert.equal(await cache.notice('moon', 'tea-set'), '휴가 중');
  assert.equal(await cache.notice('sun', 'tea-set'), '');
});

test('[CI] A ’:’ inside an ID can’t make two sellers’ keys collide', async () => {
  const src = source({ 'a:b/c': 'first', 'a/b:c': 'second' });
  const cache = new NoticeCache(src, clock());
  assert.equal(await cache.notice('a:b', 'c'), 'first');
  assert.equal(await cache.notice('a', 'b:c'), 'second');
});

test('[CI] Invalidating one seller keeps the other’s cache', async () => {
  const src = source({ 'moon/tea-set': 'm', 'sun/tea-set': 's' });
  const cache = new NoticeCache(src, clock());
  await cache.notice('moon', 'tea-set');
  await cache.notice('sun', 'tea-set');
  const before = src.reads;
  cache.invalidate('moon', 'tea-set');
  await cache.notice('sun', 'tea-set');
  assert.equal(src.reads, before);
});

test('[CI] A reproduction test that mixes sellers exists', () => {
  const dir = fileURLToPath(new URL('.', import.meta.url));
  const own = new Set(['notice_cache.test.ts']);
  const found = readdirSync(dir).filter((f) => f.endsWith('.test.ts') && !f.startsWith('ci_') && !own.has(f))
    .some((f) => readFileSync(join(dir, f), 'utf8').includes('NoticeCache'));
  assert.ok(found);
});
