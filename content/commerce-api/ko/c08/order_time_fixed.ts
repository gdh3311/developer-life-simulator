// 레거시 주문 시각('2024-03-01 00:30')을 ISO(UTC) 문자열로. 정책: Wiki > 레거시 내보내기 형식
// The export has no zone marker: every time in it is Korean time (UTC+9).
export function legacyTimeToIso(text: string): string {
  const [date, time] = text.trim().split(' ');
  return new Date(`${date}T${time}:00+09:00`).toISOString();
}
