// 운영 알림을 사람에게 보낸다. 규칙: Wiki > 알림 라우팅
export type Alert = { service: string; key: string; at: number }; // at: minutes since midnight
export type Page = { to: string; alert: Alert };

export function route(alerts: Alert[], owners: Record<string, string>, fallback: string): Page[] {
  const last = new Map<string, number>();
  const pages: Page[] = [];
  for (const alert of alerts) {
    const id = alert.service + '|' + alert.key;
    const prev = last.get(id);
    last.set(id, alert.at);
    if (prev !== undefined && alert.at - prev < 10) continue;
    pages.push({ to: owners[alert.service] ?? fallback, alert });
  }
  return pages;
}
