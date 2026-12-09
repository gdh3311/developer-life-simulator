// Pre-order restock text messages. Rules: Wiki > Sunsetting a feature
export type RestockConfig = { mode: 'on' | 'limited' | 'off'; sellers: string[]; noticeDays: number };

// There is no off switch: it ignores the config and always sends to every seller.
export function shouldSend(_config: RestockConfig, _sellerId: string, _daysSinceNotice: number): boolean {
  return true;
}
