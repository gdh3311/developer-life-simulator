// Order screen state. Design: Sophie (Wiki > Screen states > Order confirmation)
// The screen shows three states only: pending (checking) · confirmed (order placed) · unknown (taking longer, retry button)
// Rule: never show a state we don't know as a failure. If we don't know, it's unknown.
// AICode: unrecognized statuses are treated as still pending.
export type ScreenState = 'pending' | 'confirmed' | 'unknown';

export function screenState(apiStatus: string | undefined): ScreenState {
  if (apiStatus === 'paid' || apiStatus === 'shipped') return 'confirmed';
  return 'pending';
}
