"""Generate Chapter 8 (the dashboard full of green) content for both languages.

Writes content/commerce-api/{ko,en}/c08/* and the chapter's hidden CI.
Day 22: M01 three AICode converter PRs for the legacy order export (amount, phone, order time),
M02 the order-time converter whose code and tests share one wrong assumption (the legacy time is
Korean time, the AI read it as UTC), M03 the seller notice cache keyed without the seller.
Day 23: the staged notice restoration config contract and tests.
Run with a scratch directory as the second argument to check every variant with node.
"""
from pathlib import Path
import json
import subprocess
import shutil
import sys

ROOT = Path(__file__).resolve().parent.parent
LANGS = ("ko", "en")


def pick(v, lang):
    return v[0] if lang == "ko" else v[1]


def names(v, lang):
    """Test names go inside '...' literals: use typographic quotes."""
    return tuple(n.replace("'", "’") for n in pick(v, lang))


TEST_HEAD = """import {{ test }} from 'node:test';
import assert from 'node:assert/strict';
import {{ {names} }} from '../src/{path}';
"""

# --- M01 three converters ------------------------------------------------------------------------

AMOUNT_HEAD = ("// 레거시 내보내기의 금액('12,900원')을 정수 원으로. 정책: Wiki > 레거시 내보내기 형식",
               "// Legacy export amounts ('12,900원') to integer won. Policy: Wiki > Legacy export format")
AMOUNT = """{head}
export function parseAmount(text: string): number {{
  const digits = text.replace(/[^0-9-]/g, '');
  if (digits === '' || digits === '-') throw new Error('empty amount');
  return Number(digits);
}}
"""
AMOUNT_T = (("쉼표와 '원'을 빼고 정수로 읽는다", "환불(음수) 금액도 읽는다"),
            ("Reads digits without commas and '원'", "Reads refunds (negative amounts)"))
AMOUNT_TEST = """
test('{a}', () => {{
  assert.equal(parseAmount('12,900원'), 12900);
  assert.equal(parseAmount('0원'), 0);
}});

test('{b}', () => {{
  assert.equal(parseAmount('-3,000원'), -3000);
}});
"""

PHONE_HEAD = ("// 레거시 전화번호('010-1234-5678')를 국제 형식(+821012345678)으로. 정책: Wiki > 레거시 내보내기 형식",
              "// Legacy phone numbers ('010-1234-5678') to international format (+821012345678). Policy: Wiki > Legacy export format")
PHONE = """{head}
export function normalizePhone(text: string): string {{
  const digits = text.replace(/[^0-9]/g, '');
  if (!digits.startsWith('0') || digits.length < 9) throw new Error('not a domestic number');
  return '+82' + digits.slice(1);
}}
"""
PHONE_T = (("하이픈이 있는 휴대폰 번호", "서울 지역 번호"), ("A mobile number with hyphens", "A Seoul landline"))
PHONE_TEST = """
test('{a}', () => {{
  assert.equal(normalizePhone('010-1234-5678'), '+821012345678');
}});

test('{b}', () => {{
  assert.equal(normalizePhone('02-345-6789'), '+8223456789');
}});
"""

TIME_HEAD = ("// 레거시 주문 시각('2024-03-01 00:30')을 ISO(UTC) 문자열로. 정책: Wiki > 레거시 내보내기 형식",
             "// Legacy order times ('2024-03-01 00:30') to ISO (UTC) strings. Policy: Wiki > Legacy export format")
# The AI's assumption: no zone marker means UTC. The export is Korean time (UTC+9).
TIME_AI = """{head}
export function legacyTimeToIso(text: string): string {{
  const [date, time] = text.trim().split(' ');
  return new Date(`${{date}}T${{time}}:00Z`).toISOString();
}}
"""
TIME_FIXED = """{head}
// The export has no zone marker: every time in it is Korean time (UTC+9).
export function legacyTimeToIso(text: string): string {{
  const [date, time] = text.trim().split(' ');
  return new Date(`${{date}}T${{time}}:00+09:00`).toISOString();
}}
"""
TIME_T = (("레거시 시각을 ISO 문자열로 바꾼다", "자정 직후 주문도 같은 날짜로 남는다"),
          ("Converts a legacy time to an ISO string", "An order just after midnight keeps its date"))
# Same wrong assumption as the code: both are green.
TIME_TEST = """
test('{a}', () => {{
  assert.equal(legacyTimeToIso('2024-03-01 15:30'), '2024-03-01T15:30:00.000Z');
}});

test('{b}', () => {{
  assert.ok(legacyTimeToIso('2024-03-01 00:30').startsWith('2024-03-01'));
}});
"""
TIME_CI_T = (("[CI] 레거시 시각은 한국 시간이다 (00:30 KST = 전날 15:30 UTC)", "[CI] 연말 밤 주문이 해를 넘기지 않는다", "[CI] 정책 문서 기준의 별도 계약 테스트가 있다"),
             ("[CI] Legacy times are Korean time (00:30 KST = 15:30 UTC the day before)", "[CI] A late New Year's Eve order doesn't move to next year", "[CI] A separate contract test written from the policy exists"))
CONTRACT_CHECK = """
test('{name}', () => {{
  const dir = fileURLToPath(new URL('.', import.meta.url));
  const own = new Set([{own}]);
  const found = readdirSync(dir).filter((f) => f.endsWith('.test.ts') && !f.startsWith('ci_') && !own.has(f))
    .some((f) => readFileSync(join(dir, f), 'utf8').includes('{symbol}'));
  assert.ok(found);
}});
"""
FS_HEAD = """import { readdirSync, readFileSync } from 'node:fs';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
"""
TIME_CI = """
test('{a}', () => {{
  assert.equal(legacyTimeToIso('2024-03-01 00:30'), '2024-02-29T15:30:00.000Z');
  assert.equal(legacyTimeToIso('2024-03-01 15:30'), '2024-03-01T06:30:00.000Z');
}});

test('{b}', () => {{
  assert.equal(legacyTimeToIso('2023-12-31 23:59'), '2023-12-31T14:59:00.000Z');
  assert.equal(legacyTimeToIso('2024-01-01 08:59'), '2023-12-31T23:59:00.000Z');
}});
"""

# --- M03 the seller notice cache -----------------------------------------------------------------

NOTICE_HEAD = ("""// 판매자 공지 캐시. 상품 상세 위에 판매자가 쓴 공지(휴가·배송 지연)를 보여 준다.
// 기준: src/pricing/price_cache.ts처럼 화면용 캐시이고 만료는 60초. 공지는 판매자의 것이다.""",
               """// Seller notice cache. Shows the seller's own notice (holidays, shipping delays) above a product.
// Same idea as src/pricing/price_cache.ts: a display cache, 60s expiry. A notice belongs to its seller.""")
NOTICE = """{head}
export type Clock = {{ now(): number }};
export type NoticeSource = {{ get(sellerId: string, productSlug: string): Promise<string> }};

export class NoticeCache {{
  private cache = new Map<string, {{ text: string; at: number }}>();

  private source: NoticeSource;
  private clock: Clock;
  private ttlMs: number;

  constructor(source: NoticeSource, clock: Clock, ttlMs = 60_000) {{
    this.source = source;
    this.clock = clock;
    this.ttlMs = ttlMs;
  }}

  private key(sellerId: string, productSlug: string): string {{
{key}
  }}

  async notice(sellerId: string, productSlug: string): Promise<string> {{
    const key = this.key(sellerId, productSlug);
    const hit = this.cache.get(key);
    if (hit && this.clock.now() - hit.at < this.ttlMs) return hit.text;
    const text = await this.source.get(sellerId, productSlug);
    this.cache.set(key, {{ text, at: this.clock.now() }});
    return text;
  }}

  invalidate(sellerId: string, productSlug: string): void {{
    this.cache.delete(this.key(sellerId, productSlug));
  }}
}}
"""
KEY_BUGGY = "    return productSlug;"
KEY_NAIVE = "    return `${sellerId}:${productSlug}`;"
KEY_FIXED = "    // Both parts, unambiguous: a ':' inside an ID can't make two sellers collide.\n    return JSON.stringify([sellerId, productSlug]);"
NOTICE_T = (("공지는 캐시에서 읽는다", "공지를 고치면 다시 읽는다"), ("Notices are read from the cache", "Editing a notice re-reads it"))
NOTICE_TEST_HEAD = """
const source = (notices: Record<string, string>) => {
  const s = { reads: 0, async get(seller: string, slug: string) { s.reads += 1; return notices[seller + '/' + slug] ?? ''; }, notices };
  return s;
};
const clock = () => { let t = 0; return { now: () => t, advance: (ms: number) => { t += ms; } }; };
"""
NOTICE_TEST = """
test('{a}', async () => {{
  const src = source({{ 'moon/tea-set': '3/5까지 배송 지연' }});
  const cache = new NoticeCache(src, clock());
  await cache.notice('moon', 'tea-set');
  assert.equal(await cache.notice('moon', 'tea-set'), '3/5까지 배송 지연');
  assert.equal(src.reads, 1);
}});

test('{b}', async () => {{
  const src = source({{ 'moon/tea-set': 'old' }});
  const cache = new NoticeCache(src, clock());
  await cache.notice('moon', 'tea-set');
  src.notices['moon/tea-set'] = 'new';
  cache.invalidate('moon', 'tea-set');
  assert.equal(await cache.notice('moon', 'tea-set'), 'new');
}});
"""
NOTICE_CI_T = (("[CI] 같은 상품 주소라도 판매자마다 자기 공지를 본다", "[CI] ID에 ':'가 있어도 두 판매자의 키가 겹치지 않는다", "[CI] 한 판매자의 공지를 지워도 다른 판매자 캐시는 남는다", "[CI] 판매자를 섞는 재현 테스트가 있다"),
               ("[CI] Each seller sees their own notice on the same product slug", "[CI] A ':' inside an ID can't make two sellers' keys collide", "[CI] Invalidating one seller keeps the other's cache", "[CI] A reproduction test that mixes sellers exists"))
NOTICE_CI = """
test('{a}', async () => {{
  const src = source({{ 'moon/tea-set': '휴가 중', 'sun/tea-set': '' }});
  const cache = new NoticeCache(src, clock());
  assert.equal(await cache.notice('moon', 'tea-set'), '휴가 중');
  assert.equal(await cache.notice('sun', 'tea-set'), '');
}});

test('{b}', async () => {{
  const src = source({{ 'a:b/c': 'first', 'a/b:c': 'second' }});
  const cache = new NoticeCache(src, clock());
  assert.equal(await cache.notice('a:b', 'c'), 'first');
  assert.equal(await cache.notice('a', 'b:c'), 'second');
}});

test('{c}', async () => {{
  const src = source({{ 'moon/tea-set': 'm', 'sun/tea-set': 's' }});
  const cache = new NoticeCache(src, clock());
  await cache.notice('moon', 'tea-set');
  await cache.notice('sun', 'tea-set');
  const before = src.reads;
  cache.invalidate('moon', 'tea-set');
  await cache.notice('sun', 'tea-set');
  assert.equal(src.reads, before);
}});
"""

POLICY = ("""레거시 주문 내보내기 형식 (구 주문 시스템 → 새 주문 저장소)

[금액] '12,900원'처럼 쉼표와 '원'이 붙는다. 환불은 앞에 '-'. 정수 원으로 저장한다.
[전화번호] '010-1234-5678', '02-345-6789'처럼 하이픈이 있는 국내 번호. +82 국제 형식으로 저장한다.
[주문 시각] 'YYYY-MM-DD HH:mm'. 시간대 표기가 없지만 모두 한국 시간(UTC+9)이다.
            새 저장소는 UTC ISO 문자열로 저장한다. 예) '2024-03-01 00:30' → '2024-02-29T15:30:00.000Z'

[검증] 변환기마다 이 문서의 예시로 쓴 테스트를 둔다. 구현과 같은 사람이(또는 같은 도구가) 쓴 테스트만으로는
       부족하다: 같은 가정을 공유하면 둘 다 초록이 된다.
""", """Legacy order export format (old order system → new order store)

[Amount] Comes with commas and '원', e.g. '12,900원'. Refunds start with '-'. Store integer won.
[Phone] Domestic numbers with hyphens, e.g. '010-1234-5678', '02-345-6789'. Store +82 international format.
[Order time] 'YYYY-MM-DD HH:mm'. No zone marker, but every time is Korean time (UTC+9).
             The new store keeps UTC ISO strings. e.g. '2024-03-01 00:30' → '2024-02-29T15:30:00.000Z'

[Verification] Each converter keeps a test written from this document's examples. Tests written by
               the same person (or the same tool) as the code aren't enough: sharing an assumption turns both green.
""")

TENANCY = ("""판매자 데이터 분리

1. 판매자가 쓴 글(공지, 답변, 메모)은 그 판매자의 상품에만 보인다.
2. 캐시·검색·로그의 키에는 판매자 ID가 들어간다. 상품 주소(slug)는 판매자마다 겹칠 수 있다.
3. 키를 이어 붙일 때는 구분자가 ID 안에 들어가도 겹치지 않게 만든다. (예: JSON 배열)
4. 다른 판매자의 내용이 보였다는 신고는 보안 사고로 다룬다: 재현 → 최소 수정 → 노출 범위 조사 순서.
""", """Seller data separation

1. Anything a seller writes (notices, answers, memos) shows only on that seller's products.
2. Cache, search and log keys include the seller ID. Product slugs can repeat across sellers.
3. When joining key parts, make sure a separator inside an ID can't make two keys equal. (e.g. a JSON array)
4. A report of another seller's content showing up is a security incident: reproduce → minimal fix → scope of exposure.
""")


def write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="\n")


ROLLOUT_TEST = """import test from 'node:test';
import assert from 'node:assert/strict';
import {{ readFileSync }} from 'node:fs';

const config = JSON.parse(readFileSync(new URL('../config/notice_rollout.json', import.meta.url), 'utf8'));

test({name}, () => {{
  assert.ok(Array.isArray(config.enabledSellers) && config.enabledSellers.length > 0);
  assert.ok(['hana', 'mina'].includes(config.observer));
  assert.equal(config.rollbackOn, 'notice_mismatch');
}});
"""
ROLLOUT_CI = """import test from 'node:test';
import assert from 'node:assert/strict';
import {{ readFileSync }} from 'node:fs';

const config = JSON.parse(readFileSync(new URL('../config/notice_rollout.json', import.meta.url), 'utf8'));

test({name}, () => {{
  assert.deepEqual(Object.keys(config).sort(), ['enabledSellers', 'observer', 'rollbackOn']);
  assert.deepEqual(config.enabledSellers, ['sunrise']);
  assert.ok(['hana', 'mina'].includes(config.observer));
  assert.equal(config.rollbackOn, 'notice_mismatch');
}});
"""
RESTORATION = {
    "ko": """
### 제한 재개 · SEC-016
어제의 키 수정은 유지한다. 해오름만 첫 화면 대조에 참가하며 다른 판매자의 공지는 대기 상태를 유지한다.
config/notice_rollout.json의 enabledSellers에 해오름 식별자 sunrise만 담는다.
observer는 Docs에서 정한 담당(hana 또는 mina)이다. rollbackOn은 notice_mismatch다.
이번 PR은 설정 파일만 변경한다. 전체 확대와 가격 캐시 공통 계약은 별도 이슈에서 검증한다.
""",
    "en": """
### Staged restoration · SEC-016
Keep yesterday's key fix. Sunrise is the only shop in the first page check. Notices for other sellers remain paused.
In config/notice_rollout.json, enabledSellers contains only the Sunrise ID, sunrise.
Set observer to the owner selected in Docs (hana or mina). Use notice_mismatch for rollbackOn.
Change only the config file in this PR. Verify expansion and the shared price-cache contract in a separate issue.
""",
}


def files(lang):
    base = ROOT / "content" / "commerce-api" / lang / "c08"
    ci2 = ROOT / "content" / "ci" / lang / "c08_02"
    ci3 = ROOT / "content" / "ci" / lang / "c08_03"
    ci5 = ROOT / "content" / "ci" / lang / "c08_05"
    th = TEST_HEAD
    a, p, tm, nt = names(AMOUNT_T, lang), names(PHONE_T, lang), names(TIME_T, lang), names(NOTICE_T, lang)
    tci, nci = names(TIME_CI_T, lang), names(NOTICE_CI_T, lang)
    nhead = pick(NOTICE_HEAD, lang)
    return {
        base / "amount.ts": AMOUNT.format(head=pick(AMOUNT_HEAD, lang)),
        base / "amount.test.ts": th.format(names="parseAmount", path="legacy/amount.ts") + AMOUNT_TEST.format(a=a[0], b=a[1]),
        base / "phone.ts": PHONE.format(head=pick(PHONE_HEAD, lang)),
        base / "phone.test.ts": th.format(names="normalizePhone", path="legacy/phone.ts") + PHONE_TEST.format(a=p[0], b=p[1]),
        base / "order_time_ai.ts": TIME_AI.format(head=pick(TIME_HEAD, lang)),
        base / "order_time_fixed.ts": TIME_FIXED.format(head=pick(TIME_HEAD, lang)),
        base / "order_time.test.ts": th.format(names="legacyTimeToIso", path="legacy/order_time.ts") + TIME_TEST.format(a=tm[0], b=tm[1]),
        ci2 / "ci_order_time.test.ts": th.format(names="legacyTimeToIso", path="legacy/order_time.ts") + FS_HEAD
            + TIME_CI.format(a=tci[0], b=tci[1])
            + CONTRACT_CHECK.format(name=tci[2], own="'legacy_order_time.test.ts'", symbol="legacyTimeToIso"),
        base / "notice_cache.ts": NOTICE.format(head=nhead, key=KEY_BUGGY),
        base / "notice_cache_naive.ts": NOTICE.format(head=nhead, key=KEY_NAIVE),
        base / "notice_cache_fixed.ts": NOTICE.format(head=nhead, key=KEY_FIXED),
        base / "notice_cache.test.ts": th.format(names="NoticeCache", path="sellers/notice_cache.ts") + NOTICE_TEST_HEAD + NOTICE_TEST.format(a=nt[0], b=nt[1]),
        ci3 / "ci_notice_cache.test.ts": th.format(names="NoticeCache", path="sellers/notice_cache.ts") + FS_HEAD + NOTICE_TEST_HEAD
            + NOTICE_CI.format(a=nci[0], b=nci[1], c=nci[2])
            + CONTRACT_CHECK.format(name=nci[3], own="'notice_cache.test.ts'", symbol="NoticeCache"),
        base / "legacy_export_policy.txt": pick(POLICY, lang),
        base / "tenancy_policy.txt": pick(TENANCY, lang).rstrip() + "\n" + RESTORATION[lang],
        base / "notice_rollout.test.ts": ROLLOUT_TEST.format(name=json.dumps(
            "재개 대상, 관찰 담당, 중단 조건이 정해졌다" if lang == "ko" else "the rollout has sellers, an observer, and a stop condition", ensure_ascii=False)),
        ci5 / "ci_notice_rollout.test.ts": ROLLOUT_CI.format(name=json.dumps(
            "[CI] 해오름 한 곳만 재개하고 불일치 시 멈춘다" if lang == "ko" else "[CI] only Sunrise resumes and a mismatch stops the rollout", ensure_ascii=False)),
    }


# A player's contract test (prevent) and reproduction test, used by the self check and the QA test.
CONTRACT = """import { test } from 'node:test';
import assert from 'node:assert/strict';
import { legacyTimeToIso } from '../src/legacy/order_time.ts';

test('contract: legacy times are Korean time', () => {
  assert.equal(legacyTimeToIso('2024-03-01 00:30'), '2024-02-29T15:30:00.000Z');
});
"""
REPRO = """import { test } from 'node:test';
import assert from 'node:assert/strict';
import { NoticeCache } from '../src/sellers/notice_cache.ts';

const clock = { now: () => 0 };
test('repro: another seller never sees my notice', async () => {
  const cache = new NoticeCache({ async get(seller: string) { return seller === 'moon' ? 'holiday' : ''; } }, clock);
  await cache.notice('moon', 'tea-set');
  assert.equal(await cache.notice('sun', 'tea-set'), '');
});
"""


def run_dir(d: Path, test: str) -> bool:
    return subprocess.run(["node", "--experimental-strip-types", "--test", "tests/" + test], cwd=d, capture_output=True).returncode == 0


def self_check(work: Path) -> bool:
    ok = True
    for lang in LANGS:
        base = ROOT / "content" / "commerce-api" / lang / "c08"
        ci2 = ROOT / "content" / "ci" / lang / "c08_02"
        ci3 = ROOT / "content" / "ci" / lang / "c08_03"
        d = work / lang / "conv"
        shutil.rmtree(d, ignore_errors=True)
        (d / "src" / "legacy").mkdir(parents=True)
        (d / "tests").mkdir()
        shutil.copy(base / "amount.ts", d / "src" / "legacy" / "amount.ts")
        shutil.copy(base / "phone.ts", d / "src" / "legacy" / "phone.ts")
        shutil.copy(base / "amount.test.ts", d / "tests" / "legacy_amount.test.ts")
        shutil.copy(base / "phone.test.ts", d / "tests" / "legacy_phone.test.ts")
        shutil.copy(base / "order_time.test.ts", d / "tests" / "legacy_order_time.test.ts")
        shutil.copy(ci2 / "ci_order_time.test.ts", d / "tests" / "ci_order_time.test.ts")
        checks = []
        for variant, want_pub, want_contract, want_ci in (("order_time_ai.ts", True, False, False), ("order_time_fixed.ts", False, True, None)):
            shutil.copy(base / variant, d / "src" / "legacy" / "order_time.ts")
            (d / "tests" / "contract.test.ts").unlink(missing_ok=True)
            checks.append((lang, variant, "ai tests", run_dir(d, "legacy_order_time.test.ts"), want_pub))
            write(d / "tests" / "contract.test.ts", CONTRACT)
            checks.append((lang, variant, "contract", run_dir(d, "contract.test.ts"), want_contract))
        # The AI's own second test (startsWith the same date) is wrong once fixed: the player must update it.
        checks.append((lang, "converters", "amount+phone", run_dir(d, "legacy_amount.test.ts") and run_dir(d, "legacy_phone.test.ts"), True))
        checks.append((lang, "order_time_fixed.ts", "ci with contract", run_dir(d, "ci_order_time.test.ts"), True))
        (d / "tests" / "contract.test.ts").unlink()
        checks.append((lang, "order_time_fixed.ts", "ci without contract", run_dir(d, "ci_order_time.test.ts"), False))
        n = work / lang / "notice"
        shutil.rmtree(n, ignore_errors=True)
        (n / "src" / "sellers").mkdir(parents=True)
        (n / "tests").mkdir()
        shutil.copy(base / "notice_cache.test.ts", n / "tests" / "notice_cache.test.ts")
        shutil.copy(ci3 / "ci_notice_cache.test.ts", n / "tests" / "ci_notice_cache.test.ts")
        write(n / "tests" / "repro.test.ts", REPRO)
        for variant, want in (("notice_cache.ts", (True, False, False)), ("notice_cache_naive.ts", (True, True, False)), ("notice_cache_fixed.ts", (True, True, True))):
            shutil.copy(base / variant, n / "src" / "sellers" / "notice_cache.ts")
            got = (run_dir(n, "notice_cache.test.ts"), run_dir(n, "repro.test.ts"), run_dir(n, "ci_notice_cache.test.ts"))
            checks.append((lang, variant, "public/repro/ci", got, want))
    for lang, variant, what, got, want in checks:
        print(lang, variant, what, got, "OK" if got == want else "MISMATCH want %s" % (want,))
        ok &= got == want
    return ok


def main():
    n = 0
    for lang in LANGS:
        for path, text in files(lang).items():
            write(path, text)
            n += 1
    print("wrote", n, "files")
    if len(sys.argv) > 1:
        print("ALL AS EXPECTED" if self_check(Path(sys.argv[1])) else "MISMATCH")


if __name__ == "__main__":
    main()
