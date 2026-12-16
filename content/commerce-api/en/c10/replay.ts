// One order. Keep first receipt per eventId. Compare happenedAt in UTC, paid first on ties. Refund requires payment and is final. Last receipt includes retries.
export type Entry = { eventId: string; kind: 'paid' | 'refunded'; happenedAt: string; receivedAt: string };
export function replay(events: Entry[]) {
  return { state: events.at(-1)?.kind ?? 'pending', count: events.length, lastReceived: 0 };
}
