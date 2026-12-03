// Legacy export amounts ('12,900원') to integer won. Policy: Wiki > Legacy export format
export function parseAmount(text: string): number {
  const digits = text.replace(/[^0-9-]/g, '');
  if (digits === '' || digits === '-') throw new Error('empty amount');
  return Number(digits);
}
