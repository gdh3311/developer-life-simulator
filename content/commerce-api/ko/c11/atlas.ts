import { replay, type Entry } from './replay.ts';

type Delivery = Entry & { shopId: string; requestKey: string; orderId: string };
// LEGACY-17은 O17의 옛 번호입니다. 별칭을 먼저 바꾸세요.
// 판매자, 원주문, 공백을 뺀 요청 키(trim)가 같으면 한 사건입니다.
// 세 값의 경계를 보존한 eventId로 바꾼 새 배열을 10장 replay에 전달하세요.
export function reconcile(rows: Delivery[]) {
  return replay(rows);
}
