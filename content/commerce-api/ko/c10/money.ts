// 음수 환불 포함. 통화별 소수 자릿수는 USD 2, KRW와 JPY 0. 문자열을 나눠 정수로 변환한 뒤 더하세요.
export type Currency = 'KRW' | 'USD' | 'JPY';
export type Money = { currency: Currency; minor: number };

// "1.2" USD -> 120, "-0.01" USD -> -1
export function total(currency: Currency, amounts: string[]): Money {
  const sum = amounts.reduce((a, b) => a + Number(b), 0);
  return { currency, minor: sum * 100 };
}
