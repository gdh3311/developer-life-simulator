"""Live identifier cleanup. Archived refunds keep their original contract."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "content"


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text.strip() + "\n", encoding="utf-8", newline="\n")


for lang in ("ko", "en"):
    def tr(ko, en):
        return ko if lang == "ko" else en

    base = ROOT / "commerce-api" / lang / "c12"
    write(base / "lookup.ts", "// " + tr(
        "실시간 조회에서는 orderId만 사용하세요. 없거나 비어 있으면 null. 과거 환불 계산은 그대로 둡니다.",
        "Live lookup must use only orderId. Missing or empty means null. Preserve historical refund calculations.") + """
export type Row = {orderId?: string; paymentId?: string};

export function lookup(row: Row): string | null {
  if (!row.orderId && row.paymentId) return row.paymentId; // LEGACY-17
  return row.orderId || null;
}
""")
    header = """import { test } from 'node:test';
import assert from 'node:assert/strict';
import { lookup } from '../src/refunds/lookup.ts';
"""
    write(base / "lookup.test.ts", header + """
test('%s', () => {
  assert.equal(lookup({orderId:'O17', paymentId:'P17'}), 'O17');
  assert.equal(lookup({paymentId:'P17'}), null);
});
""" % tr("주문 번호만 조회", "Look up by order ID only"))
    write(ROOT / "ci" / lang / "c12_02" / "ci_retire.test.ts", header + """
import { refundAmount } from '../src/refunds/refund.ts';
import { readFileSync } from 'node:fs';

test('[CI] %s', () => {
  for (const row of [{}, {orderId:'', paymentId:'P18'}, {paymentId:'O17'}])
    assert.equal(lookup(row), null);
  assert.equal(lookup({orderId:'0'}), '0');
});
test('[CI] %s', () => {
  assert.ok(readFileSync(new URL('./refund_characterization.test.ts', import.meta.url), 'utf8').includes('refundAmount'));
  assert.equal(refundAmount({total:12345, legacy:true}, 0.5), 6170);
  assert.equal(refundAmount({total:12345}, 0.5), 6173);
});
""" % (tr("빈 주문 번호는 null", "Empty order ID returns null"),
       tr("4장 특성 테스트와 과거 환불 보존", "Keep Chapter 4 characterization tests and archived refunds")))

