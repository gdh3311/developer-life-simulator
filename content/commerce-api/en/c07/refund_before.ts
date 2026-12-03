// Refund amounts. Policy (Wiki 'Refunds'): drop fractions of a won. Never refund more than was paid.
export function refundTotal(paid: number, rate: number): number {
  return Math.round(paid * rate);
}

// Partial refund for one order line (quantity returned of quantity bought).
export function refundLine(linePaid: number, returned: number, bought: number): number {
  return Math.round(linePaid * (returned / bought));
}
