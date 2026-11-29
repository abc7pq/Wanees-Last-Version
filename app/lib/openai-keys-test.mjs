import assert from "node:assert/strict";
import { fetchOpenAi, hasOpenAiKey, openAiKeys, resetOpenAiKeyState, shouldTryNextKey } from "./openai-keys.ts";

const saved = { primary: process.env.OPENAI_API_KEY, fallback: process.env.OPENAI_API_KEY_FALLBACK, fetch: globalThis.fetch };
const used = [];
/** A fake OpenAI: each key answers with the given status, or never answers ("down"). */
function fakeOpenAi(behaviour) {
  globalThis.fetch = async (_url, init) => {
    const key = init.headers.Authorization.replace("Bearer ", "");
    used.push(key);
    const outcome = behaviour[key];
    if (outcome === "down") throw new DOMException("timed out", "TimeoutError");
    return new Response(JSON.stringify({ key }), { status: outcome });
  };
}
const call = (now) => fetchOpenAi("https://api.openai.com/v1/responses", { body: "{}" }, 50, now);

try {
  process.env.OPENAI_API_KEY = " primary ";
  process.env.OPENAI_API_KEY_FALLBACK = "fallback";
  assert.deepEqual(openAiKeys(), ["primary", "fallback"]);
  process.env.OPENAI_API_KEY_FALLBACK = "primary";
  assert.deepEqual(openAiKeys(), ["primary"], "the same key twice is one key");
  process.env.OPENAI_API_KEY = "";
  process.env.OPENAI_API_KEY_FALLBACK = "fallback";
  assert.ok(hasOpenAiKey(), "the fallback alone still enables the assistant");

  assert.ok(shouldTryNextKey(null) && shouldTryNextKey(401) && shouldTryNextKey(429) && shouldTryNextKey(503));
  assert.ok(!shouldTryNextKey(400) && !shouldTryNextKey(404), "a malformed request is not the key's fault");

  process.env.OPENAI_API_KEY = "primary";
  process.env.OPENAI_API_KEY_FALLBACK = "fallback";
  let clock = 1_000_000;
  const now = () => clock;

  // Healthy primary: the fallback is never touched.
  resetOpenAiKeyState(); used.length = 0;
  fakeOpenAi({ primary: 200, fallback: 200 });
  assert.equal((await (await call(now)).json()).key, "primary");
  assert.deepEqual(used, ["primary"]);

  // Primary doesn't respond, is out of quota, or is revoked: the fallback answers.
  for (const failure of ["down", 429, 401, 500]) {
    resetOpenAiKeyState(); used.length = 0;
    fakeOpenAi({ primary: failure, fallback: 200 });
    const response = await call(now);
    assert.equal(response?.status, 200, `primary ${failure}`);
    assert.equal((await response.json()).key, "fallback");
    assert.deepEqual(used, ["primary", "fallback"]);
  }

  // A bad request is returned as is, without spending the fallback.
  resetOpenAiKeyState(); used.length = 0;
  fakeOpenAi({ primary: 400, fallback: 200 });
  assert.equal((await call(now)).status, 400);
  assert.deepEqual(used, ["primary"]);

  // After a failure the fallback goes first for a minute, then the primary is tried again.
  resetOpenAiKeyState(); used.length = 0;
  fakeOpenAi({ primary: "down", fallback: 200 });
  await call(now);
  used.length = 0;
  clock += 30_000;
  await call(now);
  assert.deepEqual(used, ["fallback"], "cooldown: straight to the fallback");
  used.length = 0;
  clock += 31_000;
  fakeOpenAi({ primary: 200, fallback: 200 });
  await call(now);
  assert.deepEqual(used, ["primary"], "after the cooldown the primary is back");

  // Both keys down: no response, and the caller falls back to the deterministic reply.
  resetOpenAiKeyState(); used.length = 0;
  fakeOpenAi({ primary: "down", fallback: "down" });
  assert.equal(await call(now), null);
  // Both refused: the last refusal comes back so the caller sees a failure.
  resetOpenAiKeyState();
  fakeOpenAi({ primary: 429, fallback: 401 });
  assert.equal((await call(now))?.ok, false);

  console.log("OpenAI fallback key: all assertions passed");
} finally {
  globalThis.fetch = saved.fetch;
  if (saved.primary === undefined) delete process.env.OPENAI_API_KEY; else process.env.OPENAI_API_KEY = saved.primary;
  if (saved.fallback === undefined) delete process.env.OPENAI_API_KEY_FALLBACK; else process.env.OPENAI_API_KEY_FALLBACK = saved.fallback;
  resetOpenAiKeyState();
}
