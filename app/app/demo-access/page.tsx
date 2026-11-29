import type { Metadata } from "next";
import { BrandLogo, Mascot } from "@/components/Brand";
import { gatedEvents, safeNext } from "@/lib/demo-access";

export const metadata: Metadata = { title: "رمز الدخول — ونيس", robots: { index: false, follow: false } };
export const dynamic = "force-dynamic";

// The access-code gate in front of the demo page. A plain form (no script needed): the route handler
// checks the code, remembers it in an HttpOnly cookie and sends the visitor back to the page.
export default async function DemoAccessPage({ searchParams }: { searchParams: Promise<Record<string, string | string[] | undefined>> }) {
  const params = await searchParams;
  const first = (value: string | string[] | undefined) => (Array.isArray(value) ? value[0] : value);
  const next = safeNext(first(params.next), gatedEvents());
  const error = first(params.error);
  return (
    <main className="container recovery-page demo-access" dir="rtl">
      <BrandLogo height={40} label="ونيس" className="recovery-logo" />
      <Mascot mood="wave" height={170} className="recovery-mascot" />
      <h1>أدخل رمز الدخول</h1>
      <p>هذا العرض خاص. اكتب الرمز اللي وصلك عشان تدخل.</p>
      <form method="post" action="/api/demo-access" className="demo-access-form">
        <input type="hidden" name="next" value={next} />
        <label htmlFor="demo-access-code">رمز الدخول</label>
        <input
          id="demo-access-code" name="code" type="password" inputMode="numeric" autoComplete="off" required autoFocus
          maxLength={128} aria-invalid={error ? true : undefined} aria-describedby={error ? "demo-access-error" : undefined}
        />
        {error && (
          <p id="demo-access-error" className="demo-access-error" role="alert">
            {error === "rate" ? "محاولات كثيرة. انتظر دقيقة وجرّب مرة ثانية." : "الرمز غير صحيح. جرّب مرة ثانية."}
          </p>
        )}
        <button type="submit" className="cta">دخول</button>
      </form>
    </main>
  );
}
