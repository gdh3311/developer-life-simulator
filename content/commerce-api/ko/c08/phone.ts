// 레거시 전화번호('010-1234-5678')를 국제 형식(+821012345678)으로. 정책: Wiki > 레거시 내보내기 형식
export function normalizePhone(text: string): string {
  const digits = text.replace(/[^0-9]/g, '');
  if (!digits.startsWith('0') || digits.length < 9) throw new Error('not a domestic number');
  return '+82' + digits.slice(1);
}
