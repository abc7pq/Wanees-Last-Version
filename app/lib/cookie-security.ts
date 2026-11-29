const LOOPBACK_HOSTS = new Set(["localhost", "127.0.0.1", "[::1]", "::1"]);

/**
 * Whether a request is plain HTTP to this machine: a local test stack (CI, the browser suite on
 * `http://127.0.0.1`). WebKit drops `Secure` cookies there, unlike Chromium and Firefox, so the
 * visitor session vanished after its first response. Behind Caddy the Host is the public hostname
 * and the scheme is HTTPS, so a deployed site never matches.
 */
export function isPlainLoopbackRequest(request: Request | undefined) {
  if (!request) return false;
  const forwardedProto = request.headers.get("x-forwarded-proto")?.split(",")[0]?.trim().toLowerCase();
  if (forwardedProto === "https") return false;
  const host = (request.headers.get("host") ?? "").toLowerCase().replace(/:\d+$/, "");
  return LOOPBACK_HOSTS.has(host) || host.endsWith(".localhost");
}

/** `; Secure` for every production cookie, except plain HTTP to a loopback host. */
export function secureCookieAttribute(request?: Request) {
  if (process.env.NODE_ENV !== "production") return "";
  return isPlainLoopbackRequest(request) ? "" : "; Secure";
}
