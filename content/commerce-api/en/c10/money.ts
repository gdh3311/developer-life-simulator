// Includes negative refunds. USD has 2 decimal places, KRW and JPY have 0. Split decimal strings into integers before adding.
export type Currency = 'KRW' | 'USD' | 'JPY';
export type Money = { currency: Currency; minor: number };

// "1.2" USD -> 120, "-0.01" USD -> -1
export function total(currency: Currency, amounts: string[]): Money {
  const sum = amounts.reduce((a, b) => a + Number(b), 0);
  return { currency, minor: sum * 100 };
}
