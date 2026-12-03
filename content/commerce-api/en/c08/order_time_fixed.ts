// Legacy order times ('2024-03-01 00:30') to ISO (UTC) strings. Policy: Wiki > Legacy export format
// The export has no zone marker: every time in it is Korean time (UTC+9).
export function legacyTimeToIso(text: string): string {
  const [date, time] = text.trim().split(' ');
  return new Date(`${date}T${time}:00+09:00`).toISOString();
}
