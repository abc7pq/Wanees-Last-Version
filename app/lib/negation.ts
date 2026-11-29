// Negation in visitor wording. «ودنا شي يونّس بس مو زحمة» and «مو أكل ولا سوق، أبي شي للعيال» name
// things the visitor does NOT want. Keyword rules must read only the positive part, or «زحمة» becomes a
// crowd question and «أكل» a restaurant search (live call findings). The model still sees the full text.

// A negator, then its scope: up to the end of the clause, a contrast («بس»، «لكن») or a new wish («أبي»).
const NEGATOR = /(?:^|[\s،,.!؟?])(مو|مب|موب|مش|بدون|بلا|بلاش|ابعد عن|بعيد عن|ما\s*(?:[اأإ]بي|[اأإ]بغ[ىيا]|نبي|نبغ[ىيا]|ودي|ودنا|[اأ]حب|نحب|[اأ]ريد|نريد|يبي|يبغ[ىيا]|تبي|تبغ[ىيا])|لا\s*(?:تجيب|تعطيني|تقترح|تحط|تودين[يى])|not|without|no|don'?t want|do not want|don'?t like|avoid|except|nothing)\s+/giu;
const SCOPE_END = /[،,.؛;!?؟\n]|\s(?:بس|لكن|بل|[اأ]بي|[اأ]بغ[ىيا]|نبي|نبغ[ىيا]|ودي|ودنا|عطني|but|i want|we want|instead|rather|just)(?=\s|$)/iu;
const MAX_SCOPE_WORDS = 6;

export type NegationSplit = { positive: string; negated: string[] };

/** Splits a message into what the visitor asks for and the phrases they negated. */
export function splitNegation(text: string): NegationSplit {
  const negated: string[] = [];
  let positive = "";
  let cursor = 0;
  NEGATOR.lastIndex = 0;
  for (let match = NEGATOR.exec(text); match; match = NEGATOR.exec(text)) {
    const start = match.index + match[0].length;
    const rest = text.slice(start);
    const end = rest.search(SCOPE_END);
    let scope = end < 0 ? rest : rest.slice(0, end);
    const words = scope.trim().split(/\s+/).filter(Boolean);
    if (words.length > MAX_SCOPE_WORDS) scope = words.slice(0, MAX_SCOPE_WORDS).join(" ");
    if (!scope.trim()) continue;
    negated.push(scope.trim());
    positive += text.slice(cursor, match.index) + " ";
    cursor = start + scope.length;
    NEGATOR.lastIndex = cursor;
  }
  positive += text.slice(cursor);
  return { positive: positive.replace(/\s+/g, " ").trim(), negated };
}

/** The message without its negated phrases, for keyword rules. */
export function withoutNegated(text: string) {
  return splitNegation(text).positive;
}

const CROWD = /زح[ام]|زحم|ازدحام|مزدحم|طابور|طوابير|crowd|busy|queue|packed/iu;

/** «مو زحمة»، «بدون طوابير»، "not crowded": the visitor wants somewhere quiet. */
export function negatesCrowd(text: string) {
  return splitNegation(text).negated.some((phrase) => CROWD.test(phrase));
}
