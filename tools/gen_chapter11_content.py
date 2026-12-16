"""Bilingual ATLAS starter, public examples, private CI and live replay."""
from pathlib import Path

root = Path(__file__).resolve().parents[1] / "content"


def write(path, body):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(body.strip() + "\n", encoding="utf-8", newline="\n")


for lang in ("ko", "en"):
    def tr(ko, en):
        return ko if lang == "ko" else en

    base = root / "commerce-api" / lang / "c11"
    write(base / "atlas.ts", """import { replay, type Entry } from './replay.ts';

type Delivery = Entry & { shopId: string; requestKey: string; orderId: string };
""" + tr("""// LEGACY-17은 O17의 옛 번호입니다. 별칭을 먼저 바꾸세요.
// 판매자, 원주문, 공백을 뺀 요청 키(trim)가 같으면 한 사건입니다.
// 세 값의 경계를 보존한 eventId로 바꾼 새 배열을 10장 replay에 전달하세요.""",
"""// LEGACY-17 is an alias of O17. Resolve it first.
// Same shop, canonical order and trimmed request key mean one event.
// Replace eventId with a boundary-safe triple. Pass a fresh array to Chapter 10 replay.""") + """
export function reconcile(rows: Delivery[]) {
  return replay(rows);
}
""")
    head = """import { test } from 'node:test';
import assert from 'node:assert/strict';
import { reconcile } from '../src/mosaic/atlas.ts';

const first = {shopId:'M17',orderId:'O17',requestKey:'buy-17',eventId:'a',kind:'paid' as const,
  happenedAt:'2026-04-01T01:00Z', receivedAt:'2026-04-01T01:01Z'};
const late = {...first, eventId:'b',orderId:'LEGACY-17',receivedAt:'2026-06-05T01:15Z'};
"""
    write(base / "atlas.test.ts", head + """
test('%s', () => {
  assert.equal(reconcile([first, late]).count, 1);
  assert.equal(reconcile([first, {...late, requestKey:'other'}]).count, 2);
});
""" % tr("별칭 재시도와 별도 요청", "Alias retry and separate request"))
    write(root / "ci" / lang / "c11_03" / "ci_atlas.test.ts", head + """
test('[CI] %s', () => {
  assert.equal(reconcile([first, {...late,requestKey:' buy-17 '}]).count, 1);
  for (const change of [{shopId:'M18'}, {orderId:'O18'}])
    assert.equal(reconcile([first, {...late, ...change}]).count, 2);
  assert.equal(reconcile([{...first,shopId:'A:B',orderId:'C'}, {...late,shopId:'A',orderId:'B:C'}]).count,2);
});
""" % tr("공백과 판매자·주문 경계", "Whitespace, shop and order boundaries"))
    # Run the same scenario before merge and at the console, on the PR head.
    live = head + """
test('[CI] %s', () => {
  const refund = {...first, eventId:'c', requestKey:'refund-17', kind:'refunded' as const,
    happenedAt:'2026-04-01T01:10Z', receivedAt:'2026-04-01T01:11Z'};
  const result = reconcile([Object.freeze(late), refund, first]);
  assert.equal(result.state, 'refunded');
  assert.equal(result.count, 2);
  assert.equal(result.lastReceived, Date.parse(late.receivedAt));
  console.log('ATLAS_RESULT=' + JSON.stringify(result));
});
""" % tr("늦은 결제 재시도 뒤에도 환불 유지", "Late payment retry preserves refund")
    write(root / "ci" / lang / "c11_03" / "ci_live.test.ts", live)

# A correct Chapter 10 replay, committed by M03 only if main has none (e.g. an old save).
REPLAY = """// One order. Keep first receipt per eventId. Compare happenedAt in UTC, paid first on ties. Refund requires payment and is final. Last receipt includes retries.
export type Entry = { eventId: string; kind: 'paid' | 'refunded'; happenedAt: string; receivedAt: string };
export function replay(events: Entry[]) {
  const unique = new Map<string, Entry>();
  let lastReceived = 0;
  for (const e of events.slice().sort((a, b) => Date.parse(a.receivedAt) - Date.parse(b.receivedAt))) {
    lastReceived = Math.max(lastReceived, Date.parse(e.receivedAt));
    if (!unique.has(e.eventId)) unique.set(e.eventId, e);
  }
  let state: 'pending' | 'paid' | 'refunded' = 'pending';
  const ordered = [...unique.values()].sort((a, b) => Date.parse(a.happenedAt) - Date.parse(b.happenedAt) || (a.kind === b.kind ? 0 : a.kind === 'paid' ? -1 : 1));
  for (const e of ordered) {
    if (state === 'pending' && e.kind === 'paid') state = 'paid';
    else if (state === 'paid' && e.kind === 'refunded') state = 'refunded';
  }
  return { state, count: unique.size, lastReceived };
}
"""
for lang in ("ko", "en"):
    write(root / "commerce-api" / lang / "c11" / "replay_reference.ts", REPLAY)
