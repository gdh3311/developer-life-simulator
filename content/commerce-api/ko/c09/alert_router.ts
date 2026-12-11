// 운영 알림을 사람에게 보낸다. 규칙: Wiki > 알림 라우팅
export type Alert = { service: string; key: string; at: number }; // at: minutes since midnight
export type Page = { to: string; alert: Alert };

// 지금은 담당표를 보지 않고 모든 알림을 한 사람에게 매번 보낸다.
export function route(alerts: Alert[], _owners: Record<string, string>, fallback: string): Page[] {
  return alerts.map((alert) => ({ to: fallback, alert }));
}
