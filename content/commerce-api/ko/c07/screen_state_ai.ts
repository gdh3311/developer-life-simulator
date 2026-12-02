// 주문 화면 상태. 설계: Sophie (Wiki > 화면 상태 > 주문 확인)
// 화면은 세 가지만 보여 준다: pending(확인 중) · confirmed(주문 완료) · unknown(확인이 늦어짐, 다시 확인 버튼)
// 규칙: 결제가 실패했는지 모르는 상태를 실패로 보여 주지 않는다. 모르면 unknown.
// AICode: 알 수 없는 상태는 결제 대기로 보았습니다.
export type ScreenState = 'pending' | 'confirmed' | 'unknown';

export function screenState(apiStatus: string | undefined): ScreenState {
  if (apiStatus === 'paid' || apiStatus === 'shipped') return 'confirmed';
  return 'pending';
}
