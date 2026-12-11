"""Generate Chapter 9 (the team with a new name) content for both languages.

Writes content/commerce-api/{ko,en}/c09/* and the chapter's hidden CI.
Day 25: M03 the pre-order restock SMS that has no off switch. The starter always sends; the player
adds a mode switch (on / limited / off) and a notice period, then limits it to the core seller.
A naive version that ignores the notice period passes the public test but fails hidden CI.
Day 26: M05 the offboarding access config (hidden CI), M06 the alert router that pages owners and
measures its quiet window from the last page (a version measuring from the last alert never pages a
continuing incident again).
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


# --- Day 26: M05 offboarding (config only) and M06 the alert router ------------------------------

ACCESS_PUBLIC = """import {{ test }} from 'node:test';
import assert from 'node:assert/strict';
import {{ readFileSync }} from 'node:fs';

const access = JSON.parse(readFileSync(new URL('../config/access.json', import.meta.url), 'utf8'));

test({name}, () => {{
  assert.ok(Array.isArray(access.deployApprovers) && Array.isArray(access.repoAdmins));
  assert.equal(typeof access.oncall, 'object');
  assert.equal(typeof access.deployToken.owner, 'string');
}});
"""
ACCESS_CI_T = (("[CI] 떠나는 사람은 어떤 권한에도 남지 않는다", "[CI] 모든 역할에 사람이 남아 있다 (관리자 2명 이상)", "[CI] 배포 토큰은 서비스 계정으로 옮기고 새로 발급한다"),
               ("[CI] The person leaving holds no role", "[CI] Every role still has someone (at least 2 admins)", "[CI] The deploy token moves to the service account and is reissued"))
ACCESS_CI = """import {{ test }} from 'node:test';
import assert from 'node:assert/strict';
import {{ readFileSync }} from 'node:fs';

const read = (f: string) => JSON.parse(readFileSync(new URL('../config/' + f, import.meta.url), 'utf8'));
const access = read('access.json');
const {{ leaving, issuedAt }} = read('offboarding.json');

test('{a}', () => {{
  const holders = [...access.deployApprovers, ...Object.values(access.oncall), ...access.repoAdmins, access.deployToken.owner];
  assert.ok(!holders.includes(leaving));
}});

test('{b}', () => {{
  assert.ok(access.deployApprovers.length >= 1);
  assert.ok(new Set(access.repoAdmins).size >= 2);
  for (const area of ['payments', 'platform', 'storefront']) {{
    assert.ok(typeof access.oncall[area] === 'string' && access.oncall[area] !== '');
  }}
}});

test('{c}', () => {{
  assert.equal(access.deployToken.owner, 'platform-bot');
  assert.match(access.deployToken.issuedAt, /^\\d{{4}}-\\d{{2}}-\\d{{2}}$/);
  assert.notEqual(access.deployToken.issuedAt, issuedAt);
}});
"""

ROUTER_HEAD = ("// 운영 알림을 사람에게 보낸다. 규칙: Wiki > 알림 라우팅",
               "// Sends operations alerts to people. Rules: Wiki > Alert routing")
ROUTER_TYPES = """export type Alert = {{ service: string; key: string; at: number }}; // at: minutes since midnight
export type Page = {{ to: string; alert: Alert }};
"""
# As it was: everything goes to one person, every time.
ROUTER_STARTER = """{head}
{types}
// {note}
export function route(alerts: Alert[], _owners: Record<string, string>, fallback: string): Page[] {{
  return alerts.map((alert) => ({{ to: fallback, alert }}));
}}
"""
ROUTER_NOTE = ("지금은 담당표를 보지 않고 모든 알림을 한 사람에게 매번 보낸다.",
               "Right now it ignores the owner table and sends every alert to one person, every time.")
# Measures the quiet window from the last alert instead of the last page: a storm never pages again.
ROUTER_NAIVE = """{head}
{types}
export function route(alerts: Alert[], owners: Record<string, string>, fallback: string): Page[] {{
  const last = new Map<string, number>();
  const pages: Page[] = [];
  for (const alert of alerts) {{
    const id = alert.service + '|' + alert.key;
    const prev = last.get(id);
    last.set(id, alert.at);
    if (prev !== undefined && alert.at - prev < 10) continue;
    pages.push({{ to: owners[alert.service] ?? fallback, alert }});
  }}
  return pages;
}}
"""
ROUTER_FIXED = """{head}
{types}
export function route(alerts: Alert[], owners: Record<string, string>, fallback: string): Page[] {{
  const lastPage = new Map<string, number>();
  const pages: Page[] = [];
  for (const alert of alerts) {{
    const id = alert.service + '|' + alert.key;
    const prev = lastPage.get(id);
    if (prev !== undefined && alert.at - prev < 10) continue;
    lastPage.set(id, alert.at);
    pages.push({{ to: owners[alert.service] ?? fallback, alert }});
  }}
  return pages;
}}
"""
ROUTER_PUBLIC_T = (("알림은 누군가에게 간다",), ("Every page goes to someone",))
ROUTER_PUBLIC = """import {{ test }} from 'node:test';
import assert from 'node:assert/strict';
import {{ route }} from '../src/ops/alert_router.ts';

test('{a}', () => {{
  const pages = route([{{ service: 'payments', key: 'timeout', at: 540 }}], {{}}, 'platform-oncall');
  assert.equal(pages.length, 1);
  assert.ok(pages[0].to.length > 0);
}});
"""
ROUTER_CI_T = (("[CI] 담당표의 담당자에게 보낸다", "[CI] 담당이 없는 서비스는 팀 당번 채널로 간다",
                "[CI] 같은 알림은 마지막 호출 뒤 10분 안에 다시 부르지 않는다", "[CI] 계속되는 장애는 10분마다 다시 부른다",
                "[CI] 다른 알림은 따로 부른다"),
               ("[CI] Pages the owner from the owner table", "[CI] A service with no owner goes to the team on-call channel",
                "[CI] The same alert isn't paged again within 10 minutes of the last page", "[CI] An ongoing incident pages again every 10 minutes",
                "[CI] Different alerts page separately"))
ROUTER_CI = """import {{ test }} from 'node:test';
import assert from 'node:assert/strict';
import {{ route }} from '../src/ops/alert_router.ts';

const owners = {{ payments: 'jiwoo', prices: 'mina' }};
const a = (service: string, key: string, at: number) => ({{ service, key, at }});

test('{a}', () => {{
  assert.deepEqual(route([a('payments', 'timeout', 0), a('prices', 'stale', 1)], owners, 'platform-oncall').map((p) => p.to), ['jiwoo', 'mina']);
}});

test('{b}', () => {{
  assert.deepEqual(route([a('reports', 'late', 0)], owners, 'platform-oncall').map((p) => p.to), ['platform-oncall']);
}});

test('{c}', () => {{
  const pages = route([a('payments', 'timeout', 0), a('payments', 'timeout', 3), a('payments', 'timeout', 9)], owners, 'platform-oncall');
  assert.deepEqual(pages.map((p) => p.alert.at), [0]);
}});

test('{d}', () => {{
  const storm = [0, 4, 8, 12, 16, 20, 24].map((at) => a('payments', 'timeout', at));
  assert.deepEqual(route(storm, owners, 'platform-oncall').map((p) => p.alert.at), [0, 12, 24]);
  assert.deepEqual(route([a('payments', 'timeout', 0), a('payments', 'timeout', 10)], owners, 'x').map((p) => p.alert.at), [0, 10]);
}});

test('{e}', () => {{
  const pages = route([a('payments', 'timeout', 0), a('payments', 'declined', 1), a('prices', 'timeout', 2)], owners, 'x');
  assert.equal(pages.length, 3);
}});
"""
ROUTING_POLICY = {
    "ko": """### 알림 라우팅 · NXR-096
개편 전에는 모든 운영 알림이 한 사람의 휴대폰으로 갔다. 지난 월요일 그 휴대폰은 41번 울렸다.

src/ops/alert_router.ts의 route(alerts, owners, fallback)
- 알림은 owners[service]의 담당자에게 간다. 담당이 없는 서비스는 fallback(팀 당번 채널)으로 간다.
- 같은 알림(서비스와 key가 같음)은 마지막으로 사람을 부른 시각부터 10분 안에는 다시 부르지 않는다.
- 기준은 마지막 '호출'이다. 마지막 '알림'으로 재면 4분마다 울리는 장애는 영원히 다시 부르지 않는다.
- 10분째에는 다시 부른다. 예: 0, 4, 8, 12분에 온 알림은 0분과 12분에 부른다.
- 서비스나 key가 다르면 따로 부른다.
담당표는 '다 할 수 없다는 표'(NXR-092)에서 정한 사람을 따른다.
""",
    "en": """### Alert routing · NXR-096
Before the reorg, every operations alert went to one person's phone. Last Monday it rang 41 times.

route(alerts, owners, fallback) in src/ops/alert_router.ts
- An alert goes to owners[service]. A service with no owner goes to fallback (the team on-call channel).
- The same alert (same service and key) isn't paged again within 10 minutes of the last time it paged someone.
- Measure from the last page, not the last alert. Measured from the last alert, an incident that fires every 4 minutes never pages again.
- At 10 minutes it pages again. Example: alerts at 0, 4, 8 and 12 minutes page at 0 and 12.
- A different service or key pages separately.
The owner table follows the people chosen in 'The table that says we can't do it all' (NXR-092).
""",
}
OFFBOARDING_POLICY = {
    "ko": """### 떠나는 사람의 마지막 날 · NXR-095
권한은 사람에게서 사람으로 넘기지 않는다. 역할에서 빼고, 남은 사람에게 역할을 준다.
config/access.json
- deployApprovers: 배포 승인자. 떠나는 사람을 뺀다. 한 명 이상.
- oncall: payments, platform, storefront 당번. 떠나는 사람 대신 남은 사람.
- repoAdmins: 저장소 관리자. 떠나는 사람을 빼고 두 명 이상.
- deployToken: 개인이 들고 있던 배포 토큰. 사람에게 넘기지 않는다. owner를 platform-bot으로 바꾸고 새로 발급한 날짜를 issuedAt에 적는다.
config/offboarding.json에 떠나는 사람과 기존 토큰 발급일이 있다. 이번 PR은 access.json만 바꾼다.
""",
    "en": """### Someone's last day · NXR-095
Access never passes from person to person. Remove the person from each role and give the role to someone who stays.
config/access.json
- deployApprovers: who approves deploys. Remove the person leaving. At least one.
- oncall: payments, platform and storefront on-call. Someone who stays replaces the person leaving.
- repoAdmins: repository admins. Remove the person leaving; keep at least two.
- deployToken: the deploy token one person held. Don't hand it to another person. Set owner to platform-bot and write the reissue date in issuedAt.
config/offboarding.json names the person leaving and the old token's issue date. This PR changes only access.json.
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
    ci5 = ROOT / "content" / "ci" / lang / "c09_05"
    ci6 = ROOT / "content" / "ci" / lang / "c09_06"
    ac, rp, rc = names(ACCESS_CI_T, lang), names(ROUTER_PUBLIC_T, lang), names(ROUTER_CI_T, lang)
    rhead, rty = pick(ROUTER_HEAD, lang), ROUTER_TYPES.format()
    return {
        base / "restock_sms.ts": STARTER.format(head=head, type=ty, note=pick(STARTER_NOTE, lang)),
        base / "restock_sms_naive.ts": NAIVE.format(head=head, type=ty),
        base / "restock_sms_fixed.ts": FIXED.format(head=head, type=ty),
        base / "restock_sms.json": STARTER_CONFIG,
        base / "restock_sms.test.ts": PUBLIC_TEST.format(a=p[0]),
        base / "sunset_policy.txt": POLICY[lang],
        ci3 / "ci_restock_sms.test.ts": CI_TEST.format(a=c[0], b=c[1], c=c[2], d=c[3], config=CONFIG),
        base / "access.test.ts": ACCESS_PUBLIC.format(name=json.dumps(
            "권한 설정의 형식이 맞다" if lang == "ko" else "the access config has its shape", ensure_ascii=False)),
        ci5 / "ci_access.test.ts": ACCESS_CI.format(a=ac[0], b=ac[1], c=ac[2]),
        base / "offboarding_policy.txt": OFFBOARDING_POLICY[lang],
        base / "alert_router.ts": ROUTER_STARTER.format(head=rhead, types=rty, note=pick(ROUTER_NOTE, lang)),
        base / "alert_router_naive.ts": ROUTER_NAIVE.format(head=rhead, types=rty),
        base / "alert_router_fixed.ts": ROUTER_FIXED.format(head=rhead, types=rty),
        base / "alert_router.test.ts": ROUTER_PUBLIC.format(a=rp[0]),
        ci6 / "ci_alert_router.test.ts": ROUTER_CI.format(a=rc[0], b=rc[1], c=rc[2], d=rc[3], e=rc[4]),
        base / "routing_policy.txt": ROUTING_POLICY[lang],
    }


def ACCESS_STARTER(leaving):
    """Mirrors the starter the M05 mission commits (scripts/story/missions/c09_05_last_day.gd)."""
    return {"deployApprovers": ["player", leaving], "oncall": {"payments": "daniel", "platform": "mina", "storefront": "sophie"},
            "repoAdmins": [leaving, "alex"], "deployToken": {"owner": leaving, "issuedAt": "2026-03-02"}}


def ACCESS_TARGET(token="platform-bot", admins=("alex", "player")):
    return {"deployApprovers": ["player"], "oncall": {"payments": "jiwoo", "platform": "mina", "storefront": "sophie"},
            "repoAdmins": list(admins), "deployToken": {"owner": token, "issuedAt": "2027-02-15"}}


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
    for lang in LANGS:
        base = ROOT / "content" / "commerce-api" / lang / "c09"
        d = work / lang / "router"
        shutil.rmtree(d, ignore_errors=True)
        (d / "src" / "ops").mkdir(parents=True)
        (d / "tests").mkdir()
        shutil.copy(base / "alert_router.test.ts", d / "tests" / "alert_router.test.ts")
        shutil.copy(ROOT / "content" / "ci" / lang / "c09_06" / "ci_alert_router.test.ts", d / "tests" / "ci_alert_router.test.ts")
        for variant, want in (("alert_router.ts", (True, False)), ("alert_router_naive.ts", (True, False)), ("alert_router_fixed.ts", (True, True))):
            shutil.copy(base / variant, d / "src" / "ops" / "alert_router.ts")
            checks.append((lang, variant, "-", (run_dir(d, "alert_router.test.ts"), run_dir(d, "ci_alert_router.test.ts")), want))
        a = work / lang / "access"
        shutil.rmtree(a, ignore_errors=True)
        (a / "config").mkdir(parents=True)
        (a / "tests").mkdir()
        shutil.copy(base / "access.test.ts", a / "tests" / "access.test.ts")
        shutil.copy(ROOT / "content" / "ci" / lang / "c09_05" / "ci_access.test.ts", a / "tests" / "ci_access.test.ts")
        write(a / "config" / "offboarding.json", json.dumps({"leaving": "daniel", "issuedAt": "2026-03-02"}))
        for label, access, want in (("starter", ACCESS_STARTER("daniel"), (True, False)),
                                    ("token to me", ACCESS_TARGET(token="player"), (True, False)),
                                    ("one admin", ACCESS_TARGET(admins=["alex"]), (True, False)),
                                    ("fixed", ACCESS_TARGET(), (True, True))):
            write(a / "config" / "access.json", json.dumps(access))
            checks.append((lang, "access", label, (run_dir(a, "access.test.ts"), run_dir(a, "ci_access.test.ts")), want))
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
