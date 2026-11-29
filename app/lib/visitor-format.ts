// Small formatting and page helpers of the visitor guide.
import { AR_MINUTE, arCount } from "@/lib/ar-count";

/** Party size the plan was built for (engine prices are per person); null when the server did not say. */
export function planPartySize(...candidates: unknown[]) {
  for (const value of candidates) {
    const size = Number(value);
    if (Number.isInteger(size) && size >= 1 && size <= 50) return size;
  }
  return null;
}

/** «دقيقة / دقيقتين / ٣ دقائق / ١١ دقيقة» — Arabic counted-noun agreement for minutes. */
export function arabicMinutes(n: number) {
  return arCount(n, AR_MINUTE);
}

export function venueTimeLabel(value: string, timeZone: string) {
  // 12-hour with Western digits, matching every other time in the visitor app (5:00 م, 6:30 م…).
  const options: Intl.DateTimeFormatOptions = { hour: "numeric", minute: "2-digit", hourCycle: "h12" };
  try {
    return new Date(value).toLocaleTimeString("ar-SA-u-nu-latn", { ...options, timeZone });
  } catch {
    return new Date(value).toLocaleTimeString("ar-SA-u-nu-latn", { ...options, timeZone: "Asia/Riyadh" });
  }
}

// A full page load that lands on `target` (or the current URL) and survives a same-document
// navigation racing it: Chromium drops a pending load when history.pushState/replaceState commits
// (the tab-path sync or a nudge cleanup can do that), which left «زيارة جديدة» on the old plan.
// The watchdog re-issues the load until the page actually unloads.
export function hardRestart(target?: string) {
  const here = window.location.pathname + window.location.search;
  const url = target ?? here;
  let attempts = 0;
  let unloading = false;
  window.addEventListener("pagehide", () => { unloading = true; }, { once: true });
  const go = () => {
    attempts += 1;
    if (url === here) location.reload();
    else location.replace(url);
  };
  go();
  const timer = window.setInterval(() => {
    if (unloading || attempts >= 4) { window.clearInterval(timer); return; }
    go();
  }, 1200);
}
