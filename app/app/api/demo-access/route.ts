import { NextResponse } from "next/server";
import { enforceRateLimit } from "@/lib/rate-limit";
import {
  DEMO_ACCESS_COOKIE, DEMO_ACCESS_MAX_AGE_SECONDS, DEMO_ACCESS_PATH, codeMatches, demoAccessCode, demoAccessToken, gatedEvents, publicUrl, safeNext,
} from "@/lib/demo-access";

export const dynamic = "force-dynamic";

/** 303 to a path on the address the browser used (behind the proxy request.url is the internal one). */
function seeOther(request: Request, path: string) {
  return new NextResponse(null, { status: 303, headers: { location: publicUrl(path, request.headers, request.url), "cache-control": "no-store" } });
}

// POST /api/demo-access (form): checks the demo access code and remembers it on this browser.
// Ten tries per address per minute; the code is compared as a hash and never logged or echoed.
export async function POST(request: Request) {
  const events = gatedEvents();
  const form = await request.formData().catch(() => null);
  const next = safeNext(typeof form?.get("next") === "string" ? String(form.get("next")) : null, events);
  const back = (error?: string) => {
    const query = new URLSearchParams({ next, ...(error ? { error } : {}) });
    return seeOther(request, `${DEMO_ACCESS_PATH}?${query}`);
  };
  const code = demoAccessCode();
  // No code configured: there is no gate, go straight to the page.
  if (!code) return seeOther(request, next);

  const limit = await enforceRateLimit(request, { scope: "demo-access", limit: 10 });
  if (!limit.allowed) return back("rate");
  const typed = typeof form?.get("code") === "string" ? String(form.get("code")).slice(0, 128) : "";
  if (!typed || !(await codeMatches(typed, code))) return back("1");

  const response = seeOther(request, next);
  response.cookies.set(DEMO_ACCESS_COOKIE, await demoAccessToken(code), {
    httpOnly: true, sameSite: "lax", path: "/", maxAge: DEMO_ACCESS_MAX_AGE_SECONDS,
    secure: request.headers.get("x-forwarded-proto") === "https" || new URL(request.url).protocol === "https:",
  });
  return response;
}
