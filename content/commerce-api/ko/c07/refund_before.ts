// 환불 금액. 정책(위키 '환불'): 원 단위 미만은 버린다. 고객에게 결제한 것보다 많이 돌려주지 않는다.
export function refundTotal(paid: number, rate: number): number {
  return Math.round(paid * rate);
}

// Partial refund for one order line (quantity returned of quantity bought).
export function refundLine(linePaid: number, returned: number, bought: number): number {
  return Math.round(linePaid * (returned / bought));
}
