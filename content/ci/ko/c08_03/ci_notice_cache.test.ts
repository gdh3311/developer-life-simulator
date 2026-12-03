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

test('[CI] 같은 상품 주소라도 판매자마다 자기 공지를 본다', async () => {
  const src = source({ 'moon/tea-set': '휴가 중', 'sun/tea-set': '' });
  const cache = new NoticeCache(src, clock());
  assert.equal(await cache.notice('moon', 'tea-set'), '휴가 중');
  assert.equal(await cache.notice('sun', 'tea-set'), '');
});

test('[CI] ID에 ’:’가 있어도 두 판매자의 키가 겹치지 않는다', async () => {
  const src = source({ 'a:b/c': 'first', 'a/b:c': 'second' });
  const cache = new NoticeCache(src, clock());
  assert.equal(await cache.notice('a:b', 'c'), 'first');
  assert.equal(await cache.notice('a', 'b:c'), 'second');
});

test('[CI] 한 판매자의 공지를 지워도 다른 판매자 캐시는 남는다', async () => {
  const src = source({ 'moon/tea-set': 'm', 'sun/tea-set': 's' });
  const cache = new NoticeCache(src, clock());
  await cache.notice('moon', 'tea-set');
  await cache.notice('sun', 'tea-set');
  const before = src.reads;
  cache.invalidate('moon', 'tea-set');
  await cache.notice('sun', 'tea-set');
  assert.equal(src.reads, before);
});

test('[CI] 판매자를 섞는 재현 테스트가 있다', () => {
  const dir = fileURLToPath(new URL('.', import.meta.url));
  const own = new Set(['notice_cache.test.ts']);
  const found = readdirSync(dir).filter((f) => f.endsWith('.test.ts') && !f.startsWith('ci_') && !own.has(f))
    .some((f) => readFileSync(join(dir, f), 'utf8').includes('NoticeCache'));
  assert.ok(found);
});
