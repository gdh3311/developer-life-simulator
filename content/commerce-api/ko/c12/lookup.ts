// 실시간 조회에서는 orderId만 사용하세요. 없거나 비어 있으면 null. 과거 환불 계산은 그대로 둡니다.
export type Row = {orderId?: string; paymentId?: string};

export function lookup(row: Row): string | null {
  if (!row.orderId && row.paymentId) return row.paymentId; // LEGACY-17
  return row.orderId || null;
}
