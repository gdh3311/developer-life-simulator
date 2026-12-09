// 예약 상품 입고 알림 문자. 규칙: Wiki > 기능 단계 종료
export type RestockConfig = { mode: 'on' | 'limited' | 'off'; sellers: string[]; noticeDays: number };

export function shouldSend(config: RestockConfig, sellerId: string, daysSinceNotice: number): boolean {
  if (config.mode === 'off') return false;
  if (config.mode === 'limited') return config.sellers.includes(sellerId) && daysSinceNotice < config.noticeDays;
  return true;
}
