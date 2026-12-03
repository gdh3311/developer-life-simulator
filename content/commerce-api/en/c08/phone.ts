// Legacy phone numbers ('010-1234-5678') to international format (+821012345678). Policy: Wiki > Legacy export format
export function normalizePhone(text: string): string {
  const digits = text.replace(/[^0-9]/g, '');
  if (!digits.startsWith('0') || digits.length < 9) throw new Error('not a domestic number');
  return '+82' + digits.slice(1);
}
