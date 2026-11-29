import assert from "node:assert/strict";
import { isPlainLoopbackRequest, secureCookieAttribute } from "./cookie-security.ts";

const saved = process.env.NODE_ENV;
const request = (host, proto) => new Request(`http://${host}/api/v1/guest`, { headers: { host, ...(proto ? { "x-forwarded-proto": proto } : {}) } });

try {
  process.env.NODE_ENV = "production";
  // The deployed site: Caddy forwards the public Host over HTTPS. Always Secure.
  assert.equal(secureCookieAttribute(request("wanees.win", "https")), "; Secure");
  assert.equal(secureCookieAttribute(request("wanees.win")), "; Secure", "a public host is Secure even without the proxy header");
  // A loopback host reached through HTTPS stays Secure too.
  assert.equal(secureCookieAttribute(request("127.0.0.1:3100", "https")), "; Secure");
  // No request at all: the safe default.
  assert.equal(secureCookieAttribute(), "; Secure");
  // A local test stack over plain HTTP (CI, the browser suite): WebKit would drop a Secure cookie.
  for (const host of ["127.0.0.1:3100", "localhost:3110", "[::1]:3100", "app.localhost:3100"]) {
    assert.ok(isPlainLoopbackRequest(request(host)), host);
    assert.equal(secureCookieAttribute(request(host)), "", host);
  }
  // Look-alike hosts are not loopback.
  for (const host of ["127.0.0.1.evil.test", "localhost.wanees.win", "notlocalhost"]) {
    assert.equal(secureCookieAttribute(request(host)), "; Secure", host);
  }
  process.env.NODE_ENV = "development";
  assert.equal(secureCookieAttribute(request("wanees.win", "https")), "", "development never sets Secure (unchanged)");
  console.log("cookie security: all assertions passed");
} finally {
  process.env.NODE_ENV = saved;
}
