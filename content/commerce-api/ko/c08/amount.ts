// 레거시 내보내기의 금액('12,900원')을 정수 원으로. 정책: Wiki > 레거시 내보내기 형식
export function parseAmount(text: string): number {
  const digits = text.replace(/[^0-9-]/g, '');
  if (digits === '' || digits === '-') throw new Error('empty amount');
  return Number(digits);
}
