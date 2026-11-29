import assert from "node:assert/strict";
import { codeMatches, demoAccessCode, demoAccessToken, gatedEvents, hasDemoAccess, isGatedPath, publicUrl, safeNext } from "./demo-access.ts";

// No code set: no gate (local development and CI).
assert.equal(demoAccessCode({}), null);
assert.equal(demoAccessCode({ WANEES_DEMO_ACCESS_CODE: "   " }), null);
assert.equal(demoAccessCode({ WANEES_DEMO_ACCESS_CODE: " 1111 " }), "1111");

// Which pages are behind it.
const events = gatedEvents({});
assert.deepEqual(events, ["boulevard-world-demo"]);
assert.deepEqual(gatedEvents({ WANEES_DEMO_ACCESS_EVENTS: "a, b ,," }), ["a", "b"]);
for (const path of ["/e/boulevard-world-demo", "/e/boulevard-world-demo/", "/e/boulevard-world-demo/itinerary", "/e/Boulevard-World-Demo", "/e/boulevard%2Dworld%2Ddemo"]) {
  assert.equal(isGatedPath(path, events), true, path);
}
for (const path of ["/", "/e/sample-festival", "/e/boulevard-world-demo-2", "/demo-access", "/api/v1/events/boulevard-world-demo/session", "/kiosk/boulevard-world-demo"]) {
  assert.equal(isGatedPath(path, events), false, path);
}

// After the code, back to the gated page only: never another site or another page.
assert.equal(safeNext("/e/boulevard-world-demo/itinerary?tab=1", events), "/e/boulevard-world-demo/itinerary?tab=1");
for (const value of [null, "", "https://evil.example/e/boulevard-world-demo", "//evil.example/e/boulevard-world-demo", "/\\evil.example", "/admin", "/e/sample-festival", "javascript:alert(1)"]) {
  assert.equal(safeNext(value, events), "/e/boulevard-world-demo", String(value));
}

// The cookie holds a hash of the code, never the code; a new code logs every browser out.
const token = await demoAccessToken("1111");
assert.match(token, /^[0-9a-f]{64}$/);
assert.ok(!token.includes("1111"));
assert.equal(await hasDemoAccess(token, "1111"), true);
assert.equal(await hasDemoAccess(token, "2222"), false, "changing the code revokes old cookies");
assert.equal(await hasDemoAccess(undefined, "1111"), false);
assert.equal(await hasDemoAccess("1111", "1111"), false, "the plain code is not a valid cookie");
assert.equal(await codeMatches(" 1111 ", "1111"), true, "spaces around a typed code are ignored");
assert.equal(await codeMatches("1112", "1111"), false);
assert.equal(await codeMatches("", "1111"), false);

// Redirects go to the address the browser used, not the internal one behind the proxy.
assert.equal(publicUrl("/demo-access?next=x", new Headers({ host: "127.0.0.1:3100", "x-forwarded-proto": "https", "x-forwarded-host": "wanees.win" }), "http://127.0.0.1:3100/e/a"), "https://wanees.win/demo-access?next=x");
assert.equal(publicUrl("/e/a", new Headers({ host: "localhost:3100" }), "http://127.0.0.1:3100/e/a"), "http://localhost:3100/e/a");
assert.equal(publicUrl("/e/a", new Headers({ host: "evil.example/x@y", "x-forwarded-proto": "javascript" }), "http://127.0.0.1:3100/e/a"), "http://127.0.0.1:3100/e/a", "a malformed host or proto falls back to the request's own");

console.log("demo access gate: all assertions passed");
