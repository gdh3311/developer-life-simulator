// One order. Keep first receipt per eventId. Compare happenedAt in UTC, paid first on ties. Refund requires payment and is final. Last receipt includes retries.
export type Entry = { eventId: string; kind: 'paid' | 'refunded'; happenedAt: string; receivedAt: string };
export function replay(events: Entry[]) {
  const unique = new Map<string, Entry>();
  let lastReceived = 0;
  for (const e of events.slice().sort((a, b) => Date.parse(a.receivedAt) - Date.parse(b.receivedAt))) {
    lastReceived = Math.max(lastReceived, Date.parse(e.receivedAt));
    if (!unique.has(e.eventId)) unique.set(e.eventId, e);
  }
  let state: 'pending' | 'paid' | 'refunded' = 'pending';
  const ordered = [...unique.values()].sort((a, b) => Date.parse(a.happenedAt) - Date.parse(b.happenedAt) || (a.kind === b.kind ? 0 : a.kind === 'paid' ? -1 : 1));
  for (const e of ordered) {
    if (state === 'pending' && e.kind === 'paid') state = 'paid';
    else if (state === 'paid' && e.kind === 'refunded') state = 'refunded';
  }
  return { state, count: unique.size, lastReceived };
}
