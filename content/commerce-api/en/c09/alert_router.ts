// Sends operations alerts to people. Rules: Wiki > Alert routing
export type Alert = { service: string; key: string; at: number }; // at: minutes since midnight
export type Page = { to: string; alert: Alert };

// Right now it ignores the owner table and sends every alert to one person, every time.
export function route(alerts: Alert[], _owners: Record<string, string>, fallback: string): Page[] {
  return alerts.map((alert) => ({ to: fallback, alert }));
}
