// Pre-order restock text messages. Rules: Wiki > Sunsetting a feature
export type RestockConfig = { mode: 'on' | 'limited' | 'off'; sellers: string[]; noticeDays: number };

export function shouldSend(config: RestockConfig, sellerId: string, _daysSinceNotice: number): boolean {
  if (config.mode === 'off') return false;
  if (config.mode === 'limited') return config.sellers.includes(sellerId);
  return true;
}
