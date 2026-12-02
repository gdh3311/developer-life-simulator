// Order screen state. Design: Sophie (Wiki > Screen states > Order confirmation)
// The screen shows three states only: pending (checking) · confirmed (order placed) · unknown (taking longer, retry button)
// Rule: never show a state we don't know as a failure. If we don't know, it's unknown.
export type ScreenState = 'pending' | 'confirmed' | 'unknown';

export function screenState(apiStatus: string | undefined): ScreenState {
  switch (apiStatus) {
    case 'created':
    case 'payment_pending':
      return 'pending';
    case 'paid':
    case 'shipped':
      return 'confirmed';
    default:
      return 'unknown';
  }
}
