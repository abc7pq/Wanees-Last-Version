// «تبي شي ثاني؟» once, then a warm goodbye (persona v9). Text only: no planner, safe for the browser call.
type Language = "ar" | "en";

export const CLOSING_QUESTION = { ar: "تبي أعدّل شي أو تبي شي ثاني؟", en: "Want me to change anything, or anything else?" } as const;
/** In a call a fresh plan is shown as a schedule and adopted first; the route map follows the adoption. */
export const ADOPT_QUESTION = { ar: "أعتمده لك؟", en: "Shall I set it as your plan?" } as const;

/** Did this assistant turn ask whether the visitor needs anything else? */
export function askedClosingQuestion(text: string | undefined) {
  return Boolean(text && /(?:تبي|تبين|تبون) (?:شي|شيء) ثاني|تبي أعدّل شي|anything else\??/i.test(text));
}

const STRIP = (text: string) => text.trim().toLowerCase()
  .replace(/[ً-ْ]/g, "").replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه")
  .replace(/[.!؟?،,]+/g, " ").replace(/\s+/g, " ").trim();
/** «خلاص كذا تمام»، «بس كذا شكرًا»: done, whatever was asked before. */
const DONE = /^(?:(?:لا )?(?:خلاص|بس) (?:كذا|خلاص)(?: (?:تمام|زين|يكفي))?|كذا (?:تمام|زين|يكفي|كافي)|ما (?:ابي|احتاج|نبي|نحتاج) (?:شي|شيء|غير كذا)(?: ثاني)?|ولا شي|that'?s (?:all|it)|nothing else|i'?m (?:good|done)|we'?re (?:good|done)|all good)(?: (?:شكرا|مشكور|تسلم|الله يعافيك|يعطيك العافيه|thanks|thank you))*$/;
/** «لا»، «لا شكرًا»، «مشكور»: done only as the answer to «تبي شي ثاني؟». */
const DECLINE = /^(?:لا|لاء|لا لا|لا والله|ابد|no|nope|no thanks|no thank you|شكرا|مشكور|تسلم|الله يعافيك|يعطيك العافيه|thanks|thank you)(?: (?:شكرا|مشكور|تسلم|الله يعافيك|يعطيك العافيه|تمام|خلاص|thanks|thank you))*$/;

/** The visitor is finished: a clear «that's all», or a «no thanks» right after the closing question. */
export function isClosingAnswer(text: string, afterClosingQuestion: boolean) {
  const value = STRIP(text);
  if (!value || value.length > 60) return false;
  return DONE.test(value) || (afterClosingQuestion && DECLINE.test(value));
}

/** A short goodbye on its own («تمام مشكور، مع السلامة»), not a request that mentions one. */
const GOODBYE = /^(?:(?:تمام|طيب|زين|يلا|خلاص|شكرا|مشكور|تسلم|الله يعافيك|يعطيك العافيه|ok|okay|thanks|thank you) )*(?:مع السلامه|باي|في امان الله|فمان الله|الله معك|اشوفك|bye|goodbye|see you)(?: (?:شكرا|مشكور|تسلم|thanks|thank you))*$/;
export function isGoodbye(text: string) {
  const value = STRIP(text);
  return value.length > 0 && value.length <= 50 && GOODBYE.test(value);
}

export function closingReply(language: Language = "ar", hasPlan = true) {
  if (language === "en") return hasPlan ? "Enjoy your visit! Your plan is on the plan tab whenever you need it." : "Enjoy your visit!";
  return hasPlan ? "حيّاك الله، استمتع بجولتك! مسارك محفوظ في صفحة مساري متى ما احتجته." : "حيّاك الله، استمتع بزيارتك!";
}
