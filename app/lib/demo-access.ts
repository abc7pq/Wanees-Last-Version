// An access code in front of the public demo page (/e/boulevard-world-demo). The code itself is never in
// the repository: it comes from WANEES_DEMO_ACCESS_CODE in the server's environment, and with no code set
// the gate is off (local development, CI). Runs in the middleware (Edge) and in the route handler (Node),
// so it uses Web Crypto only.

export const DEMO_ACCESS_COOKIE = "wanees_demo_access";
export const DEMO_ACCESS_PATH = "/demo-access";
/** How long a correct code is remembered on this browser. */
export const DEMO_ACCESS_MAX_AGE_SECONDS = 30 * 24 * 60 * 60;
const DEFAULT_EVENTS = ["boulevard-world-demo"];

/** The configured code, or null when the gate is off. */
export function demoAccessCode(env: Record<string, string | undefined> = process.env) {
  const code = env.WANEES_DEMO_ACCESS_CODE?.trim();
  return code ? code.slice(0, 128) : null;
}

/** Event slugs behind the gate: WANEES_DEMO_ACCESS_EVENTS (comma separated), default the Boulevard World demo. */
export function gatedEvents(env: Record<string, string | undefined> = process.env) {
  const listed = env.WANEES_DEMO_ACCESS_EVENTS?.split(",").map((slug) => slug.trim()).filter(Boolean);
  return listed?.length ? listed : DEFAULT_EVENTS;
}

/** /e/<slug> and anything under it, for a gated slug. */
export function isGatedPath(pathname: string, events: readonly string[]) {
  const match = /^\/e\/([^/?#]+)(?:\/|$)/.exec(pathname);
  if (!match) return false;
  let slug = match[1];
  try { slug = decodeURIComponent(slug); } catch { return true; }
  return events.includes(slug.toLowerCase());
}

/** Where to send the visitor after a correct code: only a gated page on this site, never another host. */
export function safeNext(value: string | null | undefined, events: readonly string[]) {
  const fallback = `/e/${events[0] ?? DEFAULT_EVENTS[0]}`;
  if (!value || !value.startsWith("/") || value.startsWith("//") || value.includes("\\")) return fallback;
  try {
    const url = new URL(value, "https://wanees.invalid");
    return url.origin === "https://wanees.invalid" && isGatedPath(url.pathname, events) ? `${url.pathname}${url.search}` : fallback;
  } catch {
    return fallback;
  }
}

/**
 * An absolute URL on the address the browser used. Next needs an absolute Location, and behind Caddy
 * request.url carries the internal address, so the forwarded proto and host win when they look valid.
 */
export function publicUrl(path: string, headers: Headers, requestUrl: string) {
  const internal = new URL(requestUrl);
  const proto = headers.get("x-forwarded-proto")?.split(",")[0]?.trim().toLowerCase();
  const host = (headers.get("x-forwarded-host") ?? headers.get("host"))?.split(",")[0]?.trim();
  const validHost = host && (/^[a-z0-9.-]+(?::\d{1,5})?$/i.test(host) || /^\[[0-9a-f:]+\](?::\d{1,5})?$/i.test(host));
  const origin = `${proto === "https" || proto === "http" ? proto : internal.protocol.replace(":", "")}://${validHost ? host : internal.host}`;
  return new URL(path, origin).toString();
}

async function sha256Hex(value: string) {
  const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return [...new Uint8Array(digest)].map((byte) => byte.toString(16).padStart(2, "0")).join("");
}

/** The cookie value for a code: a hash, so the code itself is never stored in the browser. */
export function demoAccessToken(code: string) {
  return sha256Hex(`wanees-demo-access:v1:${code}`);
}

function sameText(a: string, b: string) {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let index = 0; index < a.length; index += 1) diff |= a.charCodeAt(index) ^ b.charCodeAt(index);
  return diff === 0;
}

/** Does the cookie prove this browser entered the current code? A changed code logs every browser out. */
export async function hasDemoAccess(cookieValue: string | undefined, code: string) {
  return Boolean(cookieValue) && sameText(cookieValue!, await demoAccessToken(code));
}

/** Is the typed code right? Compared as hashes, in constant time. */
export async function codeMatches(typed: string, code: string) {
  return sameText(await demoAccessToken(typed.trim()), await demoAccessToken(code));
}
