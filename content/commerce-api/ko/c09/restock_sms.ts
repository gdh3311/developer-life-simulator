// 예약 상품 입고 알림 문자. 규칙: Wiki > 기능 단계 종료
export type RestockConfig = { mode: 'on' | 'limited' | 'off'; sellers: string[]; noticeDays: number };

// 끄는 방법이 없다: 설정을 읽지 않고 모든 판매자에게 항상 보낸다.
export function shouldSend(_config: RestockConfig, _sellerId: string, _daysSinceNotice: number): boolean {
  return true;
}
