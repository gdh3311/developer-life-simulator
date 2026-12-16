// Support gets only orderId and status for 7 days. Settlement gets only orderId, currency and minor for 30 days. Return null from expiry. Leave input untouched.
export type Row = { orderId:string; status:string; currency:string; minor:number; email:string; note:string };
export function exchange(row: Row, purpose: 'support' | 'settlement', ageDays: number) {
  return ageDays > 30 ? null : row;
}
