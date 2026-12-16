import { replay, type Entry } from './replay.ts';

type Delivery = Entry & { shopId: string; requestKey: string; orderId: string };
// LEGACY-17 is an alias of O17. Resolve it first.
// Same shop, canonical order and trimmed request key mean one event.
// Replace eventId with a boundary-safe triple. Pass a fresh array to Chapter 10 replay.
export function reconcile(rows: Delivery[]) {
  return replay(rows);
}
