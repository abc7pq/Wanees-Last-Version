import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { Site, defaultProfile } from "../engine/site.ts";
import { catalogData } from "../data/catalog.ts";
import { GUIDE_TEST_VENUE } from "./fixtures/guide-test-venue.ts";
import {
  CLOSING_QUESTION, askedClosingQuestion, closingReply, complementaryFacts, complementaryPick, complementarySentence,
  guideDescription, isClosingAnswer, isGoodbye, remainingAfterPlan, thinDescription,
} from "./proactive-guide.ts";

// Persona v9, deterministic half: the time and money a plan leaves, one extra pick that fits them, a
// description from the catalog's own type and tags, and the end of a conversation. The venue below is a
// TEST-ONLY synthetic fixture (cafés, shops, photo spots); it never reaches a real event.
const site = new Site(GUIDE_TEST_VENUE);
const stop = (act, start, end) => {
  const activity = site.activities.get(act);
  return { act_id: act, name: activity.name, zone: activity.zone, start, end, price: activity.price, wait_min: 0, walk_min: 0 };
};
const profile = (patch = {}) => ({ ...defaultProfile(), start_min: 1080, duration_min: 180, budget: 200, party_size: 2, ...patch });
const onePlan = { stops: [stop("test_coaster", 1080, 1100)], total_cost: 40 };

// ————— What is left after the plan —————
{
  const left = remainingAfterPlan(onePlan, profile());
  assert.deepEqual(left, { minutesLeft: 160, budgetLeftSar: 120, planCostSar: 80, lastZone: "test_plaza", lastEnd: 1100 }, "prices are per head, the budget is for the group");
  assert.equal(remainingAfterPlan(onePlan, profile({ budget: null })).budgetLeftSar, null, "no budget given, no budget left to quote");
  assert.equal(remainingAfterPlan({ stops: [stop("test_coaster", 1080, 1100)], total_cost: 140 }, profile()).budgetLeftSar, 0, "never negative");
}

// ————— One extra pick that fits —————
{
  const pick = complementaryPick(site, onePlan, profile());
  assert.equal(pick?.activity.id, "test_cafe", "a café in the same zone rounds off a plan of rides");
  assert.equal(pick.groupCostSar, 50);
  assert.equal(pick.sameZone, true);
  // The budget left is a hard limit, for the whole group.
  const tight = complementaryPick(site, onePlan, profile({ budget: 90 }));
  assert.ok(tight, "something free still fits");
  assert.ok(tight.groupCostSar <= 10, `stays inside the 10 SAR left (got ${tight.activity.id} at ${tight.groupCostSar})`);
  // The youngest child's age and the family filter come from the engine's own eligibility.
  const kids = complementaryPick(site, { stops: [stop("test_show", 1110, 1135)], total_cost: 20 }, profile({ companions_kids: true, youngest_child_age: 6 }));
  assert.ok(kids && (kids.activity.min_age ?? 0) <= 6, "never above the youngest child's age");
  assert.notEqual(kids.activity.id, "test_vr");
  // Horror only when the visitor likes it.
  const picks = new Set();
  for (const budget of [60, 90, 120, 200, 400]) {
    const any = complementaryPick(site, onePlan, profile({ budget, party_size: 1 }));
    if (any) picks.add(any.activity.id);
  }
  assert.ok(!picks.has("test_haunted"), "no horror unless asked");
  const fan = complementaryPick(site, { stops: [stop("test_cafe", 1080, 1110)], total_cost: 25 }, profile({ budget: 400, party_size: 1, interests: ["مغامرة"], likes: [{ who: "visitor", tag: "رعب" }] }));
  assert.ok(fan, "a horror fan still gets a pick");
  // No time left, no pick: the plan already fills the visit.
  assert.equal(complementaryPick(site, { stops: [stop("test_coaster", 1240, 1255)], total_cost: 40 }, profile()), null, "under 15 minutes left");
  assert.equal(complementaryPick(site, { stops: [], total_cost: 0 }, profile()), null);
  // Not pushed to spend it all: with plenty left, a cheaper fit beats a 300 SAR dinner for two.
  const rich = complementaryPick(site, onePlan, profile({ budget: 600 }));
  assert.notEqual(rich?.activity.id, "test_dinner");
}

// ————— Said in one sentence, with its reason —————
{
  const pick = complementaryPick(site, onePlan, profile());
  const sentence = complementarySentence(pick, site, "ar");
  assert.match(sentence, /^وباقي معك تقريبًا 120 ريال و/, sentence);
  assert.match(sentence, /وبما إنك بتكون في الساحة التجريبية/);
  assert.match(sentence, /جرّب «مقهى الساحة» بـ50 ريال للكل\.$/);
  assert.doesNotMatch(sentence, /[؟?]/, "the extra pick is a suggestion, not a question");
  const english = complementarySentence(pick, site, "en");
  assert.match(english, /about 120 SAR/);
  assert.match(english, /50 SAR for your group/);
  const facts = complementaryFacts(pick, pick.remaining);
  assert.equal(facts.الميزانية_المتبقية_للمجموعة, "120 ريال");
  assert.equal(facts.اقتراح_إضافي_يناسب_المتبقي.الاسم, "مقهى الساحة");
  assert.equal(facts.اقتراح_إضافي_يناسب_المتبقي.لم_يُضف_للمسار, true, "the model is told it is not in the plan");
  assert.equal(complementaryFacts(null, null), null);
  assert.equal(complementaryFacts(null, pick.remaining).اقتراح_إضافي_يناسب_المتبقي, undefined, "no pick, nothing to invent");
}

// ————— Descriptions from type, tags and zone, never «ما أعرف» —————
{
  const cafe = guideDescription(site.activities.get("test_cafe"), "الساحة التجريبية");
  assert.equal(cafe.inferred, false, "a published description that says enough is used as it is");
  assert.match(cafe.text, /شوكولاتة ساخنة/);
  const crafts = guideDescription(site.activities.get("test_crafts"), "منطقة السوق");
  assert.equal(crafts.inferred, true);
  assert.match(crafts.text, /^محلات وتسوّق/);
  assert.match(crafts.text, /من أجواء منطقة السوق/);
  assert.match(crafts.text, /تناسب العائلة$/);
  const arch = guideDescription(site.activities.get("test_arch"), "منطقة الحديقة");
  assert.match(arch.text, /زوايا حلوة للتصوير/, "a photo tag reads as a photo spot");
  for (const [id, zone] of [["test_crafts", "منطقة السوق"], ["test_arch", "منطقة الحديقة"], ["test_dinner", "منطقة الحديقة"], ["test_coaster", "الساحة التجريبية"]]) {
    const { text } = guideDescription(site.activities.get(id), zone);
    assert.doesNotMatch(text, /\d/, `${id}: no number in a composed description`);
    assert.doesNotMatch(text, /مكيف|مكيّف|داخلي|هادي|مفتوح|جلسات|ما أعرف|ما عندي معلومة/, `${id}: no unlisted feature, no «ما أعرف»`);
  }
  assert.match(guideDescription(site.activities.get("test_crafts"), "منطقة السوق", "en").text, /^a shopping spot/);
  assert.equal(thinDescription(undefined), true);
  assert.equal(thinDescription("مطعم ومأكولات في منطقة اليابان"), true, "a generic catalog line counts as thin");
  assert.equal(thinDescription("قهوة مختصة وشوكولاتة ساخنة وحلى خفيفة، مكان مناسب تختم فيه جولتك على مهلك."), false);
}

// ————— «تبي شي ثاني؟» once, then a warm goodbye —————
{
  assert.equal(askedClosingQuestion(`اخترت لك جولة من 5 محطات. ${CLOSING_QUESTION.ar}`), true);
  assert.equal(askedClosingQuestion(CLOSING_QUESTION.en), true);
  assert.equal(askedClosingQuestion("أنصحك بالدولفيناريوم. أضيفه لك؟"), false);
  for (const text of ["لا شكرًا", "لا شكرا", "لا", "مشكور", "لا والله تسلم", "no thanks"]) {
    assert.equal(isClosingAnswer(text, true), true, `after the closing question: ${text}`);
    assert.equal(isClosingAnswer(text, false), false, `a plain «${text}» elsewhere is not the end`);
  }
  for (const text of ["خلاص كذا تمام", "بس كذا شكرا", "ما أبي شي ثاني", "that's all, thanks"]) assert.equal(isClosingAnswer(text, false), true, text);
  for (const text of ["لا أبي مطعم", "لا، بدّل الأخيرة", "خلاص أبي أروح للتلفريك"]) assert.equal(isClosingAnswer(text, true), false, `a request is not a closing: ${text}`);
  assert.equal(isGoodbye("تمام مشكور، مع السلامة"), true);
  assert.equal(isGoodbye("باي"), true);
  assert.equal(isGoodbye("وين المطعم؟ مع السلامة"), false);
  for (const language of ["ar", "en"]) {
    for (const hasPlan of [true, false]) {
      const reply = closingReply(language, hasPlan);
      assert.doesNotMatch(reply, /[؟?]/, "the goodbye asks nothing");
      assert.doesNotMatch(reply, /«/, "and names nothing the grounding guard would check");
    }
  }
}

// ————— Synthetic data stays out of production —————
{
  assert.match(GUIDE_TEST_VENUE.meta.source, /TEST-ONLY/);
  const realIds = new Set([
    ...catalogData.activities.map((activity) => activity.id),
    ...JSON.parse(readFileSync(new URL("../data/boulevard_world_2026.json", import.meta.url), "utf8")).activities.map((activity) => activity.id),
    ...JSON.parse(readFileSync(new URL("../data/sample_festival.json", import.meta.url), "utf8")).activities.map((activity) => activity.id),
  ]);
  for (const activity of GUIDE_TEST_VENUE.activities) {
    assert.ok(activity.id.startsWith("test_"), "fixture ids are marked");
    assert.ok(!realIds.has(activity.id), `${activity.id} is not in a real catalog`);
  }
  // A real Boulevard World plan still gets its extra pick from real records only.
  const real = new Site(catalogData);
  const realPick = complementaryPick(real, { stops: [{ act_id: "giraffe", name: "إطعام الزرافات", zone: "africa", start: 1080, end: 1100, price: 30, wait_min: 0, walk_min: 0 }], total_cost: 30 }, profile());
  assert.ok(realPick && real.activities.has(realPick.activity.id));
}

console.log("proactive guide (remaining time and budget, extra pick, descriptions, closing) tests passed");
