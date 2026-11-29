import assert from "node:assert/strict";
import {
  describesVisit,
  ageOptionsFrom, applyUnderstanding, assumptionLine, decodeLikes, detectReplyLanguage, followUpQuestion, mergeModelUnderstanding, planAssumptions, understandMessage,
} from "./visitor-understanding.ts";

// Audit item 1.2: a 30-sentence corpus (Saudi dialect, English, mixed) gives the expected profile
// from the deterministic reader alone, i.e. without the AI key.
const like = (who, tag) => ({ who, tag });
const CORPUS = [
  ["معي عيالي", { party: "family", hasChildren: true, wantsPlan: true }],
  ["طلعة شباب", { party: "friends", wantsPlan: true }],
  ["عندي ساعتين بس", { availableMinutes: 120, wantsPlan: true }],
  ["أبي شي هادي", { mood: "هادئ", wantsPlan: true }],
  ["ابي مسار", { wantsPlan: true }],
  ["وش أسوي؟", { wantsPlan: true }],
  ["معي ولدي عمره 6 سنين ويحب الطيارات", { party: "family", childAges: [6], likes: [like("son", "طيران")] }],
  ["بنتي عمرها ٤ تحب الحيوانات وولدي ٩ سنين يحب السيارات", { childAges: [4, 9], likes: [like("daughter", "حيوانات"), like("son", "سيارات")] }],
  ["احنا 5 أشخاص ونحب العروض", { partySize: 5, likes: [like("group", "عروض")] }],
  ["أنا وزوجتي نبي عشاء رايق", { party: "couple", mood: "هادئ", likes: [like("group", "أكل")] }],
  ["لحالي وأحب الأنمي", { party: "solo", likes: [like("self", "أنمي")] }],
  ["ميزانيتي 200 ريال", { budgetSar: 200 }],
  ["نبي شي رخيص للعيال", { budgetLevel: "low", party: "family" }],
  ["بدون رعب الله يخليك", { avoidTags: ["رعب"] }],
  ["الشباب يحبون الإثارة والرماية", { party: "friends", likes: [like("friends", "إثارة"), like("friends", "رماية")] }],
  ["معنا كرسي متحرك", { mobility: "wheelchair" }],
  ["معي عربية أطفال وطفل عمره سنتين", { mobility: "stroller", childAges: [2], party: "family" }],
  ["عندنا ساعة ونص", { availableMinutes: 90 }],
  ["لين يسكرون", { untilClosing: true }],
  ["ولدي يحب الكورة", { likes: [like("son", "كورة")] }],
  ["I'm here with my kids, my son is 7 and loves planes", { party: "family", childAges: [7], likes: [like("son", "طيران")], language: "en" }],
  ["We are 4 friends looking for thrills", { party: "friends", partySize: 4, likes: [like("group", "إثارة")], language: "en" }],
  ["Just me, I have 2 hours and love history", { availableMinutes: 120, likes: [like("self", "تاريخ")], language: "en" }],
  ["Something calm, no horror please", { mood: "هادئ", avoidTags: ["رعب"], language: "en" }],
  ["My daughter is 5 and loves animals", { childAges: [5], likes: [like("daughter", "حيوانات")], language: "en" }],
  ["budget 300 riyals", { budgetSar: 300, language: "en" }],
  ["ابي plan للعيال", { party: "family", wantsPlan: true, language: "ar" }],
  ["ولدي يحب anime", { likes: [like("son", "أنمي")], language: "ar" }],
  ["معي ربعي ونبي VR وألعاب", { party: "friends", likes: [like("friends", "واقع افتراضي"), like("friends", "ألعاب")] }],
  ["Bonjour, nous sommes une famille avec deux enfants", { language: "fr" }],
];
assert.equal(CORPUS.length, 30);
for (const [sentence, expected] of CORPUS) {
  const understood = understandMessage(sentence);
  for (const [key, value] of Object.entries(expected)) {
    if (key === "likes") {
      for (const item of value) assert.ok(understood.likes.some((like) => like.who === item.who && like.tag === item.tag), `${sentence}: expected like ${item.who}:${item.tag}, got ${JSON.stringify(understood.likes)}`);
    } else {
      assert.deepEqual(understood[key], value, `${sentence}: ${key}`);
    }
  }
}

// «معي عيالي» says who is coming; it is not an interest in children's activities.
assert.deepEqual(understandMessage("معي عيالي").likes, []);
// Interests with no tag are kept as the visitor's words, never mapped to something else.
assert.deepEqual(understandMessage("ولدي يحب الديناصورات").unmatched, ["الديناصورات"]);
assert.deepEqual(understandMessage("ولدي يحب الديناصورات").likes, []);
// Greetings carry no plan intent.
assert.equal(understandMessage("هلا والله").wantsPlan, false);

// Asking about an activity's price is not setting a budget for the entire visit.
for (const question of ["هل سعر العرض ٥٠ ريال؟", "هل سعر العرض بحدود ٥٠ ريال؟", "Is the show under 50 SAR?", "Is there a budget option for 50 SAR?", "عندي 20 شخص", "ميزانيتي 25.50 ريال", "My budget is 1,200,50 SAR", "ميزانيتي ١٬٢٠٠٬٥٠ ريال"]) {
  assert.equal(understandMessage(question).budgetSar, null, question);
}
for (const [message, sar] of [
  ["ميزانيتنا ١٬٥٠٠ ريال", 1500], ["Our budget is 1,500 SAR", 1500],
  ["عندنا 45 دقيقة، ميزانيتنا 200 ريال", 200], ["ميزانيتي 0 ريال", 0],
  ["نبي جولة بحدود 200 ريال", 200], ["ميزانيتنا 200، لا خلها ميزانيتنا 300", 300],
  ["Plan a visit under 200 SAR", 200], ["نبي جولة تحت ٢٠٠ ريال", 200],
  ["Our budget is 200 SAR. Is the show 50 SAR?", 200],
]) assert.equal(understandMessage(message).budgetSar, sar, message);
const budgetVisit = applyUnderstanding(null, understandMessage("ميزانيتنا 300 ريال")).preferences;
assert.equal(applyUnderstanding(budgetVisit, understandMessage("هل سعر العرض ٥٠ ريال؟")).preferences.budgetMaxCents, 30000);
assert.equal(understandMessage("ميزانيتي 0 ريال").wantsPlan, true);
assert.equal(understandMessage("Our budget is 200 SAR, but is the visit under 50 SAR?").budgetSar, 200);
for (const message of ["Budget: 200 SAR", "I only have 200 SAR"]) assert.equal(understandMessage(message).budgetSar, 200, message);
for (const message of ["My budget is 1،200،50 SAR", "My budget is 1, 200, 50 SAR"]) assert.equal(understandMessage(message).budgetSar, null, message);

for (const [message, minutes] of [
  ["عندنا ٢٫٥ ساعة", 150], ["I have 1.25 hours", 75], ["عندنا ثلاث ساعات", 180],
  ["We have three hours", 180], ["عندي ربع ساعة بس", 15],
  ["هل العرض مدته 30 دقيقة؟", null], ["What's on in the next 2 hours?", null],
  ["هل المشي يستغرق 20 دقيقة؟", null], ["عندنا 45 دقيقة، العرض مدته 30 دقيقة؟", 45],
  ["Does the show run for 2 hours?", null], ["هل العرض لمدة ساعتين؟", null],
  ["Plan a visit for two hours", 120], ["عندنا ساعتين، لا عندنا ساعة بس", 60],
  ["Is the tour for 2 hours?", null], ["We have 2 hours. Does the tour run until closing?", 120],
  ["We have only 20 minutes", 20], ["عندي بس ساعتين", 120],
]) assert.equal(understandMessage(message).availableMinutes, minutes, message);
for (const [message, minutes] of [
  ["We can stay 45 minutes", 45], ["نبي جولة 3 ساعات", 180], ["Only 45 minutes", 45],
  ["We have 2 hours but do we have 30 minutes before the show?", 120],
  ["Do we have 30 minutes before the show?", null],
]) assert.equal(understandMessage(message).availableMinutes, minutes, message);
assert.equal(understandMessage("Does the tour run until closing?").untilClosing, false);
assert.equal(understandMessage("نبي جولة لين يسكرون").untilClosing, true);
for (const message of ["We have 2 hours, but is the tour for 45 minutes?", "We have 2 hours, but does the tour run until closing?", "What can we do in 2 hours?"]) {
  const brief = understandMessage(message);
  assert.equal(brief.availableMinutes, 120, message);
  assert.equal(brief.untilClosing, false, message);
}
const knownVisit = applyUnderstanding(null, understandMessage("عندنا ساعتين")).preferences;
assert.equal(applyUnderstanding(knownVisit, understandMessage("هل العرض مدته 30 دقيقة؟")).preferences.availableMinutes, 120);
const priceQuestion = "Is the show 50 SAR and 30 minutes long?";
const inferred = mergeModelUnderstanding(priceQuestion, understandMessage(priceQuestion), {
  party: null, partySize: null, childAges: [], budgetSar: 50, availableMinutes: 30, mood: null, mobility: null,
  likes: [], unmatched: [], avoidTags: [],
});
assert.equal(inferred.budgetSar, null);
assert.equal(inferred.availableMinutes, null);

// Language: Saudi Arabic by default; a foreign word inside Arabic does not switch; a full message does.
assert.equal(detectReplyLanguage("هلا"), "ar");
assert.equal(detectReplyLanguage("ابي VR"), "ar");
assert.equal(detectReplyLanguage("where are the restrooms?"), "en");
assert.equal(detectReplyLanguage("ok", "en"), "en");
assert.equal(detectReplyLanguage("👍", "en"), "en");
assert.equal(detectReplyLanguage("تمام", "en"), "ar");
assert.equal(detectReplyLanguage("Où sont les toilettes s'il vous plaît"), "fr");
assert.equal(detectReplyLanguage("مجھے کھانا چاہیے کہاں ہے"), "ur");

// The model may add only what the visitor's words support.
const base = understandMessage("ولدي يموت على الطيارات");
const merged = mergeModelUnderstanding("ولدي يموت على الطيارات", { ...base, likes: [] }, {
  party: "family", partySize: null, childAges: [8], budgetSar: 500, availableMinutes: null, mood: null, mobility: null,
  likes: [{ who: "son", tag: "طيران", evidence: "الطيارات" }, { who: "son", tag: "رعب", evidence: "بيت الرعب" }, { who: "son", tag: "سيارات", evidence: "الطيارات" }],
  unmatched: ["كرة السلة"], avoidTags: [],
});
assert.deepEqual(merged.likes, [{ who: "son", tag: "طيران" }]);
assert.deepEqual(merged.childAges, [], "an age the visitor never said is dropped");
assert.equal(merged.budgetSar, null, "a budget the visitor never said is dropped");
assert.deepEqual(merged.unmatched, []);
assert.deepEqual(mergeModelUnderstanding("x", base, { not: "valid" }), base, "invalid model output is ignored");

// Applying: facts accumulate across messages; children imply a family; avoid removes a like.
let prefs = applyUnderstanding(null, understandMessage("معي عيالي")).preferences;
assert.equal(prefs.companions, "عائلة وأطفال");
// Infer, recommend, ask last: no «كم عمره؟»; a conditional recommendation by published minimum age.
assert.equal(followUpQuestion(prefs), null, "no age-limited option: nothing to ask");
const ageOptions = ageOptionsFrom([
  { id: "jumble", name: "جامبل", min_age: 3, type: "ride", tags: ["أطفال"], popularity: 5 },
  { id: "dome", name: "باتل دوم", min_age: 8, type: "game", tags: ["ألعاب"], popularity: 9 },
  { id: "tomb", name: "المغارة السوداء", min_age: 8, type: "horror", tags: ["رعب"], popularity: 10 },
  { id: "shoot", name: "ميدان الرماية", min_age: 16, type: "game", tags: [], popularity: 10 },
]);
assert.deepEqual(ageOptions, [{ name: "جامبل", minAge: 3 }, { name: "باتل دوم", minAge: 8 }], "lowest age first, never horror, never adult-only");
const conditional = followUpQuestion(prefs, "ar", ageOptions);
assert.ok(!/[؟?]/.test(conditional), "a recommendation, not a question");
assert.match(conditional, /إذا عمر أصغر طفل 3 سنين أو أكثر، أقدر أضيف «جامبل»، ومن 8 سنين «باتل دوم»/);
// Spoken budgets: «معي ميتين ريال».
assert.equal(understandMessage("معي ميتين ريال وأبي أستانس").budgetSar, 200);
assert.equal(understandMessage("عندنا خمسمية ريال").budgetSar, 500);
assert.equal(understandMessage("معي مية وخمسين ريال").budgetSar, 150);
assert.equal(understandMessage("معي ثلاث مية ريال").budgetSar, 300);
assert.equal(understandMessage("كم سعر الدخول؟ مية ريال؟").budgetSar, null, "a price question is not a budget");
const step = applyUnderstanding(prefs, understandMessage("ولدي عمره 6 ويحب الطيران"));
prefs = step.preferences;
assert.deepEqual(prefs.childAges, [6]);
assert.equal(prefs.youngestChildAge, 6);
assert.equal(prefs.partySize, 3);
assert.deepEqual(decodeLikes(prefs.likes), [{ who: "son", tag: "طيران" }]);
assert.ok(step.changed.includes("youngestChildAge") && step.changed.includes("likes"));
assert.equal(followUpQuestion(prefs, "ar", ageOptions), null, "ages known: no conditional");
prefs = applyUnderstanding(prefs, understandMessage("بدون طيران")).preferences;
assert.deepEqual(prefs.likes, []);
assert.deepEqual(prefs.avoidTags, ["طيران"]);
assert.equal(applyUnderstanding(null, understandMessage("لين يسكرون"), 200).preferences.availableMinutes, 200);
assert.equal(applyUnderstanding(null, understandMessage("نبي شي رخيص")).preferences.budgetMaxCents, 10000);

// Assumptions are listed while they are in force, and disappear once the visitor says otherwise.
assert.equal(assumptionLine(planAssumptions(null)), "افترضت: 3 ساعات · بدون رعب · ميزانية متوسطة · بدون أطفال صغار");
assert.equal(assumptionLine(planAssumptions(prefs)), "افترضت: 3 ساعات · ميزانية متوسطة");
assert.deepEqual(planAssumptions(null).map((item) => item.message), ["عندي ساعة بس", "نحب الرعب", "أبي شي رخيص", "معي عيالي"]);
// A sentence that describes the whole visit builds the plan; a question about one thing stays a question.
assert.equal(describesVisit(understandMessage("معي عائلتي ونبي ألعاب ومسرحية وعشاء لمدة ثلاث ساعات")), true);
assert.equal(describesVisit(understandMessage("حنا شباب وعندنا ساعتين")), true);
assert.equal(describesVisit(understandMessage("معي عائلتي، وين المطاعم؟")), false);
assert.equal(describesVisit(understandMessage("أبي مطعم")), false);
assert.equal(describesVisit(understandMessage("وين دورات المياه؟")), false);
// The call's voice passes the visitor's request on in the third person, with numbers in words.
{
  const relayed = understandMessage("الزائر معه زوجته وطفل عمره ست سنوات يحب الحيوانات، والوقت المتبقي ساعتين تقريبًا. يبغى مسار مناسب للعمر.");
  assert.equal(relayed.party, "family", "«معه زوجته وطفل» is a family");
  assert.deepEqual(relayed.childAges, [6], "«عمره ست سنوات» is 6");
  assert.equal(relayed.availableMinutes, 120, "«الوقت المتبقي ساعتين» is the visit time");
  const spoken = understandMessage("معي زوجتي وولدي عمره ست سنين ويحب الحيوانات، وعندنا ساعتين.");
  assert.deepEqual(spoken.childAges, [6], "an age said in words");
  assert.equal(spoken.availableMinutes, 120);
  assert.deepEqual(understandMessage("عنده بنت عمرها ثلاث وولد سبع سنين").childAges, [3, 7]);
  assert.equal(understandMessage("عنده ساعة ونص بس").availableMinutes, 90, "third-person time");
  assert.deepEqual(understandMessage("my son is six years old and we have two hours").childAges, [6]);
  // Filler words between the claim and the time (found in a real call: «عندنا وقت حوالي ساعتين»).
  for (const [sentence, minutes] of [["وعندنا وقت حوالي ساعتين", 120], ["عندنا تقريبًا ساعة ونص", 90], ["عندنا حوالي 3 ساعات", 180], ["we have about two hours", 120]]) {
    assert.equal(understandMessage(sentence).availableMinutes, minutes, sentence);
  }
  assert.equal(understandMessage("عندنا وقت للعشاء").availableMinutes, null);
  // Number words that are not ages stay out.
  assert.deepEqual(understandMessage("عندنا ثلاث ساعات").childAges, [], "hours are not an age");
  assert.deepEqual(understandMessage("زرنا المكان قبل ثلاث سنوات").childAges, [], "years ago is not a child");
  assert.equal(understandMessage("زرنا المكان قبل ثلاث سنوات").party, null);
}
{
  // A message that names an activity keeps only the hard facts (party, ages, time), not new likes or budget.
  const { hardFactsOnly } = await import("./visitor-understanding.ts");
  const named = hardFactsOnly(understandMessage("معي ولدي عمره 6 ويحب الحيوانات، عندنا ساعتين وميزانيتنا 200 ريال، احسب من «تجربة الزرافات»"));
  assert.deepEqual(named.childAges, [6]);
  assert.equal(named.availableMinutes, 120);
  assert.equal(named.party, "family");
  assert.deepEqual(named.likes, []);
  assert.equal(named.budgetSar, null);
}
// Live call: «أعمارهم ثمان وعشر» kept only the first age.
assert.deepEqual(understandMessage("عيالي أعمارهم ثمان وعشر").childAges, [8, 10]);
assert.deepEqual(understandMessage("أعمارهم 8 و10 سنوات").childAges, [8, 10]);
// Live call: «أصغرهم ثمان، والكبير عشر. بس الزرافات لا، شافوها المرة اللي فاتت»: ages kept, no «no animals», no giraffe like.
{
  const u = understandMessage("أصغرهم ثمان، والكبير عشر. بس الزرافات لا، شافوها المرة اللي فاتت، أبي شي ثاني يلعبون فيه.");
  assert.deepEqual(u.childAges, [8, 10]);
  assert.deepEqual(u.avoidTags, [], "already seen is not a dislike");
  assert.ok(!u.likes.some((like) => like.tag === "حيوانات"), "«الزرافات لا» is not a like");
  assert.deepEqual(understandMessage("ما نبي حيوانات، أبي ألعاب").avoidTags, ["حيوانات"], "a real dislike still avoids");
  assert.deepEqual(understandMessage("الكبير ثلاث ساعات يمشي").childAges, [], "hours are not ages");
}
{
  // A question about the event is not a request to plan the visit (live call: «وش أقوى لعبة إثارة؟» built 8 stops).
  for (const question of ["طيب وش أقوى لعبة إثارة عندكم للشباب؟", "وش أحسن شي للعيال؟", "وين ألقى شي يخوف؟", "كم سعر لعبة الأطفال"]) {
    assert.equal(understandMessage(question).wantsPlan, false, question);
  }
  for (const request of ["معي عيالي ونحب الألعاب والحيوانات", "رتب لي جولة", "وش أسوي؟", "إحنا عائلة ومعنا ثلاث ساعات، وش تنصحنا؟"]) {
    assert.equal(understandMessage(request).wantsPlan, true, request);
  }
}
console.log("visitor understanding: 30-sentence corpus and all assertions passed");

{
  // Infer, recommend, ask last: time and budget said back once, never asked for.
  const { notedFacts } = await import("./conversation-plan.ts");
  const said = understandMessage("أنا وزوجتي بس، باقي لنا ساعة ومعي ميتين ريال");
  const { changed } = applyUnderstanding(null, said);
  const line = notedFacts(changed, said, { youngestChildAge: null, partySize: 2 }, "ar");
  assert.match(line, /إن وقتكم ساعة/);
  assert.match(line, /إن ميزانيتكم 200 ريال/);
  assert.ok(!/[؟?]/.test(line));
  console.log("infer-first: time and budget read back");
}

{
  // Live call: «وش أرخص لعبة للعيال؟» with a plan already made became «سجّلت إن عيالك يحبون الألعاب»
  // and a new proposal. A question is answered; only a hard fact inside it re-plans.
  const { conversationPlanIntent } = await import("./conversation-plan.ts");
  const question = understandMessage("وش أرخص لعبة للعيال؟");
  assert.equal(question.wantsPlan, false);
  assert.equal(conversationPlanIntent({ intent: "search", understood: question, changed: ["likes"], hasPlan: true, categoryRequest: false }), null);
  const withTime = understandMessage("وش أرخص لعبة؟ عندنا ساعتين");
  assert.equal(conversationPlanIntent({ intent: "search", understood: withTime, changed: ["likes", "availableMinutes"], hasPlan: true, categoryRequest: false }), "profile");
  const statement = understandMessage("عيالي يحبون الألعاب");
  assert.equal(conversationPlanIntent({ intent: "search", understood: statement, changed: ["likes"], hasPlan: true, categoryRequest: false }), statement.wantsPlan ? "profile" : null);
  console.log("a question with a plan is answered, not re-planned");
}
