/**
 * OpenAI credentials with a fallback: `OPENAI_API_KEY` first, then `OPENAI_API_KEY_FALLBACK` when the
 * primary does not respond (timeout, network error) or is refused (invalid key, quota or rate limit,
 * provider error). A request the provider rejects as malformed (other 4xx) is not the key's fault and
 * is returned as is. Keys stay server-side and are never logged.
 */

const PRIMARY_COOLDOWN_MS = 60_000;
let primaryCooldownUntil = 0;

/** The configured keys, primary first, without blanks or duplicates. */
export function openAiKeys(): string[] {
  const keys = [process.env.OPENAI_API_KEY, process.env.OPENAI_API_KEY_FALLBACK].map((key) => key?.trim() ?? "").filter(Boolean);
  return [...new Set(keys)];
}

export function hasOpenAiKey() {
  return openAiKeys().length > 0;
}

/** Whether a failed attempt should move on to the next key. `null` is no response at all. */
export function shouldTryNextKey(status: number | null) {
  return status === null || status === 401 || status === 403 || status === 429 || status >= 500;
}

/**
 * Sends the request with each key in turn until one answers. After the primary fails, the fallback
 * goes first for a minute, so visitors don't wait on a dead key on every call.
 */
export async function fetchOpenAi(url: string, init: { body: string; headers?: Record<string, string> }, timeoutMs: number, now = Date.now): Promise<Response | null> {
  const keys = openAiKeys();
  const ordered = keys.length > 1 && now() < primaryCooldownUntil ? [keys[1], keys[0]] : keys;
  let last: Response | null = null;
  for (const [index, key] of ordered.entries()) {
    let status: number | null = null;
    try {
      const response = await fetch(url, {
        method: "POST",
        headers: { "Content-Type": "application/json", ...init.headers, Authorization: `Bearer ${key}` },
        signal: AbortSignal.timeout(timeoutMs),
        body: init.body,
      });
      if (response.ok || !shouldTryNextKey(response.status)) {
        if (response.ok && key === keys[0]) primaryCooldownUntil = 0;
        return response;
      }
      status = response.status;
      last = response;
    } catch {
      // No response: timeout or network error. Never log the request or the key.
    }
    if (key === keys[0] && keys.length > 1) primaryCooldownUntil = now() + PRIMARY_COOLDOWN_MS;
    if (index === ordered.length - 1 && status === null) return last;
  }
  return last;
}

/** Tests only: forget the primary's cooldown. */
export function resetOpenAiKeyState() {
  primaryCooldownUntil = 0;
}
