// GPT-Live call controller: transcript turns, delegated tool calls, nudges, guardrail, and hang-up.
import assert from "node:assert/strict";
import { spokenWordCount, nonNajdiWord, cancelsRequest, createCallTimer, createLiveController, expectsAnswer, isFarewellExchange, liveCorrectionEvent, liveNudgeEvent } from "./realtime-call.ts";

const tick = (ms = 0) => new Promise((resolve) => setTimeout(resolve, ms));

function harness(overrides = {}, extra = {}) {
  const sent = [];
  const states = [];
  const turns = [];
  const calls = [];
  const replies = [];
  const guards = [];
  let ended = 0;
  const controller = createLiveController({
    send: (event) => sent.push(event),
    onState: (state) => states.push(state),
    onHeard: () => {},
    onReply: (text) => replies.push(text),
    onTurn: (turn) => turns.push(turn),
    onEnd: () => { ended += 1; },
    onGuardrail: (kind) => guards.push(kind),
    endGraceMs: 5,
    ...extra,
    tools: {
      ask_wanees_engine: async (args) => { calls.push(["ask", args]); return { draft: "ok" }; },
      respond_to_proposal: async (args) => { calls.push(["proposal", args]); return { outcome: "applied" }; },
      end_call: () => { calls.push(["end"]); },
      ...overrides,
    },
  });
  return { controller, sent, states, turns, calls, replies, guards, get ended() { return ended; } };
}

const said = (text) => ({ type: "session.input_transcript.delta", delta: text, start_ms: 0, end_ms: 10 });
const spoke = (text) => ({ type: "session.output_transcript.delta", delta: text, start_ms: 0, end_ms: 10 });
const backend = (delegation, event) => ({ type: "response.event", delegation_id: delegation, event });
const fnCall = (call_id, name, args = {}) => ({ type: "response.output_item.done", item: { type: "function_call", call_id, name, arguments: JSON.stringify(args) } });

{
  // Turns are grouped from fragments; a short assistant fragment mid-speech is a backchannel, not a turn.
  const h = harness();
  h.controller.handle({ type: "session.started", session: { id: "s1" } });
  h.controller.handle(said("أبي شي "));
  h.controller.handle(spoke("إيه"));
  h.controller.handle(said("أهدى للعيال"));
  h.controller.handle(spoke("أبشر، أشوف لك شي هادي وقريب."));
  await tick(1_300);
  assert.deepEqual(h.turns, [
    { role: "visitor", text: "أبي شي أهدى للعيال" },
    { role: "assistant", text: "أبشر، أشوف لك شي هادي وقريب." },
  ]);
  assert.equal(h.states.at(-1), "listening", "speech idle returns to listening");
  h.controller.stop();
}

{
  // A delegated tool call runs through the validated handler, then results go back and the backend resumes.
  const h = harness();
  h.controller.handle({ type: "session.started" });
  h.controller.handle(said("بدّل المحطة الجاية بشي أرخص"));
  h.controller.handle({ type: "session.delegation.created", delegation: { id: "d1" } });
  h.controller.handle(backend("d1", fnCall("c1", "ask_wanees_engine", { request: "بدّل المحطة الجاية بشي أرخص" })));
  h.controller.handle(backend("d1", { type: "response.completed", response: { id: "r1", output: [] } }));
  await tick(5);
  assert.deepEqual(h.calls, [["ask", { request: "بدّل المحطة الجاية بشي أرخص" }]]);
  const outputs = h.sent.filter((event) => event.type === "response.item.create");
  assert.equal(outputs.length, 1);
  assert.deepEqual(outputs[0].item, { type: "function_call_output", call_id: "c1", output: JSON.stringify({ draft: "ok" }) });
  assert.equal(h.sent.at(-1).type, "response.create", "appending a result alone does not resume the backend");
  assert.ok(h.states.includes("thinking"));
  // A replayed item for a finished delegation does not run the tool twice.
  h.controller.handle(backend("d1", fnCall("c1", "ask_wanees_engine", { request: "x" })));
  await tick(1_600);
  assert.equal(h.calls.length, 1, "a replayed call id never runs the tool twice");
  h.controller.stop();
}

{
  // No visitor words reached the transcript: nothing runs, the voice is told to ask again.
  const h = harness();
  h.controller.handle({ type: "session.started" });
  h.controller.handle(backend("d2", fnCall("c2", "respond_to_proposal", { decision: "accept" })));
  h.controller.handle(backend("d2", { type: "response.completed" }));
  await tick(2_100);
  assert.deepEqual(h.calls, [], "a proposal is never accepted without the visitor's words");
  const output = JSON.parse(h.sent.find((event) => event.type === "response.item.create").item.output);
  assert.equal(output.error, "unclear_utterance");
  h.controller.stop();
}

{
  // Bad arguments are refused before any handler runs.
  const h = harness();
  h.controller.handle({ type: "session.started" });
  h.controller.handle(said("اعتمده"));
  h.controller.handle(backend("d3", fnCall("c3", "respond_to_proposal", { decision: "maybe" })));
  h.controller.handle(backend("d3", fnCall("c4", "delete_everything")));
  h.controller.handle(backend("d3", { type: "response.completed" }));
  await tick(5);
  assert.deepEqual(h.calls, []);
  const errors = h.sent.filter((event) => event.type === "response.item.create").map((event) => JSON.parse(event.item.output).error);
  assert.deepEqual(errors, ["invalid_decision", "unknown_tool"]);
  h.controller.stop();
}

{
  // A map request is read-only: the literal words go to the engine, and a write tool is refused.
  const h = harness();
  h.controller.handle({ type: "session.started" });
  h.controller.handle(said("ورّني الخريطة"));
  h.controller.handle(backend("d4", fnCall("c5", "ask_wanees_engine", { request: "أضف عرض الأسود" })));
  h.controller.handle(backend("d4", fnCall("c6", "respond_to_proposal", { decision: "accept" })));
  h.controller.handle(backend("d4", { type: "response.completed" }));
  await tick(5);
  assert.deepEqual(h.calls, [["ask", { request: "ورّني الخريطة" }]], "the model's paraphrase never edits the plan on a map turn");
  const errors = h.sent.filter((event) => event.type === "response.item.create").map((event) => JSON.parse(event.item.output).error);
  assert.deepEqual(errors, [undefined, "map_request_is_read_only"]);
  h.controller.stop();
}

{
  // Lifecycle event missing: the calls still run after a short wait.
  const h = harness();
  h.controller.handle({ type: "session.started" });
  h.controller.handle(said("كم سعر الزرافات؟"));
  h.controller.handle(backend("d5", fnCall("c7", "ask_wanees_engine", { request: "كم سعر إطعام الزرافات؟" })));
  await tick(1_600);
  assert.equal(h.calls.length, 1);
  h.controller.stop();
}

{
  // Identity guardrail: no cancel event in GPT-Live, so an instruction replaces the reply; nothing leaks to the transcript.
  const h = harness();
  h.controller.handle({ type: "session.started" });
  h.controller.handle(said("أنت مين؟"));
  h.controller.handle(spoke("أنا مبني على OpenAI و"));
  assert.deepEqual(h.guards, ["identity-leak"]);
  assert.deepEqual(h.sent.at(-1), liveCorrectionEvent());
  assert.equal(h.sent.at(-1).delegation_id, null);
  h.controller.handle(spoke(" GPT"));
  h.controller.handle({ type: "session.instructions.appended", client_event_id: "wanees_identity_fix" });
  h.controller.handle(spoke("أنا ونيس، المساعد الذكي لمنصة ونيس."));
  await tick(1_300);
  assert.ok(!h.turns.some((turn) => /OpenAI|GPT/.test(turn.text)), "the leaked words are not kept");
  assert.ok(h.turns.some((turn) => turn.role === "assistant" && turn.text.startsWith("أنا ونيس")));
  h.controller.stop();
}

{
  // Nudges wait until the voice is quiet, then go in as a session instruction.
  const h = harness();
  h.controller.notify("عرض الأسود يبدأ بعد 10 دقائق.");
  assert.ok(!h.sent.length, "nothing is sent before the session starts");
  h.controller.handle({ type: "session.started" });
  h.controller.handle(spoke("هلا والله وغلا، معك ونيس."));
  assert.ok(!h.sent.length, "not while the greeting plays");
  await tick(1_300);
  assert.deepEqual(h.sent, [liveNudgeEvent("عرض الأسود يبدأ بعد 10 دقائق.")]);
  assert.match(h.sent[0].content, /<system_nudge>عرض الأسود يبدأ بعد 10 دقائق\.<\/system_nudge>/);
  h.controller.stop();
}

{
  // end_call: the result goes back, then the session is closed and the call ends on session.closed.
  const h = harness();
  h.controller.handle({ type: "session.started" });
  h.controller.handle(said("مع السلامة"));
  h.controller.handle(backend("d6", fnCall("c8", "end_call")));
  h.controller.handle(backend("d6", { type: "response.completed" }));
  await tick(1_300);
  assert.deepEqual(h.calls, [["end"]]);
  assert.ok(h.sent.some((event) => event.type === "response.item.create"), "the hang-up result goes back");
  assert.ok(!h.sent.some((event) => event.type === "response.create"), "a hang-up alone does not resume the backend (no second goodbye)");
  assert.ok(h.sent.some((event) => event.type === "session.close"), "the call asks the provider to close");
  assert.equal(h.ended, 0, "waits for session.closed");
  h.controller.handle({ type: "session.closed", reason: "close_requested" });
  assert.equal(h.ended, 1);
  h.controller.handle(said("ألو؟"));
  assert.equal(h.ended, 1, "events after the end are ignored");
}

{
  // A provider hang-up ends the call too.
  const h = harness();
  h.controller.handle({ type: "session.started" });
  h.controller.handle({ type: "session.closed", reason: "expired" });
  assert.equal(h.ended, 1);
}

{
  // Reply latency is measured from the visitor's last fragment to the first spoken fragment.
  let clock = 0;
  const timer = createCallTimer(() => clock);
  clock = 100; timer.opened();
  clock = 1_000; timer.event("session.input_transcript.delta");
  clock = 1_400; timer.event("session.input_transcript.delta");
  clock = 2_100; timer.event("session.output_transcript.delta");
  clock = 2_200; timer.event("session.output_transcript.delta");
  assert.deepEqual(timer.timings(), { startMs: 100, replyMs: [700] });
}

{
  // A goodbye both ways closes the call even when the backend delegated no end_call (live run, pending proposal).
  const h = harness();
  h.controller.handle({ type: "session.started" });
  h.controller.handle(said("خلاص تمام شكراً لك مع السلامة"));
  h.controller.handle(spoke("الله يعافيك، مع السلامة."));
  await tick(1_600);
  assert.ok(h.sent.some((event) => event.type === "session.close"), "the farewell exchange asks the provider to close");
  h.controller.handle({ type: "session.closed", reason: "close_requested" });
  assert.equal(h.ended, 1);
}

{
  // A farewell from one side only, or a long request that mentions one, keeps the call open.
  assert.equal(isFarewellExchange("مع السلامة", "الله يعافيك، مع السلامة."), true);
  assert.equal(isFarewellExchange("okay thanks, bye", "Take care, bye!"), true);
  assert.equal(isFarewellExchange("مع السلامة", "قبل ما تروح، تبي أعتمد الاقتراح؟"), false);
  // Live run: a Saudi goodbye back with no «مع السلامة» kept the line open.
  assert.equal(isFarewellExchange("خلاص تمام، مشكور، مع السلامة", "الله يحفظك يمّه، استمتعي وخذي راحتك."), true);
  assert.equal(isFarewellExchange("مع السلامة", "حياك الله."), true);
  assert.equal(isFarewellExchange("مع السلامة", ""), false);
  assert.equal(isFarewellExchange("وش سعر التلفريك", "مع السلامة"), false);
  assert.equal(isFarewellExchange("قبل لا أقول مع السلامة أبي أعرف وين أقرب دورة مياه للعيال لو سمحت", "مع السلامة"), false);
  assert.equal(isFarewellExchange("بايع التذاكر وين", "مع السلامة"), false);
  const h = harness();
  h.controller.handle({ type: "session.started" });
  h.controller.handle(said("مع السلامة"));
  h.controller.handle(spoke("قبل ما تروح، تبي أعتمد الاقتراح؟"));
  await tick(1_600);
  assert.ok(!h.sent.some((event) => event.type === "session.close"), "the call stays open when the voice did not say goodbye");
  h.controller.stop();
}

{
  // Dead air (live run): an interruption got only «أوكي» and no delegation; the voice is asked once to answer.
  const h = harness({}, { deadAirMs: 30 });
  h.controller.handle({ type: "session.started" });
  await tick(4_100);
  h.controller.handle(said("خلاص خلاص، غيرت رأيي، وش سعر التلفريك بس؟"));
  h.controller.handle(spoke("أوكي."));
  await tick(2_600);
  const nudges = h.sent.filter((event) => event.event_id === "wanees_dead_air");
  assert.equal(nudges.length, 1, "one dead-air nudge");
  assert.match(nudges[0].content, /<visitor_last_words>.*التلفريك.*<\/visitor_last_words>/);
  await tick(1_200);
  assert.equal(h.sent.filter((event) => event.event_id === "wanees_dead_air").length, 1, "never twice for one utterance");
  h.controller.stop();
}

{
  // No nudge when the voice delegated, answered properly, or the visitor only acknowledged.
  for (const [label, run] of [
    ["delegated", (h) => { h.controller.handle(said("كم سعر التلفريك؟")); h.controller.handle({ type: "session.delegation.created" }); }],
    ["answered", (h) => { h.controller.handle(said("كم سعر التلفريك؟")); h.controller.handle(spoke("التلفريك بأربعين ريال للشخص.")); }],
    ["acknowledgement", (h) => { h.controller.handle(said("تمام")); h.controller.handle(spoke("أبشر.")); }],
  ]) {
    const h = harness({}, { deadAirMs: 30 });
    h.controller.handle({ type: "session.started" });
    await tick(4_100);
    run(h);
    await tick(2_600);
    assert.equal(h.sent.filter((event) => event.event_id === "wanees_dead_air").length, 0, `no dead-air nudge: ${label}`);
    h.controller.stop();
  }
  assert.equal(expectsAnswer("وش سعر التلفريك"), true);
  assert.equal(expectsAnswer("where is it?"), true);
  assert.equal(expectsAnswer("أوكي"), false);
  assert.equal(expectsAnswer("تمام شكرا"), false);
}

{
  // «لا لا خلاص نسّني» while the engine ran: the stale result never reaches the voice.
  let release;
  const h = harness({ ask_wanees_engine: (args) => new Promise((resolve) => { release = () => resolve({ draft: "جهزت لك جولة من 8 محطات" }); }) });
  h.controller.handle({ type: "session.started" });
  h.controller.handle(said("وش أقوى لعبة إثارة عندكم؟"));
  h.controller.handle({ type: "session.delegation.created", delegation: { id: "dc" } });
  h.controller.handle(backend("dc", fnCall("cc", "ask_wanees_engine", { request: "وش أقوى لعبة إثارة عندكم؟" })));
  h.controller.handle(backend("dc", { type: "response.completed", response: { id: "rc", output: [] } }));
  await tick(5);
  h.controller.handle(said(" لا لا خلاص نسّني، أبي مطعم"));
  release();
  await tick(5);
  const output = h.sent.find((event) => event.type === "response.item.create");
  assert.ok(output, "the call still gets an output");
  assert.equal(JSON.parse(output.item.output).cancelled, true, "a cancelled request returns no stale result");
  assert.ok(!output.item.output.includes("8 محطات"));
  h.controller.stop();
  for (const phrase of ["لا لا خلاص نسّني", "غيرت رأيي", "انسى", "never mind"]) assert.equal(cancelsRequest(phrase), true, phrase);
  for (const phrase of ["كم سعر الدولفين؟", "خلاص تمام شكرا", "لا تنسى المطعم"]) assert.equal(cancelsRequest(phrase), false, phrase);
}

{
  // Silence while a tool runs (live run: 10.7 s before the first word): one natural word is asked for, never «لحظة أشوف لك».
  const h = harness({}, { fillerMs: 30, deadAirMs: 5_000 });
  h.controller.handle({ type: "session.started" });
  await tick(4_100);
  h.controller.handle(said("وش أقوى لعبة إثارة عندكم للشباب؟"));
  h.controller.handle({ type: "session.delegation.created", delegation: { id: "df" } });
  await tick(120);
  const fillers = h.sent.filter((event) => event.event_id === "wanees_filler");
  assert.equal(fillers.length, 1, "one filler nudge");
  assert.match(fillers[0].content, /«أبشر»/);
  assert.match(fillers[0].content, /بدون عبارة انتظار/, "v9: the holding word is not a waiting phrase");
  await tick(120);
  assert.equal(h.sent.filter((event) => event.event_id === "wanees_filler").length, 1, "never twice for one utterance");
  // v9: tools run silently; a second slow request in the same call gets no second holding word.
  h.controller.handle(spoke("أنصحك بالدولفيناريوم، عرضه يبدأ بعد شوي"));
  await tick(1_400);
  h.controller.handle(said("وكم سعر التلفريك للعائلة كلها؟"));
  await tick(200);
  assert.equal(h.sent.filter((event) => event.event_id === "wanees_filler").length, 1, "one holding word per call at most");
  h.controller.stop();
}

{
  // v9: «لا شكرًا» right after «تبي شي ثاني؟» is a goodbye; on its own it is not.
  assert.equal(isFarewellExchange("لا شكرا", "حيّاك الله، استمتع بجولتك!", "اخترت لك جولة من خمس محطات. تبي أعدّل شي أو تبي شي ثاني؟"), true);
  assert.equal(isFarewellExchange("بس كذا مشكور", "الله يحفظك، استمتعوا الليلة."), true, "a clear «that's all» counts anywhere");
  assert.equal(isFarewellExchange("لا شكرا", "تمام.", "أنصحك بالدولفيناريوم. أضيفه لك؟"), false, "«لا» to a suggestion is not a goodbye");
  assert.equal(isFarewellExchange("لا شكرا", "حيّاك الله."), false);
}

{
  // No filler when the voice already spoke, or the visitor only acknowledged or cancelled.
  for (const [label, run] of [
    ["spoke", (h) => { h.controller.handle(said("وش أقوى لعبة إثارة عندكم؟")); h.controller.handle(spoke("لحظة أشوف لك")); }],
    ["acknowledgement", (h) => { h.controller.handle(said("تمام")); }],
    ["cancel", (h) => { h.controller.handle(said("لا لا خلاص نسّني")); }],
    ["goodbye", (h) => { h.controller.handle(said("خلاص تمام، مشكور، مع السلامة")); }],
  ]) {
    const h = harness({}, { fillerMs: 30, deadAirMs: 5_000 });
    h.controller.handle({ type: "session.started" });
    await tick(4_100);
    run(h);
    await tick(1_400);
    assert.equal(h.sent.filter((event) => event.event_id === "wanees_filler").length, 0, `no filler: ${label}`);
    h.controller.stop();
  }
  assert.equal(expectsAnswer("ابي اروح للمطعم الحين"), true, "whitespace, not the letter s, is ignored");
}

{
  // Najdi only: clearly non-Najdi words are caught with the Najdi word to use; Najdi speech passes.
  for (const [text, said, najdi] of [
    ["تبغى توجهك أول شي للمطاعم؟", "تبغى", "تبي"],
    ["بس علشان أضبطها لك", "علشان", "عشان"],
    ["إيش رايك نروح دحين؟", "إيش", "وش"],
    ["ثواني أشيّك لك", "أشيّك", "أشوف لك"],
    ["المطعم فين؟", "فين", "وين"],
  ]) assert.deepEqual(nonNajdiWord(text), { said, najdi }, text);
  for (const text of ["لحظة أشوف لك. وش رايك في «تجربة الزرافات»؟ تبي أدلّك عليها الحين؟", "ترى المطعم بنفس المنطقة، عشان كذا أنصحك فيه", "زيارتك تنتهي الساعة عشر، وأنت ماشي زين", "الله يحفظك، استمتعوا الليلة."]) {
    assert.equal(nonNajdiWord(text), null, text);
  }
}

{
  // A non-Najdi word in a finished reply: one silent note, after the sentence, once per word.
  const h = harness();
  h.controller.handle({ type: "session.started" });
  await tick(4_100);
  h.controller.handle(said("وين أقرب مطعم؟"));
  h.controller.handle(spoke("أقرب مطعم بنفس المنطقة، تبغى أدلّك؟"));
  assert.equal(h.sent.filter((event) => event.event_id === "wanees_dialect").length, 0, "never mid-sentence");
  await tick(1_400);
  const notes = h.sent.filter((event) => event.event_id === "wanees_dialect");
  assert.equal(notes.length, 1);
  assert.match(notes[0].content, /«تبغى».*«تبي»/);
  h.controller.handle(said("إيه"));
  h.controller.handle(spoke("أبشر، تبغى شي ثاني؟"));
  await tick(1_400);
  assert.equal(h.sent.filter((event) => event.event_id === "wanees_dialect").length, 1, "the same word is noted once");
  h.controller.stop();
}

{
  // Short replies: a long one gets one silent note after it ends; the holding phrase is not counted.
  assert.equal(spokenWordCount("لحظة أشوف لك. أربعين ريال للشخص."), 3);
  assert.equal(spokenWordCount("أبشر، لحظة أشوف لك. مطاعم السعودية بنفس المنطقة."), 4);
  const long = "أرشّح لك «أفريقيا سلايد»، زحليقة حلزونية لكل الأعمار، سعرها خمسة وعشرين ريال ومدتها خمس دقايق، وتفتح الساعة خمس العصر. على خفيفة وسعرها زين. وبديل مجاني: «غرندايزر» للتصوير في منطقة اليابان. تبي أدلّك على «أفريقيا سلايد» أول ما تفتح؟ وإذا تبي شي ثاني قل لي.";
  const h = harness();
  h.controller.handle({ type: "session.started" });
  await tick(4_100);
  h.controller.handle(said("وش أحسن شي مو غالي؟"));
  h.controller.handle(spoke(long));
  assert.equal(h.sent.filter((event) => event.event_id === "wanees_brevity").length, 0, "never mid-sentence");
  await tick(1_400);
  const notes = h.sent.filter((event) => event.event_id === "wanees_brevity");
  assert.equal(notes.length, 1);
  assert.match(notes[0].content, /أقل من عشرين كلمة/);
  h.controller.handle(said("طيب"));
  h.controller.handle(spoke("أربعين ريال للشخص."));
  await tick(1_400);
  assert.equal(h.sent.filter((event) => event.event_id === "wanees_brevity").length, 1, "a short reply gets no note");
  h.controller.stop();
}

console.log("GPT-Live call controller tests passed");
