"""Generate Chapter 9 (the team with a new name) content for both languages.

Writes content/commerce-api/{ko,en}/c09/* and the chapter's hidden CI.
Day 25: M03 the pre-order restock SMS that has no off switch. The starter always sends; the player
adds a mode switch (on / limited / off) and a notice period, then limits it to the core seller.
A naive version that ignores the notice period passes the public test but fails hidden CI.
Run with a scratch directory as the second argument to check every variant with node.
"""
from pathlib import Path
import json
import subprocess
import shutil
import sys

ROOT = Path(__file__).resolve().parent.parent
LANGS = ("ko", "en")
CONFIG = "config/restock_sms.json"


def pick(v, lang):
    return v[0] if lang == "ko" else v[1]


def names(v, lang):
    """Test names go inside '...' literals: use typographic quotes."""
    return tuple(n.replace("'", "’") for n in pick(v, lang))


HEAD = ("// 예약 상품 입고 알림 문자. 규칙: Wiki > 기능 단계 종료",
        "// Pre-order restock text messages. Rules: Wiki > Sunsetting a feature")
TYPE = """export type RestockConfig = {{ mode: 'on' | 'limited' | 'off'; sellers: string[]; noticeDays: number }};
"""
# The feature as it shipped: there is no way to turn it off.
STARTER = """{head}
{type}
// {note}
export function shouldSend(_config: RestockConfig, _sellerId: string, _daysSinceNotice: number): boolean {{
  return true;
}}
"""
STARTER_NOTE = ("끄는 방법이 없다: 설정을 읽지 않고 모든 판매자에게 항상 보낸다.",
                "There is no off switch: it ignores the config and always sends to every seller.")
# Reads the mode and the seller list but forgets the notice period: it never actually ends.
NAIVE = """{head}
{type}
export function shouldSend(config: RestockConfig, sellerId: string, _daysSinceNotice: number): boolean {{
  if (config.mode === 'off') return false;
  if (config.mode === 'limited') return config.sellers.includes(sellerId);
  return true;
}}
"""
FIXED = """{head}
{type}
export function shouldSend(config: RestockConfig, sellerId: string, daysSinceNotice: number): boolean {{
  if (config.mode === 'off') return false;
  if (config.mode === 'limited') return config.sellers.includes(sellerId) && daysSinceNotice < config.noticeDays;
  return true;
}}
"""
STARTER_CONFIG = json.dumps({"mode": "on", "sellers": [], "noticeDays": 0}, indent=2) + "\n"
TARGET_CONFIG = json.dumps({"mode": "limited", "sellers": ["mosaic"], "noticeDays": 30}, indent=2) + "\n"

PUBLIC_T = (("켜져 있으면 모든 판매자에게 보낸다",), ("Sends to every seller while it is on",))
PUBLIC_TEST = """import {{ test }} from 'node:test';
import assert from 'node:assert/strict';
import {{ shouldSend }} from '../src/preorder/restock_sms.ts';

test('{a}', () => {{
  const config = {{ mode: 'on' as const, sellers: [], noticeDays: 0 }};
  assert.equal(shouldSend(config, 'moonlight', 0), true);
  assert.equal(shouldSend(config, 'mosaic', 45), true);
}});
"""
CI_T = (("[CI] off이면 아무에게도 보내지 않는다", "[CI] limited이면 목록의 판매자에게만 보낸다",
         "[CI] 공지 기간이 끝나는 날부터는 목록의 판매자에게도 보내지 않는다", "[CI] 설정: 핵심 판매자 한 곳, 예약 한 주기 이상 공지"),
        ("[CI] off sends to no one", "[CI] limited sends only to listed sellers",
         "[CI] from the day the notice period ends, listed sellers get nothing either", "[CI] config: one core seller, notice of at least one pre-order cycle"))
CI_TEST = """import {{ test }} from 'node:test';
import assert from 'node:assert/strict';
import {{ readFileSync }} from 'node:fs';
import {{ shouldSend }} from '../src/preorder/restock_sms.ts';

const limited = {{ mode: 'limited' as const, sellers: ['mosaic'], noticeDays: 30 }};

test('{a}', () => {{
  const off = {{ mode: 'off' as const, sellers: ['mosaic'], noticeDays: 30 }};
  assert.equal(shouldSend(off, 'mosaic', 0), false);
  assert.equal(shouldSend(off, 'moonlight', 0), false);
}});

test('{b}', () => {{
  assert.equal(shouldSend(limited, 'mosaic', 0), true);
  assert.equal(shouldSend(limited, 'moonlight', 0), false);
}});

test('{c}', () => {{
  assert.equal(shouldSend(limited, 'mosaic', 29), true);
  assert.equal(shouldSend(limited, 'mosaic', 30), false);
  assert.equal(shouldSend(limited, 'mosaic', 90), false);
}});

test('{d}', () => {{
  const config = JSON.parse(readFileSync(new URL('../{config}', import.meta.url), 'utf8'));
  assert.deepEqual(Object.keys(config).sort(), ['mode', 'noticeDays', 'sellers']);
  assert.equal(config.mode, 'limited');
  assert.deepEqual(config.sellers, ['mosaic']);
  assert.ok(Number.isInteger(config.noticeDays) && config.noticeDays >= 28);
}});
"""

POLICY = {
    "ko": """### 기능 단계 종료 · NXR-093
끄는 버튼이 없는 기능은 먼저 설정으로 끌 수 있게 만든다. 예약 상품 입고 알림 문자의 설정은 config/restock_sms.json이다.

mode
- on: 모든 판매자에게 보낸다(지금 동작).
- limited: sellers에 적힌 판매자에게만 보낸다. 공지한 날이 0일째다. noticeDays일째가 되는 날부터는 목록의 판매자에게도 보내지 않는다.
  예: noticeDays가 30이면 29일째까지 보내고 30일째부터 멈춘다.
- off: 아무에게도 보내지 않는다.

src/preorder/restock_sms.ts의 shouldSend(config, sellerId, daysSinceNotice)가 이 규칙을 따른다.
공지 기간은 예약 판매 한 주기(최대 4주)보다 짧을 수 없다. 대체 경로(입고 알림 메일)는 종료 공지와 같은 날 연다.
이번 PR은 이 기능의 코드, 설정, 테스트만 바꾼다.
""",
    "en": """### Sunsetting a feature · NXR-093
A feature with no off switch first gets a config that can turn it off. The pre-order restock text config is config/restock_sms.json.

mode
- on: send to every seller (today's behavior).
- limited: send only to sellers listed in sellers. The day of the notice is day 0. From day noticeDays on, listed sellers get nothing either.
  Example: with noticeDays 30, messages go out through day 29 and stop on day 30.
- off: send to no one.

shouldSend(config, sellerId, daysSinceNotice) in src/preorder/restock_sms.ts follows these rules.
The notice period can't be shorter than one pre-order cycle (up to 4 weeks). The alternative (restock email) opens the same day as the notice.
This PR changes only this feature's code, config, and tests.
""",
}


def write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="\n")


def files(lang):
    base = ROOT / "content" / "commerce-api" / lang / "c09"
    ci3 = ROOT / "content" / "ci" / lang / "c09_03"
    head, ty = pick(HEAD, lang), TYPE.format()
    p, c = names(PUBLIC_T, lang), names(CI_T, lang)
    return {
        base / "restock_sms.ts": STARTER.format(head=head, type=ty, note=pick(STARTER_NOTE, lang)),
        base / "restock_sms_naive.ts": NAIVE.format(head=head, type=ty),
        base / "restock_sms_fixed.ts": FIXED.format(head=head, type=ty),
        base / "restock_sms.json": STARTER_CONFIG,
        base / "restock_sms.test.ts": PUBLIC_TEST.format(a=p[0]),
        base / "sunset_policy.txt": POLICY[lang],
        ci3 / "ci_restock_sms.test.ts": CI_TEST.format(a=c[0], b=c[1], c=c[2], d=c[3], config=CONFIG),
    }


def run_dir(d: Path, test: str) -> bool:
    return subprocess.run(["node", "--experimental-strip-types", "--test", "tests/" + test], cwd=d, capture_output=True).returncode == 0


def self_check(work: Path) -> bool:
    checks = []
    for lang in LANGS:
        base = ROOT / "content" / "commerce-api" / lang / "c09"
        ci3 = ROOT / "content" / "ci" / lang / "c09_03"
        d = work / lang / "restock"
        shutil.rmtree(d, ignore_errors=True)
        (d / "src" / "preorder").mkdir(parents=True)
        (d / "tests").mkdir()
        (d / "config").mkdir()
        shutil.copy(base / "restock_sms.test.ts", d / "tests" / "restock_sms.test.ts")
        shutil.copy(ci3 / "ci_restock_sms.test.ts", d / "tests" / "ci_restock_sms.test.ts")
        for variant, config, want in (("restock_sms.ts", STARTER_CONFIG, (True, False)),
                                      ("restock_sms_naive.ts", TARGET_CONFIG, (True, False)),
                                      ("restock_sms_fixed.ts", STARTER_CONFIG, (True, False)),
                                      ("restock_sms_fixed.ts", TARGET_CONFIG.replace("30", "14"), (True, False)),
                                      ("restock_sms_fixed.ts", TARGET_CONFIG, (True, True))):
            shutil.copy(base / variant, d / "src" / "preorder" / "restock_sms.ts")
            write(d / CONFIG, config)
            got = (run_dir(d, "restock_sms.test.ts"), run_dir(d, "ci_restock_sms.test.ts"))
            checks.append((lang, variant, config.replace("\n", "").replace(" ", ""), got, want))
    ok = True
    for lang, variant, config, got, want in checks:
        print(lang, variant, config, "public/ci", got, "OK" if got == want else "MISMATCH want %s" % (want,))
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
