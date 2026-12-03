// Seller notice cache. Shows the seller's own notice (holidays, shipping delays) above a product.
// Same idea as src/pricing/price_cache.ts: a display cache, 60s expiry. A notice belongs to its seller.
export type Clock = { now(): number };
export type NoticeSource = { get(sellerId: string, productSlug: string): Promise<string> };

export class NoticeCache {
  private cache = new Map<string, { text: string; at: number }>();

  private source: NoticeSource;
  private clock: Clock;
  private ttlMs: number;

  constructor(source: NoticeSource, clock: Clock, ttlMs = 60_000) {
    this.source = source;
    this.clock = clock;
    this.ttlMs = ttlMs;
  }

  private key(sellerId: string, productSlug: string): string {
    // Both parts, unambiguous: a ':' inside an ID can't make two sellers collide.
    return JSON.stringify([sellerId, productSlug]);
  }

  async notice(sellerId: string, productSlug: string): Promise<string> {
    const key = this.key(sellerId, productSlug);
    const hit = this.cache.get(key);
    if (hit && this.clock.now() - hit.at < this.ttlMs) return hit.text;
    const text = await this.source.get(sellerId, productSlug);
    this.cache.set(key, { text, at: this.clock.now() });
    return text;
  }

  invalidate(sellerId: string, productSlug: string): void {
    this.cache.delete(this.key(sellerId, productSlug));
  }
}
