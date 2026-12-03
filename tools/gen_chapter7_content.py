"""Generate Chapter 7 (someone's first PR) content for both languages.

Writes content/commerce-api/{ko,en}/c07/* and hidden CI under content/ci/{ko,en}/c07_03/.
Day 19: M01 Jiwoo's setup doc (three broken lines + one step she wants to drop) and M03 the
screen-state mapping that must never show an unknown API status as a failure.
Run with a scratch directory as the second argument to check every variant with node.
"""
from pathlib import Path
import subprocess
import shutil
import sys

ROOT = Path(__file__).resolve().parent.parent
LANGS = ("ko", "en")


def pick(v, lang):
    return v[0] if lang == "ko" else v[1]


# --- M01 setup.md ----------------------------------------------------------------------------
# Broken lines: Node 18 (the tests need 22+ for --experimental-strip-types), `npm run test:all`
# (the script is `npm test`), and "commit straight to main" (the Wiki says work on a branch).
# The hook step is the one Jiwoo says she didn't need: it runs the tests before each commit.

SETUP = ("""# 개발 환경 준비 (신규 입사자용)

1. Node.js 18을 설치합니다.
2. 저장소를 받습니다: `git clone git@code.nexora.test:commerce/commerce-api.git`
3. 작성자 정보를 설정합니다: `git config user.name "이름"`, `git config user.email "me@nexora.dev"`
4. 테스트를 실행합니다: `npm run test:all`
5. 커밋 전 훅을 설치합니다: `git config core.hooksPath .githooks` (커밋할 때마다 테스트를 먼저 돌립니다)
6. 작업은 main에서 바로 커밋하고 push합니다.

막히면 #commerce 채널에 물어보세요.
""", """# Development setup (for new hires)

1. Install Node.js 18.
2. Clone the repository: `git clone git@code.nexora.test:commerce/commerce-api.git`
3. Set your author info: `git config user.name "Name"`, `git config user.email "me@nexora.dev"`
4. Run the tests: `npm run test:all`
5. Install the pre-commit hook: `git config core.hooksPath .githooks` (runs the tests before every commit)
6. Commit and push your work directly on main.

Stuck? Ask in #commerce.
""")

SETUP_FIXED = ("""# 개발 환경 준비 (신규 입사자용)

1. Node.js 22 이상을 설치합니다. (테스트가 `--experimental-strip-types`를 씁니다)
2. 저장소를 받습니다: `git clone git@code.nexora.test:commerce/commerce-api.git`
3. 작성자 정보를 설정합니다: `git config user.name "이름"`, `git config user.email "me@nexora.dev"`
4. 테스트를 실행합니다: `npm test`
5. 커밋 전 훅을 설치합니다: `git config core.hooksPath .githooks` (커밋할 때마다 테스트를 먼저 돌립니다)
6. 작업 브랜치를 만들어 커밋합니다: `git switch -c 내-작업` → push → PR

막히면 #commerce 채널에 물어보세요.
""", """# Development setup (for new hires)

1. Install Node.js 22 or newer. (The tests use `--experimental-strip-types`.)
2. Clone the repository: `git clone git@code.nexora.test:commerce/commerce-api.git`
3. Set your author info: `git config user.name "Name"`, `git config user.email "me@nexora.dev"`
4. Run the tests: `npm test`
5. Install the pre-commit hook: `git config core.hooksPath .githooks` (runs the tests before every commit)
6. Work on a branch: `git switch -c my-change` → push → PR

Stuck? Ask in #commerce.
""")

# --- M03 screen states --------------------------------------------------------------------------

STATUS_HEAD = ("""// 주문 화면 상태. 설계: Sophie (Wiki > 화면 상태 > 주문 확인)
// 화면은 세 가지만 보여 준다: pending(확인 중) · confirmed(주문 완료) · unknown(확인이 늦어짐, 다시 확인 버튼)
// 규칙: 결제가 실패했는지 모르는 상태를 실패로 보여 주지 않는다. 모르면 unknown.""",
               """// Order screen state. Design: Sophie (Wiki > Screen states > Order confirmation)
// The screen shows three states only: pending (checking) · confirmed (order placed) · unknown (taking longer, retry button)
// Rule: never show a state we don't know as a failure. If we don't know, it's unknown.""")

STATUS_BUGGY = """{head}
export type ScreenState = 'pending' | 'confirmed' | 'unknown' | 'failed';

export function screenState(apiStatus: string | undefined): ScreenState {{
  switch (apiStatus) {{
    case 'created':
    case 'payment_pending':
      return 'pending';
    case 'paid':
      return 'confirmed';
    default:
      return 'failed';
  }}
}}
"""

STATUS_FIXED = """{head}
export type ScreenState = 'pending' | 'confirmed' | 'unknown';

export function screenState(apiStatus: string | undefined): ScreenState {{
  switch (apiStatus) {{
    case 'created':
    case 'payment_pending':
      return 'pending';
    case 'paid':
    case 'shipped':
      return 'confirmed';
    default:
      return 'unknown';
  }}
}}
"""

# The AI draft fixes 'shipped' but keeps the user waiting forever on anything it doesn't know.
STATUS_AI = """{head}
// {ai}
export type ScreenState = 'pending' | 'confirmed' | 'unknown';

export function screenState(apiStatus: string | undefined): ScreenState {{
  if (apiStatus === 'paid' || apiStatus === 'shipped') return 'confirmed';
  return 'pending';
}}
"""
STATUS_AI_NOTE = ("AICode: 알 수 없는 상태는 결제 대기로 보았습니다.", "AICode: unrecognized statuses are treated as still pending.")

TEST_HEAD = "import { test } from 'node:test';\nimport assert from 'node:assert/strict';\nimport { screenState } from '../src/orders/screen_state.ts';\n"

STATUS_T = {
    "pending": ("주문 직후와 결제 대기는 확인 중", "Just created and awaiting payment show as checking"),
    "paid": ("결제 완료는 주문 완료", "Paid shows as placed"),
    "shipped": ("배송 시작도 주문 완료", "Shipped also shows as placed"),
}
CI_T = {
    "unknown": ("[CI] 모르는 상태(payment_timeout)는 unknown — 실패로 보이지 않는다", "[CI] An unrecognized status (payment_timeout) is unknown, never a failure"),
    "missing": ("[CI] 상태가 비어 있으면 unknown", "[CI] A missing status is unknown"),
    "never": ("[CI] 어떤 입력도 failed를 내지 않는다", "[CI] No input produces failed"),
}


def tests_public(lang):
    t = {k: pick(v, lang) for k, v in STATUS_T.items()}
    return TEST_HEAD + f"""
test('{t["pending"]}', () => {{
  assert.equal(screenState('created'), 'pending');
  assert.equal(screenState('payment_pending'), 'pending');
}});

test('{t["paid"]}', () => {{
  assert.equal(screenState('paid'), 'confirmed');
}});

test('{t["shipped"]}', () => {{
  assert.equal(screenState('shipped'), 'confirmed');
}});
"""


def tests_ci(lang):
    t = {k: pick(v, lang) for k, v in CI_T.items()}
    return TEST_HEAD + f"""
test('{t["unknown"]}', () => {{
  assert.equal(screenState('payment_timeout'), 'unknown');
}});

test('{t["missing"]}', () => {{
  assert.equal(screenState(undefined), 'unknown');
  assert.equal(screenState(''), 'unknown');
}});

test('{t["never"]}', () => {{
  for (const s of ['created', 'paid', 'shipped', 'refunded', 'payment_failed?', 'PAID', 'x']) {{
    assert.notEqual(screenState(s), 'failed');
  }}
}});
"""


# --- M06 the refund fix merged while I was away --------------------------------------------------
# Jiwoo and Mina fixed the whole-order refund (it rounded half a won up and refunded 1 won too much)
# but the per-line partial refund just below still rounds. That's the missing follow-up.

REFUND_HEAD = ("""// 환불 금액. 정책(위키 '환불'): 원 단위 미만은 버린다. 고객에게 결제한 것보다 많이 돌려주지 않는다.""",
               """// Refund amounts. Policy (Wiki 'Refunds'): drop fractions of a won. Never refund more than was paid.""")

REFUND_BEFORE = """{head}
export function refundTotal(paid: number, rate: number): number {{
  return Math.round(paid * rate);
}}

// Partial refund for one order line (quantity returned of quantity bought).
export function refundLine(linePaid: number, returned: number, bought: number): number {{
  return Math.round(linePaid * (returned / bought));
}}
"""

REFUND_AFTER = """{head}
export function refundTotal(paid: number, rate: number): number {{
  return Math.floor(paid * rate);
}}

// Partial refund for one order line (quantity returned of quantity bought).
export function refundLine(linePaid: number, returned: number, bought: number): number {{
  return Math.round(linePaid * (returned / bought));
}}
"""

REFUND_TEST = """import {{ test }} from 'node:test';
import assert from 'node:assert/strict';
import {{ refundTotal }} from '../src/orders/refund.ts';

test('{name}', () => {{
  assert.equal(refundTotal(9999, 0.5), 4999);
}});
"""
REFUND_TEST_NAME = ("할인 주문 전액 환불은 결제 금액을 넘지 않는다", "A discounted full refund never exceeds what was paid")


def write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="\n")


def files(lang):
    base = ROOT / "content" / "commerce-api" / lang / "c07"
    ci = ROOT / "content" / "ci" / lang / "c07_03"
    head = pick(STATUS_HEAD, lang)
    return {
        base / "setup.md": pick(SETUP, lang),
        base / "setup_fixed.md": pick(SETUP_FIXED, lang),
        base / "screen_state.ts": STATUS_BUGGY.format(head=head),
        base / "screen_state_fixed.ts": STATUS_FIXED.format(head=head),
        base / "screen_state_ai.ts": STATUS_AI.format(head=head, ai=pick(STATUS_AI_NOTE, lang)),
        base / "screen_state.test.ts": tests_public(lang),
        ci / "ci_screen_state.test.ts": tests_ci(lang),
        base / "refund_before.ts": REFUND_BEFORE.format(head=pick(REFUND_HEAD, lang)),
        base / "refund_after.ts": REFUND_AFTER.format(head=pick(REFUND_HEAD, lang)),
        base / "refund.test.ts": REFUND_TEST.format(name=pick(REFUND_TEST_NAME, lang)),
    }


def self_check(work: Path) -> bool:
    """buggy: public fails · ai: public passes, CI fails · fixed: both pass."""
    expect = {"screen_state.ts": (False, False), "screen_state_ai.ts": (True, False), "screen_state_fixed.ts": (True, True)}
    ok = True
    for lang in LANGS:
        base = ROOT / "content" / "commerce-api" / lang / "c07"
        ci = ROOT / "content" / "ci" / lang / "c07_03"
        for variant, (want_pub, want_ci) in expect.items():
            d = work / lang / variant.replace(".ts", "")
            shutil.rmtree(d, ignore_errors=True)
            (d / "src" / "orders").mkdir(parents=True)
            (d / "tests").mkdir()
            shutil.copy(base / variant, d / "src" / "orders" / "screen_state.ts")
            shutil.copy(base / "screen_state.test.ts", d / "tests" / "screen_state.test.ts")
            shutil.copy(ci / "ci_screen_state.test.ts", d / "tests" / "ci_screen_state.test.ts")
            run = lambda f: subprocess.run(["node", "--experimental-strip-types", "--test", "tests/" + f], cwd=d, capture_output=True).returncode == 0
            got = (run("screen_state.test.ts"), run("ci_screen_state.test.ts"))
            print(lang, variant, "public", got[0], "ci", got[1], "OK" if got == (want_pub, want_ci) else "MISMATCH")
            ok &= got == (want_pub, want_ci)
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
