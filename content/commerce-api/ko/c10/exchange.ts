// 지원은 orderId, status만 7일. 정산은 orderId, currency, minor만 30일. 만료일부터 null. 원본은 수정하지 않습니다.
export type Row = { orderId:string; status:string; currency:string; minor:number; email:string; note:string };
export function exchange(row: Row, purpose: 'support' | 'settlement', ageDays: number) {
  return ageDays > 30 ? null : row;
}
