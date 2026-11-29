// The guide's own initiative, computed by the engine (persona v9): what is left of the visitor's time and
// budget after the plan, one complementary pick that fits what is left, a description of an activity from
// its catalog type, tags and zone when the published one says too little, and the end of a conversation.
// Pure functions: no database, no model. The model may only reword what these return.
import type { Site } from "../engine/site.ts";
import type { Activity, Itinerary, Profile } from "../engine/types.ts";
import { endMin } from "../engine/types.ts";
import { eligible, interestScore, partySize, slotStart } from "../engine/route.ts";
import { activityTags } from "../../packages/engine/src/matching.ts";
import { tagLabel } from "../../packages/engine/src/tags.ts";
import { hoursCount, minutesCount } from "./ar-count.ts";

type Language = "ar" | "en";

export type RemainingResources = {
  /** Minutes between the end of the last stop and the end of the visit. */
  minutesLeft: number;
  /** Group budget minus what the plan costs the group; null when the visitor gave no budget. */
  budgetLeftSar: number | null;
  /** What the plan costs the whole group (prices are per head). */
  planCostSar: number;
  /** Where the visitor will be when the plan ends, and when. */
  lastZone: string;
  lastEnd: number;
};

export function remainingAfterPlan(plan: Pick<Itinerary, "stops" | "total_cost">, profile: Profile): RemainingResources {
  const last = plan.stops[plan.stops.length - 1];
  const lastEnd = last?.end ?? profile.start_min;
  const planCostSar = Math.round(plan.total_cost * partySize(profile));
  return {
    minutesLeft: Math.max(0, endMin(profile) - lastEnd),
    budgetLeftSar: profile.budget == null ? null : Math.max(0, Math.round(profile.budget - planCostSar)),
    planCostSar,
    lastZone: last?.zone ?? profile.start_zone,
    lastEnd,
  };
}

export type ComplementaryPick = {
  activity: Activity;
  start: number;
  walkMin: number;
  /** What it costs the whole group. */
  groupCostSar: number;
  zoneName: string;
  sameZone: boolean;
  remaining: RemainingResources;
};

/** Smaller experiences that round off a plan of rides and shows: a meal, a café, a market. */
const COMPLEMENT_TYPES = new Set(["food", "shopping"]);
/** Below this there is no time for anything but walking out. */
const MIN_SPARE_MINUTES = 15;
const MAX_WAIT_MINUTES = 20;

/**
 * One thing worth adding after the plan, near where it ends: it must fit the minutes and the money left
 * (the whole group's tickets), the youngest child's age and the visitor's limits, and be open then.
 * A meal or a market the plan does not have yet comes first. Never more than half of what is left of the
 * budget unless nothing cheaper fits: the visitor is not pushed to spend it all.
 */
export function complementaryPick(site: Site, plan: Pick<Itinerary, "stops" | "total_cost">, profile: Profile): ComplementaryPick | null {
  if (!plan.stops.length) return null;
  const remaining = remainingAfterPlan(plan, profile);
  if (remaining.minutesLeft < MIN_SPARE_MINUTES) return null;
  const inPlan = new Set(plan.stops.map((stop) => stop.act_id));
  const planTypes = new Set(plan.stops.map((stop) => site.activities.get(stop.act_id)?.type).filter(Boolean));
  const group = partySize(profile);
  const visitEnd = endMin(profile);
  const likesHorror = (profile.likes ?? []).some((like) => like.tag === "رعب");
  type Scored = ComplementaryPick & { score: number };
  const scored: Scored[] = [];
  for (const activity of site.activities.values()) {
    if (inPlan.has(activity.id) || !eligible(site, activity, profile)) continue;
    if ((activity.type === "horror" || activityTags(activity).includes("رعب")) && !likesHorror) continue;
    const walkMin = site.travelMin(remaining.lastZone, activity.zone);
    const arrive = remaining.lastEnd + walkMin;
    const start = slotStart(activity, arrive);
    if (start == null || start - arrive > MAX_WAIT_MINUTES || start + activity.duration_min > visitEnd) continue;
    const groupCostSar = Math.round(activity.price * group);
    if (remaining.budgetLeftSar != null && groupCostSar > remaining.budgetLeftSar) continue;
    const sameZone = activity.zone === remaining.lastZone;
    let score = 40 * interestScore(activity, profile) + 10 * (activity.popularity ?? 0.5) - 2 * walkMin;
    if (sameZone) score += 25;
    if (COMPLEMENT_TYPES.has(activity.type) && !planTypes.has(activity.type)) score += 30;
    else if (!planTypes.has(activity.type)) score += 8;
    if (remaining.budgetLeftSar != null && remaining.budgetLeftSar > 0 && groupCostSar > remaining.budgetLeftSar / 2) score -= 12;
    scored.push({ activity, start, walkMin, groupCostSar, zoneName: site.zones.get(activity.zone)?.name ?? activity.zone, sameZone, remaining, score });
  }
  scored.sort((a, b) => b.score - a.score || a.groupCostSar - b.groupCostSar || a.activity.id.localeCompare(b.activity.id));
  const best = scored[0];
  if (!best) return null;
  const { score: _score, ...pick } = best;
  return pick;
}

function timeLeftText(minutes: number, language: Language) {
  if (language === "en") return minutes >= 60 ? `${Math.round(minutes / 30) / 2} hours` : `${minutes} minutes`;
  return minutes >= 30 ? hoursCount(minutes) : minutesCount(minutes);
}

/**
 * The extra pick in one sentence, with its reason: what is left, where the visitor will be, and why it
 * fits. «وباقي معك تقريبًا 50 ريال ونص ساعة، وبما إنك بتكون في منطقة اليابان، جرّب «مطاعم اليابان» بـ40 ريال للكل.»
 */
export function complementarySentence(pick: ComplementaryPick, site: Site, language: Language = "ar") {
  const { remaining, activity } = pick;
  const lastZoneName = site.zones.get(remaining.lastZone)?.name ?? remaining.lastZone;
  if (language === "en") {
    const left = [remaining.budgetLeftSar != null ? `about ${remaining.budgetLeftSar} SAR` : null, `about ${timeLeftText(remaining.minutesLeft, "en")}`].filter(Boolean).join(" and ");
    const where = pick.sameZone ? `since you'll end up in ${lastZoneName}` : `it's ${pick.walkMin} min from where your plan ends`;
    const cost = activity.price === 0 ? "it's free" : `${pick.groupCostSar} SAR for your group`;
    return `You'll still have ${left} left; ${where}, try «${activity.name_en ?? activity.name}» (${cost}).`;
  }
  const left = [remaining.budgetLeftSar != null ? `${remaining.budgetLeftSar} ريال` : null, timeLeftText(remaining.minutesLeft, "ar")].filter(Boolean).join(" و");
  const where = pick.sameZone ? `وبما إنك بتكون في ${lastZoneName}` : `وعلى بعد ${minutesCount(pick.walkMin)} مشي من آخر محطة`;
  const cost = activity.price === 0 ? "وهي مجانية" : `بـ${pick.groupCostSar} ريال للكل`;
  return `وباقي معك تقريبًا ${left}، ${where}، جرّب «${activity.name}» ${cost}.`;
}

/** The facts behind the extra pick, for the model and the live call (numbers it may say). */
export function complementaryFacts(pick: ComplementaryPick | null, remaining: RemainingResources | null) {
  if (!remaining) return null;
  return {
    الميزانية_المتبقية_للمجموعة: remaining.budgetLeftSar == null ? "بدون حد" : `${remaining.budgetLeftSar} ريال`,
    الوقت_المتبقي_بعد_المسار: `${remaining.minutesLeft} دقيقة`,
    ...(pick ? {
      اقتراح_إضافي_يناسب_المتبقي: {
        الاسم: pick.activity.name,
        ...(pick.activity.name_en ? { name_en: pick.activity.name_en } : {}),
        المنطقة: pick.zoneName,
        التكلفة_للمجموعة: pick.activity.price === 0 ? "مجاني" : `${pick.groupCostSar} ريال`,
        مشي_من_آخر_محطة: `${pick.walkMin} دقيقة`,
        في_نفس_منطقة_آخر_محطة: pick.sameZone,
        لم_يُضف_للمسار: true,
      },
    } : {}),
  };
}

// ————— Descriptions: from the catalog's own type, tags and zone, never invented features —————

const TYPE_AR: Record<string, string> = {
  food: "مطعم ومأكولات",
  shopping: "محلات وتسوّق",
  show: "عرض",
  ride: "لعبة",
  game: "لعبة مهارة وتحدي",
  water: "تجربة مائية",
  wildlife: "تجربة مع الحيوانات والطبيعة",
  experience: "تجربة تفاعلية",
  culture: "تجربة ثقافية",
  horror: "تجربة رعب",
  sport: "نشاط رياضي",
};
const TYPE_EN: Record<string, string> = {
  food: "a place to eat", shopping: "a shopping spot", show: "a show", ride: "a ride", game: "a game of skill",
  water: "a water experience", wildlife: "a wildlife experience", experience: "an interactive experience",
  culture: "a cultural experience", horror: "a horror experience", sport: "a sports activity",
};

/** A published description too short or too generic to say anything a visitor can picture. */
export function thinDescription(text: string | undefined) {
  const value = (text ?? "").trim();
  return value.length < 20 || /^(?:مطعم ومأكولات|محلات|متجر|نشاط) في منطقة/.test(value);
}

/**
 * How the guide describes an activity. The published description when it says enough; otherwise a short,
 * natural line built only from catalog facts: its type, its tags, its zone and whether it suits families.
 * `inferred` tells the caller the line was composed, so it is never presented as a confirmed feature.
 */
export function guideDescription(activity: Activity, zoneName: string, language: Language = "ar"): { text: string; inferred: boolean } {
  const published = language === "en" ? activity.description_en ?? "" : activity.description ?? "";
  if (!thinDescription(published)) return { text: published.trim(), inferred: false };
  const redundant = TYPE_TAG[activity.type];
  const tags = activityTags(activity).filter((tag) => TAG_PHRASE_AR[tag] && tag !== redundant).slice(0, 2);
  const forKids = tags.includes("أطفال");
  // «من أجواء منطقة اليابان»; a zone named after the activity itself adds nothing.
  const zoneSaid = activity.name.includes(zoneName.replace(/^منطقة /, "")) ? null : zoneName;
  if (language === "en") {
    const kind = TYPE_EN[activity.type] ?? "an experience";
    const flavour = tags.length ? ` with ${tags.map((tag) => tagLabel(tag, "en")).join(" and ")}` : "";
    return { text: `${kind}${flavour}${zoneSaid ? ` in ${zoneSaid}` : ""}${activity.family && !forKids ? ", good for families" : ""}`, inferred: true };
  }
  const kind = TYPE_AR[activity.type] ?? "تجربة";
  const flavour = tags.map((tag) => TAG_PHRASE_AR[tag]).join(" و");
  const where = zoneSaid ? (/^(?:منطقة|الحي|قرية|ساحة)/.test(zoneSaid) ? `من أجواء ${zoneSaid}` : `في ${zoneSaid}`) : "";
  return { text: [kind, flavour, where].filter(Boolean).join(" ") + (activity.family && !forKids ? "، تناسب العائلة" : ""), inferred: true };
}

/** The tag a type already says («عرض» is a show): not repeated in the description. */
const TYPE_TAG: Record<string, string> = { show: "عروض", food: "أكل", shopping: "تسوق", game: "ألعاب", horror: "رعب", water: "ماء", wildlife: "حيوانات", sport: "رياضة", culture: "ثقافة" };
/** How a tag reads inside a description; tags without a phrase are left out rather than said awkwardly. */
const TAG_PHRASE_AR: Record<string, string> = {
  طيران: "بطابع الطيران", حيوانات: "مع الحيوانات", سيارات: "بطابع السيارات والسرعة", أنمي: "بطابع الأنمي",
  كورة: "لمحبي الكورة", رياضة: "فيها حركة ورياضة", تاريخ: "فيها لمسة تاريخ وتراث", ثقافة: "بطابع ثقافي",
  رعب: "لمحبي الرعب", ماء: "على الماء", إثارة: "فيها إثارة", ألعاب: "فيها لعب وتحدي", رماية: "فيها رماية وتصويب",
  "واقع افتراضي": "بالواقع الافتراضي", عروض: "فيها عروض", موسيقى: "فيها موسيقى", تصوير: "فيها زوايا حلوة للتصوير",
  أطفال: "يحبها الصغار", هدوء: "بأجواء رايقة",
};

// The end of a conversation lives in closing.ts (also used by the live call, without the planner).
export { ADOPT_QUESTION, CLOSING_QUESTION, askedClosingQuestion, isClosingAnswer, isGoodbye, closingReply } from "./closing.ts";
