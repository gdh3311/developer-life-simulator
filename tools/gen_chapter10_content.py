"""Generate Mosaic Market starter files and independent hidden CI in both repository languages."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "content"


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text.strip() + "\n", encoding="utf-8", newline="\n")


for lang in ("ko", "en"):
    def tr(ko, en):
        return ko if lang == "ko" else en

    base = ROOT / "commerce-api" / lang / "c10"

    def tests(step, name, imports, public, hidden):
        head = """import { test } from 'node:test';
import assert from 'node:assert/strict';
import { %s } from '../src/mosaic/%s.ts';

""" % (imports, name)
        write(base / (name + ".test.ts"), head + public)
        write(ROOT / "ci" / lang / ("c10_0%d" % step) / ("ci_" + name + ".test.ts"), head + hidden)

    write(base / "money.ts", "// " + tr(
        "음수 환불 포함. 통화별 소수 자릿수는 USD 2, KRW와 JPY 0. 문자열을 나눠 정수로 변환한 뒤 더하세요.",
        "Includes negative refunds. USD has 2 decimal places, KRW and JPY have 0. Split decimal strings into integers before adding.") + """
export type Currency = 'KRW' | 'USD' | 'JPY';
export type Money = { currency: Currency; minor: number };

// "1.2" USD -> 120, "-0.01" USD -> -1
export function total(currency: Currency, amounts: string[]): Money {
  const sum = amounts.reduce((a, b) => a + Number(b), 0);
  return { currency, minor: sum * 100 };
}
""")
    tests(2, "money", "total", """test('%s', () => {
  assert.deepEqual(total('KRW', ['1200', '-250']), {currency:'KRW', minor:950});
  assert.deepEqual(total('USD', ['1.2', '0.05']), {currency:'USD', minor:125});
});
""" % tr("통화와 최소 단위", "Currency and minor units"),
          """test('[CI] %s', () => {
  assert.deepEqual(total('USD',['0.1','0.2']), {currency:'USD', minor:30});
  assert.equal(total('USD',['-0.01','-1.2','2']).minor,79);
  assert.equal(total('USD',['80000000000000.01','-80000000000000.00']).minor,1);
  assert.deepEqual(total('JPY',['700','-5']), {currency:'JPY', minor:695});
  assert.equal(total('KRW',[]).minor,0);
});
""" % tr("부동소수점 오차와 엔화 환불", "Floating point drift and yen refunds"))

    write(base / "replay.ts", "// " + tr(
        "주문 하나. eventId 중복은 최초 수신만 적용. happenedAt을 UTC로 비교하고 같은 순간은 paid 먼저. 환불은 결제 후에만 가능하며 최종 상태입니다. 마지막 수신은 중복 포함.",
        "One order. Keep first receipt per eventId. Compare happenedAt in UTC, paid first on ties. Refund requires payment and is final. Last receipt includes retries.") + """
export type Entry = { eventId: string; kind: 'paid' | 'refunded'; happenedAt: string; receivedAt: string };
export function replay(events: Entry[]) {
  return { state: events.at(-1)?.kind ?? 'pending', count: events.length, lastReceived: 0 };
}
""")
    event = """const paid = {eventId:'A', kind:'paid' as const, happenedAt:'2027-04-02T00:10:00+09:00', receivedAt:'2027-04-01T16:03:00Z'};
const refund = {eventId:'B', kind:'refunded' as const, happenedAt:'2027-04-01T08:20:00-07:00', receivedAt:'2027-04-01T16:01:00Z'};
"""
    tests(3, "replay", "replay", event + """test('%s', () => {
  assert.deepEqual(replay([refund, paid]), {state:'refunded', count:2, lastReceived:Date.parse(paid.receivedAt)});
});
""" % tr("늦게 도착한 결제", "Late payment"), event + """test('[CI] %s', () => {
  const retry = {...paid, receivedAt:'2027-04-01T18:00:00Z'};
  assert.deepEqual(replay([retry, refund, paid]), {state:'refunded', count:2, lastReceived:Date.parse(retry.receivedAt)});
  assert.equal(replay([refund]).state, 'pending');
  assert.equal(replay([paid, {...refund, happenedAt:'2027-04-01T15:09:00Z'}]).state, 'paid');
  assert.equal(replay([refund, {...paid, happenedAt:refund.happenedAt}]).state, 'refunded');
  assert.equal(replay([refund, paid, {...retry,eventId:'C',happenedAt:retry.receivedAt}]).state,'refunded');
  assert.deepEqual(replay([]), {state:'pending', count:0, lastReceived:0});
});
""" % tr("중복·선행 환불·동시각·최종 상태", "Retries, early refunds, ties and terminal state"))

    write(base / "exchange.ts", "// " + tr(
        "지원은 orderId, status만 7일. 정산은 orderId, currency, minor만 30일. 만료일부터 null. 원본은 수정하지 않습니다.",
        "Support gets only orderId and status for 7 days. Settlement gets only orderId, currency and minor for 30 days. Return null from expiry. Leave input untouched.") + """
export type Row = { orderId:string; status:string; currency:string; minor:number; email:string; note:string };
export function exchange(row: Row, purpose: 'support' | 'settlement', ageDays: number) {
  return ageDays > 30 ? null : row;
}
""")
    row = """const row = {orderId:'M-17',status:'paid',currency:'JPY',minor:123,email:'demo@example.invalid',note:'private'};
"""
    tests(4, "exchange", "exchange", row + """test('%s', () => {
  assert.deepEqual(exchange(row,'support',0), {orderId:'M-17',status:'paid'});
  assert.equal(exchange(row,'settlement',30), null);
});
""" % tr("지원용 항목과 정산 만료", "Support fields and settlement expiry"), row + """test('[CI] %s', () => {
  const order = Object.freeze({...row, orderId:'M-18',minor:0,status:'refunded'});
  assert.deepEqual(exchange(order,'settlement',29), {orderId:'M-18',currency:'JPY',minor:0});
  assert.deepEqual(exchange(order,'support',6), {orderId:'M-18',status:'refunded'});
  assert.equal(exchange(order,'support',7),null);
  assert.equal(exchange(order,'settlement',31),null);
});
""" % tr("목적별 최소 항목과 삭제 경계", "Minimum fields per purpose and expiry boundaries"))

