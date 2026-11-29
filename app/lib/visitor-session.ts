// The visitor's server session from the browser: the legacy /api/session fallback, the durable
// cookie session's requests, and the per-browser hint that a session exists.
// جلسة المتصفح تعتمد على HttpOnly cookie؛ يبقى الرمز في الذاكرة فقط عند
// تعطيل cookie session كمسار توافق مؤقت.
let durableToken = "";
let durableSessionActive = false;

/** The durable session started (or restored): remember its token (empty with the cookie session). */
export function setDurableSession(token: unknown) {
  durableToken = typeof token === "string" ? token : "";
  durableSessionActive = true;
}
export function clearDurableSession() {
  durableToken = "";
  durableSessionActive = false;
}
export function durableSessionToken() {
  return durableToken;
}
/** Called once when a request of an active visit answers 401/404 (see durableRequest). */
export function onDurableSessionLost(handler: (() => void) | null) {
  durableSessionLost = handler;
}
export async function api(op: string, payload: Record<string, unknown> = {}) {
  const res = await fetch("/api/session", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ op, ...payload }),
  });
  const data = await res.json();
  if (!res.ok || data.error) throw new Error(data.error ?? `HTTP ${res.status}`);
  return data;
}

// Called once when a request of an active visit answers 401/404: the cookie is gone or the session
// expired (24 h) while the page stayed open. The page restarts the visit instead of saying «تعذر الاتصال».
let durableSessionLost: (() => void) | null = null;

export async function durableRequest(path: string, options: RequestInit = {}) {
  const token = durableToken;
  const headers = new Headers(options.headers);
  headers.set("Content-Type", "application/json");
  if (token) headers.set("x-wanees-session-token", token);
  const res = await fetch(path, { ...options, headers, credentials: "include" });
  const data = await res.json().catch(() => null);
  if (!res.ok) {
    const error = new Error(data?.error?.code ?? `HTTP ${res.status}`) as Error & { status?: number; code?: string };
    error.status = res.status;
    error.code = data?.error?.code;
    if (durableSessionActive && (error.code === "SESSION_TOKEN_REQUIRED" || error.code === "SESSION_NOT_FOUND")) {
      durableSessionActive = false;
      durableSessionLost?.();
    }
    throw error;
  }
  return data;
}

// The visitor cookie is HttpOnly, so the page cannot see it. This flag only records that this
// browser started a session for the event, so a first visit skips the restore GET (which answers
// 401 SESSION_TOKEN_REQUIRED without a cookie). It holds no token or identity.
const durableHintKey = (eventSlug: string) => `wanees_durable_hint:${eventSlug}`;
export function setDurableHint(eventSlug: string, on: boolean) {
  try {
    if (on) localStorage.setItem(durableHintKey(eventSlug), "1");
    else localStorage.removeItem(durableHintKey(eventSlug));
  } catch {}
}
export function hasDurableHint(eventSlug: string) {
  try { return localStorage.getItem(durableHintKey(eventSlug)) === "1"; } catch { return false; }
}

export function trackDurable(eventSlug: string, metricName: string, extra: Record<string, unknown> = {}) {
  if (!durableSessionActive) return;
  void durableRequest(`/api/v1/events/${encodeURIComponent(eventSlug)}/analytics`, {
    method: "POST",
    body: JSON.stringify({ metricName, ...extra }),
  }).catch(() => {});
}
