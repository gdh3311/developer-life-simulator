// Live lookup must use only orderId. Missing or empty means null. Preserve historical refund calculations.
export type Row = {orderId?: string; paymentId?: string};

export function lookup(row: Row): string | null {
  if (!row.orderId && row.paymentId) return row.paymentId; // LEGACY-17
  return row.orderId || null;
}
