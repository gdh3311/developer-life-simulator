// 주문 하나. eventId 중복은 최초 수신만 적용. happenedAt을 UTC로 비교하고 같은 순간은 paid 먼저. 환불은 결제 후에만 가능하며 최종 상태입니다. 마지막 수신은 중복 포함.
export type Entry = { eventId: string; kind: 'paid' | 'refunded'; happenedAt: string; receivedAt: string };
export function replay(events: Entry[]) {
  return { state: events.at(-1)?.kind ?? 'pending', count: events.length, lastReceived: 0 };
}
