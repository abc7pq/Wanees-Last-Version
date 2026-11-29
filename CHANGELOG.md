# Changelog

All notable changes to WANEES. Dates are in Asia/Riyadh time.


## redesign-ux (نسخة العمل «s») — 2026-11-27

- تجربة الزائر الجديدة: «ابدأ مع ونيس» (شات / مكالمة)، شات ببطاقات مصوّرة وبطاقة خطة، مكالمة ملء الشاشة بواجهة تتغير حسب رد المحرك (بطاقات، مقارنة، محطات، خريطة ومسار، تأكيد الحفظ، اقتراح التعديل)، وتوجيه داخل المكالمة على خريطة الموقع. التفاصيل: `docs/REDESIGN_UX.md`.
- شريط التنقل: «الرئيسية، مساري، الخريطة، حولي، أنا».
- شخصية ونيس `wanees-agent-v8`: الاقتراح أولًا، أقل أسئلة ممكنة، مبادرة من بيانات المحرك، وصوت أنثوي سعودي (الافتراضي المؤقت `marin`).
- الدفعة الثانية: مطابقة البداية ومساري وقائمة المحطة ودلّني والخريطة وحولي وأنا والتقييم للمرجع؛ نية المقارنة «قارن بين X و Y» في المحرك؛ اختيار مخرج الصوت في المكالمة الحية؛ تباين أسماء المحطات على الخريطة 4.5:1.
- موجات المكالمة من الصوت الفعلي (`audio-meter.ts`)، وقياس زمن البدء والرد (`createCallTimer`). خطة التقييم: `docs/VOICE_EVALUATION.md`.
- الدفعة الثالثة (التصميم المعتمد بعشر حالات): شاشة مكالمة جديدة (`CallScreen.tsx`، `call.css`) بحالات الاستماع والتخطيط واقتراح الخطة وعرض الفعالية والمقارنة والتوجيه وتأكيد الحفظ والتعديل، شريط تحكم موحّد، تصغير المكالمة مع شريط رجوع، موافقة صوتية، أداة `confirm_plan`، و«مساري» بخط زمني. التأكيد يظهر بعد قراءة الخطة من قاعدة البيانات فقط.
- وصف الزيارة («معي عائلتي ونبي ألعاب ومسرحية وعشاء لثلاث ساعات») يبني الخطة قبل وجود مسار بدل البحث عن مطاعم (`describesVisit`).
- اختبار متصفح جديد للمكالمة الكاملة: `tests/ui/call-flow.spec.mjs`.
- نسخة تجربة على GitHub Codespaces (`.devcontainer/`): تُفتح من الجوال بقاعدة بيانات تجريبية خاصة، وتسحب آخر `main` عند كل فتح. الخطوات في `.devcontainer/README.md`.
- الوقت للزائر بنظام 12 ساعة («7:00 م») في كل مكان يقرؤه أو يسمعه: مساري، المكالمة، ردود ونيس، التنبيهات، الخريطة واللوحة العامة (`app/lib/clock-format.ts`). الحساب الداخلي يبقى بالدقائق، ولوحة المنظّم تبقى 24 ساعة.
- زرّا «احذف بيانات زيارتي» و«اربط بشاشة» في صفحة «أنا» كان نصهما أبيض على أبيض (قاعدة `.visitor-plan .cta` العامة)؛ صار بلون العلامة.

## Unreleased

### Persona v10: experience first (2026-11-30)

- In a call the plan turn ends with «أعتمده لك؟» instead of the closing question (`ADOPT_QUESTION`); the closing question comes later.
- The call shows the schedule first; adopting it (a tap on «اعتمد المسار وورّني على الخريطة», a spoken «تمام», or confirm_plan) replaces the schedule with the route on the map. The guide asks «أعتمده لك؟» once after the plan.
- `wanees-agent-v10`: the v9 flow as one fixed sequence with no clarification questions inside it (infer → pick → schedule on screen → one adoption question → the map by itself → one extra pick → one closing question → goodbye); no waiting filler («لحظة أشوف لك») or announced internal actions on any channel, text included; every zone treated as a whole world (activities, food, cafés, shops, photo corners) combined from the data only, with the visitor's remaining money and time in view; an inferred detail marked in one word; natural closing phrases («يعطيك العافية», «مع السلامة») end the conversation. Facts still come only from the engine.
- «ولدي مهووس بالطيارات» now finds the activities tagged «طيران» (the live eval's aviation-child persona on Boulevard World used to get «غرندايزر»): the search maps the visitor's plane words to the catalog tag. The eval's Al Baik check now flags only a placed «البيك في منطقة…», not a reply that says it is not here.
- `app/lib/agent-persona-test.mjs` checks every v10 rule on all three channels; the live eval's v9 behaviour checks (filler, preference questions, «ما أعرف», immersion, one closing question) still apply.

### A tidier «مساري» and a smaller visitor page (2026-11-30)

- «مساري»: each stop now shows its zone, length and price under its time; what WANEES said and assumed sits in one note under the title (with the mascot) instead of a stray paragraph above it; the offers fold sits after the plan's actions; the stop's «خيارات» button looks like a button.
- `app/app/demo/page.tsx` split without changing behaviour: shared types in `app/app/demo/types.ts`, the session requests in `app/lib/visitor-session.ts`, formatting helpers in `app/lib/visitor-format.ts`, `Icon` and `StartScene` in `app/components/`, and the schedule in `app/components/ItineraryPanel.tsx` (the page keeps the state and passes it down).

### Access code for the demo page (2026-11-29)

- `/e/boulevard-world-demo` can sit behind an access code: set `WANEES_DEMO_ACCESS_CODE` in the visitor app's environment and the page redirects to `/demo-access` («أدخل رمز الدخول») until the code is entered. The browser keeps a hash of the code in an HttpOnly cookie for 30 days; changing the code signs every browser out. Ten tries per address per minute. With no code set there is no gate (local development, CI). `WANEES_DEMO_ACCESS_EVENTS` lists other slugs to gate. Only the pages are gated, not the APIs (`app/lib/demo-access.ts`, `app/middleware.ts`).

### The guide decides: persona v9 (2026-11-29)

- `wanees-agent-v9`: an experienced local guide who infers, decides, recommends, executes, lets the visitor change it, and closes. The first visit request builds and saves the plan as the guide's choice with its reason («اخترت لك جولة من 5، أولها «…» لأنها تناسب وقتك وميزانيتك»), never «وش تفضل؟». A change to a visit that has started is still a proposal the visitor approves.
- One extra pick after the plan that fits the time and the group's money left, near where the plan ends, said with its reason («وباقي معك تقريبًا 120 ريال وساعتين…»); never added to the plan unless asked, never pushing to spend it all (`app/lib/proactive-guide.ts`).
- «تبي أعدّل شي أو تبي شي ثاني؟» once per visit; «لا شكرًا» after it, «خلاص كذا» or a goodbye ends the conversation warmly (`closing: true`), and the call (live or browser speech) hangs up after the goodbye (`app/lib/closing.ts`).
- Thin or generic descriptions are described from the activity's type, tags and zone instead of «ما أعرف», with no invented feature or number.
- The live call runs tools silently: no «لحظة أشوف لك» before delegating, and at most one natural holding word per call after 4 s of silence.
- The call's plan stage shows the route map with the schedule, as a saved plan.
- Replies no longer mention demo, simulated data or the catalog; estimated crowd reads «تقديري».
- `npm run catalog:gaps`: per-zone report of missing cafés, shops, photo spots and generic descriptions. Synthetic places live only in the test fixture `app/lib/fixtures/guide-test-venue.ts`.
- Agent eval: v9 behaviour checks on every reply, a `guide-decides` persona, and a behaviour summary.

### CI build retry and a server deploy script (2026-11-29)

- Every CI build step retries once: next/font fetches Google Fonts at build time and that sometimes fails on a runner.
- `deploy/hetzner/deploy.sh` builds `origin/main`, switches atomically, rolls back if health fails, and keeps only the last 3 releases (each is about 3 GB; the disk had reached 98%).

### The assistant no longer says a plan that fits is too long (2026-11-29)

- The reply composer now gets the plan's real length (from/to, minutes) and whether it fits the visitor's time, and it may suggest shortening only when it does not fit. Before, it saw only start times and claimed a 120-minute plan for «ساعتين» ran over.

### Venue hours questions stay venue answers (2026-11-29)

- «what time does the park close?» / «متى يسكر المكان؟» names the venue, so a fuzzy activity match no longer turns it into an activity search («park close» isn't listed). The sample-festival agent eval is back to 57/57.

### Visit start lands on the plan even on the fallback path (2026-11-29)

- When the durable start fails and the app builds the on-device plan, it now opens «مساري» like the durable path, instead of leaving the visitor on the home screen.
- New visits per IP per event go from 20 to 60 a minute: visitors at a venue often share one Wi-Fi IP. This was also the cause of the intermittent Chromium failures in responsive.spec and mobile-app.spec.

### Voice availability checked before the microphone (2026-11-29)

- `GET /api/v1/events/{slug}/assistant/call` returns `{ available }` only. When live voice is off, the browser now goes straight to the browser-speech call instead of a mic prompt and a WebRTC/ICE wait that ended in a 503. This fixes the WebKit and Firefox call-flow tests.

### Saudi voice-call fixes from live visitor testing (2026-11-29)
Found by real GPT-Live calls with simulated Saudi visitors (young father, grandmother, impatient teen, hesitant visitor, a wife taking the phone, formal Arabic) and adversarial pressure.
- Negation (`lib/negation.ts`): «بس مو زحمة», «مو أكل ولا سوق», «ما أبي …» no longer drive keyword rules. A negated crowd word means "somewhere quiet", negated categories never come back as results, and a negated activity name is never a wish to add it.
- Saudi vocabulary in search: «عيال/بزارين», «يلعبون», «يونّس/يستانسون/طفشانين», «رومانسي», «قهوة», «يخوّف», «إثارة» map to the catalog's tags and moods. Limited mobility («كبيرة بالسن», «ما تقدر تمشي») ranks calm, gentle options first.
- «فيه جو» is atmosphere, not a weather question. Ages: «أعمارهم ثمان وعشر» and «أصغرهم ثمان، والكبير عشر». «الزرافات لا، شافوها المرة اللي فاتت» skips that one activity instead of avoiding all animals.
- «كم يبعد عني؟» after a location answer uses the nearest place just listed. More Saudi and English lost-child wording («ما لقيت ولدي», «ولدي اختفى», "I can't find my son").
- Closed venue: the call greeting and brief no longer say «أنت الحين في …» while the venue is closed. They give the opening time and the first stop.
- Dead air: if a real request gets only «أوكي» and no delegation for 5 s, the controller asks the voice once to answer it (`liveDeadAirEvent`).
- Voice rules: speak to the visitor in the second person; use feminine forms for a woman; switch forms when another person takes the phone; add no place qualities or walking directions that aren't in the data; delegate every emergency so staff are alerted; give an instant short filler before delegating; keep goodbyes warm and short; translate non-Arabic/English requests to English for the engine.
- A question is not a plan request: «وش أقوى لعبة إثارة؟» used to build an 8-stop plan. `understandMessage` only builds from a question when the visit itself is described (who, how long, what they like).
- Change of mind while a tool runs: if the visitor says «نسّني»، «خلاص لا»، «غيرت رأيي» while the engine is answering, the stale result goes back as `{cancelled: true}` and is never read out (`cancelsRequest`, `lib/realtime-call.ts`).
- Rest: with no published seating, rest spots are places you sit down in (restaurants and cafés first, then seated calm activities), never markets or roaming shows. «أبي أقعد والبنات يبون يلعبون» gets a seat with the nearest children's activity next to it (`restNearKids`, `lib/place-categories.ts`).
- Hang-up: a Saudi goodbye back («الله يحفظك يمّه، استمتعي») kept the call open. The farewell check now accepts Saudi goodbye replies, or any reply to a short visitor goodbye that is not a question.
- Infer → recommend → ask last:
  - With children's ages unknown, the engine no longer asks «كم عمر أصغر طفل؟». It names what opens up by published minimum age («وإذا عمر أصغر طفل 3 سنين أو أكثر، أقدر أضيف «جامبل»، ومن 8 سنين «باتل دوم»»; `ageOptionsFrom`, `followUpQuestion`).
  - Spoken budgets («معي ميتين ريال»، «خمسمية»، «مية وخمسين») are read as budgets.
  - A profile update says back the time and budget it used, and how the proposal fits them (stops, first stop, group cost).
  - «جوعانين والعيال طفشانين» gets the nearest restaurant plus a children's activity next to it.
  - Voice rules: give a conditional recommendation instead of a blocking question; delegate a location request without first asking where the visitor is; one to three short sentences; one holding phrase per request.
- WebKit lost the visitor session on local test stacks. A production build always marked the session cookies `Secure`, and the CI browser suite serves the app over plain `http://127.0.0.1`. Chromium and Firefox keep a `Secure` cookie on localhost; WebKit drops it. So in WebKit the first request after creating a session got 401, the app fell back to the legacy `/api/session` (404) and reloaded, and the call closed mid-sentence (`call-flow.spec.mjs` :42 and :86, WebKit only).
  - The visitor and guest cookies are still `Secure` in production, except for plain HTTP to a loopback host (`secureCookieAttribute` in `lib/cookie-security.ts`).
  - Behind Caddy the Host is the public name over HTTPS, so the deployed site always gets `Secure`.
  - Tests: `lib/cookie-security-test.mjs`, which also covers look-alike hosts.
- Fallback OpenAI key: `OPENAI_API_KEY_FALLBACK` (server-side only) answers when `OPENAI_API_KEY` doesn't respond (timeout, network error) or is refused (401/403, quota or rate limit 429, 5xx).
  - It covers text replies (`lib/llm.ts`) and both voice-call setups (`createRealtimeClientSecret`, `createLiveSession`) through `fetchOpenAi` in `lib/openai-keys.ts`.
  - A malformed request (other 4xx) doesn't switch keys.
  - After a primary failure the fallback goes first for 60 s, then the primary is tried again.
  - With both keys down the deterministic replies and the browser voice still work.
  - Tests: `lib/openai-keys-test.mjs`.
- Short and helpful, not chatty:
  - Before, call replies averaged 36 words and 3–5 sentences, with the opening time in 5 of 8 replies, unasked.
  - The greeting is now just «هلا والله، معك ونيس. وش أخدمك؟» (or «هلا من جديد…»). No venue story, plan recap or opening times.
  - A new «# الاختصار» section in the persona: answer only what was asked, one sentence (two at most, under 20 words), with no descriptions, durations, opening times or alternatives unless asked or needed, no lead-ins, and a closing question only when a decision is needed.
  - Proactive suggestions only for something that affects the visitor now (a closure, crowding on their stop, a show starting soon, a clash).
  - A plan is said as first stop plus stop count.
  - During a call, a reply over 35 words (not counting «لحظة أشوف لك») sends the voice a silent note to keep the next one short (`spokenWordCount`, `liveBrevityEvent`; at most twice per call, never mid-sentence).
  - «كم يبعد عني «مطاعم أفريقيا»؟» resolved to the zone «منطقة أفريقيا», and the voice said it had no distance. A named activity now beats its zone in location answers. A location answer no longer says «X في X» when the place is a zone or shares the zone's name.
  - The age suggestion («وإذا عمر أصغر طفل…») is said only when children are first mentioned, not on every later profile update.
  - «وش أرخص لعبة للعيال؟» with a plan already made became «سجّلت إن عيالك يحبون الألعاب» and a new proposal, and the voice then guessed a 40-riyal ride. A question is now answered, not re-planned: only a hard fact said inside it (party, ages, time, budget, mobility) re-plans (`conversationPlanIntent`).
  - «أرخص» is a superlative. The search returns the cheapest of the best-matching activities by catalog price. «لعبة/ألعاب/rides» only counts things to ride or play (game, ride, water, sport), so a free photo statue no longer wins. It also counts stops already in the plan, which a "something new" recommendation leaves out. The answer is the name and price: «الأرخص «ألعاب المهارة» في …، بـ20 ريال للشخص.» «للعيال/للأطفال», «لعبة» and «حماسي» are now understood by the search vocabulary.
  - The recommendation draft drops «بتلقى سبب الترشيح وباقي الخيارات في البطاقات».
  - `npm run test:http` checked that the second event's first zone was «sample-zone». It now has five zones in sorted order, so the check fails although isolation is fine. It now checks that the event has «sample-zone» and only `sample-` zones.
  - «معي عيالي، وش تنصحني؟» for a visitor who likes «ألعاب» recommended «غرندايزر», a free photo statue that the catalog lists under the «ألعاب» interest. The «ألعاب» interest now counts only for things to ride or play (game, ride, water, sport). The catalog is unchanged.
- Najdi only. The voice and persona asked for «سعودية بيضاء (نجدية خفيفة)», and live calls mixed in Hijazi and Egyptian words («تبغى», «علشان», «ماشي», «أشيّك»). The rules now ask for Riyadh/Qassim Najdi by name, with a word list (تبي not تبغى، وش not إيش، الحين not دحين، كذا not كدا، عشان not علشان، وين not فين، ليش not ليه، زين not ماشي). No other Saudi or Arab dialect, and a visitor's dialect is understood but never mirrored. Zero walking minutes is said «بنفس المنطقة». During a call, a clearly non-Najdi word in a finished reply sends the voice one silent note (`nonNajdiWord`, `liveDialectEvent`; once per word, at most three per call, never mid-sentence). The voice also no longer asks a child's age.
- Misheard names: speech-to-text heard «التلفريك» as «التفريك», and the engine said it had no such activity. `fuzzyActivityTarget` (`lib/walking-brief.ts`) now accepts one dropped, added or changed letter in a word of five letters or more. It compares the spoken form, keeping vowels, so «أوتبريك» doesn't tie, and an exact match always wins. It also joins a name heard as two words («كوكو ميلون»). Unpublished things («الغواصة», «البطريق») and generic words («التذكرة», «المطعم») still abstain.
- «متى يفتح التلفريك؟» got the venue's opening hours. A venue-hours question that names a published activity (exactly, or with one misheard letter) now gets that activity's price, duration and times. The venue's own name («متى يفتح بوليفارد؟») is removed first, so it doesn't match «بوليفارد لاجون». Ticket and weather questions are unchanged.
- Silence while a tool runs: if the voice says nothing for 2.5 s after a real request, it is asked once for a short holding phrase («لحظة أشوف لك»), with no facts (`liveFillerEvent`). Also fixed `expectsAnswer` ignoring the letter "s" instead of whitespace.

### Call requests understood in the voice's own wording (2026-11-29)

- Found in a real call: the voice relayed «الزائر معه زوجته وطفل عمره ست سنوات… والوقت المتبقي ساعتين», and the plan assumed 3 hours and no young children. `understandMessage` (`app/lib/visitor-understanding.ts`) now reads third-person party words (زوجته، طفل، ولده…), ages in words next to an age word («عمره ست»، «سبع سنين»، «six years old»), time stated as «الوقت المتبقي/عنده/وقتنا ساعتين», and filler words before the time («عندنا وقت حوالي ساعتين»، «we have about two hours»). «ثلاث ساعات» and «قبل ثلاث سنوات» without a child are not ages.
- A message that names an activity («احسب من وضعي في «تجربة الزرافات»، عندنا ساعتين») used to save no facts at all, so the age and the time were lost and the plan was called fine as it was. It now saves the hard facts (party, ages, time, mobility; `hardFactsOnly`) but still no new likes or budget (`app/app/api/v1/events/[eventSlug]/assistant/route.ts`).
- The `ask_wanees_engine` tool (and the GPT-Live backend instructions) now ask for the visitor's own first-person wording with ages, durations and prices in digits.

### Voice call on GPT-Live-1.1 (2026-11-29)

- WANEES now speaks as a Saudi man: the default voice is `cedar` on both paths, the persona and the call screen («جاهز نبدأ»، «ونيس يتكلم») use the masculine. The call always opens in Saudi Arabic and switches to the visitor's language after a full sentence in it, staying there until they switch back.

- The live call now defaults to `gpt-live-1.1` on OpenAI's Live API (full duplex: it listens while it speaks). The browser sends its WebRTC offer to `POST /assistant/call`; the server creates the session at `/v1/live/sessions` and returns only the SDP answer, so no key, ephemeral or permanent, reaches the browser. The session sets `store: false`.
- Tools are delegated: the Live voice hands facts and changes to a backend Responses model (`WANEES_OPENAI_FAST_MODEL`, default `gpt-6-luna`) that holds the same five tools. Every call still runs in the browser through the same validated handlers, transcript gate (`unclear_utterance`) and read-only map rule; results go back with `response.item.create` then `response.create` (`createLiveController` in `app/lib/realtime-call.ts`).
- Saudi voice: GPT-Live has no Arabic voice, so the accent is spelled out in the instructions (white Saudi dialect, Najdi-light pronunciation, Saudi vocabulary and number style) on top of the existing persona. The greeting is a developer message in `session.input`, so the voice opens the call.
- Nudges and the identity guardrail use `session.instructions.append` (GPT-Live has no response cancel). `end_call` sends `session.close` and the call ends on `session.closed`.
- Hang-up fix from a live GPT-Live test: with a proposal open, a goodbye was taken as "keep current" and the call stayed open. The tool and backend instructions now say a goodbye is not a proposal decision and means `end_call`. As a safety net, the call also closes when both sides say goodbye (short visitor turn, farewell in the reply). A lone `end_call` result no longer resumes the backend, so the goodbye is said once.
- When GPT-Live refuses a session (for example a key without Live access: 403 "Voice session access denied"), the server starts the same call on `gpt-realtime-2.1` instead; browser speech stays the last resort.
- Fallback: `WANEES_OPENAI_REALTIME_MODEL="gpt-realtime-2.1"` restores the Realtime API path (ephemeral client secret, browser-side SDP exchange). The endpoint returns `transport: live | realtime`; a GPT-Live call without an `sdp` offer is `VALIDATION_ERROR` (400). New tests: `app/lib/live-call-test.mjs`; the session config is checked in `app/lib/agent-persona-test.mjs`.

### Visual pass fixes (2026-11-29)

- Live board: the weather source «(Open-Meteo)» rendered as «(-Open … Meteo)» inside the Arabic line; it is now an isolated LTR run kept on one line (`app/app/board/[eventSlug]/LiveBoard.tsx`).
- Organizer event page: «ممرات المشي» is folded behind «عرض الممرات (N)» with a filter by place name, so a venue with ~160 segments no longer adds ~25,000px on a phone (`walking-segments.tsx`).
- Organizer event page: the back link points right in RTL («→ كل الفعاليات»).
- Audit log: before/after field names show in Arabic (`auditFieldLabel` in `admin/lib/arabic-labels.ts`); unknown fields still show their stored name.

### Call Wanees from the first screen

- The welcome screen has «اتصل بونيس وكلّمه بصوتك». One tap prepares a starter plan (from what the visitor
  already typed, or safe defaults), opens the ونيس tab and the voice call, which waits for «ابدأ المكالمة»
  because the browser needs that tap before it may play sound. The visitor then says who is with them and what
  they like, and the plan changes as in a typed chat. It is hidden on the pitch screen and while registration is
  required. Browser test in `tests/ui/app-shell.spec.mjs`.

### Light is the default look

- The visitor app opens light (the white background) for everyone, also on a phone set to dark. Dark mode is
  now the visitor's choice in «أنا ← المظهر», which offers «فاتح» (default), «داكن» and «مثل الجوال» (follow
  the phone, the old automatic behaviour). The device cookie stores only a choice that differs from light, so
  picking «فاتح» removes it. The browser bar colour comes from the same choice on the server, so it no longer
  turns purple over a white page.
- Western digits in the last few places that still used Arabic-Indic ones: the crowd percentages on the map,
  the operator panels and the organizer dashboard («72%», not «٧٢٪»), «تنحذف بعد 5 دقائق» in the location
  consent, «رمز من 6 أرقام» in visitor registration, and «حرفين إلى 60 حرف» in its name check. Visitors can
  still type Arabic-Indic digits; they are read as before.
- Tests: a dark phone with no choice gets the white page; the dark accessibility sweep runs with «مثل الجوال»;
  «داكن» survives a reload and «فاتح» clears the cookie.

### A2UI conformance

- New unit test `app/lib/a2ui-conformance-test.mjs` (in `npm test`) checks every card Wanees can send against the
  official A2UI v1.0 JSON schemas: activity, swap, place, proposal, clarify, handoff and crowd cards, and all three
  nudges, found by walking the event clock through real plans. Every button is tapped, and the action it sends
  must pass both the official renderer-to-agent schema and our own `/assistant` schema. The test also checks that
  the schemas reject a wrong version, a component outside the catalog, a button with no action and an unknown event
  field. Every card passed as built; nothing in the builder had to change.
- The schemas are copied unchanged from a2ui-project/a2ui (Apache 2.0, pinned commit) into
  `packages/contracts/a2ui/v1_0/`, with a README on how to update them. `ajv` (already in the lockfile) is now a
  root dev dependency.
- The React renderer and the test share one function, `buttonAction()` in `app/lib/a2ui.ts`, that turns a tapped
  button into its A2UI action, so the test checks what the app really sends.
- Browser test in `tests/ui/app-shell.spec.mjs` taps real chat cards on Chromium, Firefox and WebKit: «على الخريطة»
  on a toilet card opens the map, and «أضف لمساري» sends the visitor's words, shows the proposal card, and
  «اعتمد الاقتراح» on that card puts the activity in «مساري».

### Phone-app experience: talk instead of a questionnaire

- The five-question picker is gone from the visitor app. Every way into a plan is a sentence: the opening chat,
  one tap on «إيه، نفس الجو» or «ابدأ بذوقك السابق» for a returning visitor (built straight from the saved
  preferences), and a visit that has to register first, which keeps the sentence and builds the plan as soon as
  registration completes. Without PostgreSQL, the legacy `/demo` reads the same sentence with the deterministic
  `understandMessage` on the device and builds the in-memory demo plan from it. The optional start point moved
  next to the message box. The home page now shows a chat, not «سؤال 1 من 5».
- Every stop in «مساري» has a ⋯ menu in a bottom sheet: walking directions, show on the map, «ليش هذي المحطة؟»,
  swap, remove and share. Swap, remove and «why» go through the assistant, so a change is still proposed and the
  visitor decides; share sends the event link and the stop time, never a session or plan id. The phone's Back
  button closes the sheet.
- On a phone up to 860 px tall the welcome screen is compact (smaller logo, no second mascot), so the message box,
  the send button and the examples are above the fold.
- Live walking guidance no longer closes on a single GPS error (audit 3.3): a timeout or lost signal keeps the
  guide on the last good position with one notice; only a revoked location permission ends it.
- Browser test `tests/ui/mobile-app.spec.mjs`: no questionnaire, the send button above the fold at 360 × 740, the
  stop menu and Back, and no sideways scrolling on any tab.
- App shell. On phones the first screen is a chat: Wanees greets in a bubble and the message box is docked at
  the bottom like a messaging app, with the start point and the examples in one sideways-scrolling row above it.
  On phones and tablets the top bar stays put (sticky, blurred) over a soft app background, controls get a small
  press-down and no tap flash, and switching tabs cross-fades with View Transitions (Chrome, Safari 18) while the
  top bar and the tab bar stay still; reduced motion turns it off.
  Prices (`--gold`) are a shade darker in the visitor app (`#8c5714`) so they keep 4.5:1 on the new background.
  The responsive test treats a control inside a sideways-scrolling strip as reachable, not clipped.
- `npm run start:local` applies pending database migrations before it builds. After a `git pull` the apps
  used to start against the old schema and the catalog failed to load (Prisma P2022).
- Found by checking every page by hand and on all three browsers:
  - Western digits on the live board, the crowd theater and the organizer's dates, as the identity guide
    says («18:30»، «40%»، «27/11/2026، 04:36» in 24-hour time). They still used Arabic-Indic digits.
  - «أنا ← وقتك» said «3 ساعة»; visit hours now agree in Arabic («ساعة ونص»، «ساعتين»، «3 ساعات»), and the
    organizer's delays say «تأخير 5 دقائق», not «5 دقيقة».
  - In dark mode «جارٍ تجهيز الخريطة…» was light text on the light map card (1.1:1). The light map islands
    set their text colour again, since `color` is inherited already resolved.
  - `/events/{slug}` answers with a real 307 to `/e/{slug}` (query kept). The redirect inside the page
    reached the browser mid-render, so it showed a page and jumped a moment later.
  - A link to an event that does not exist says «ما لقينا هذي الفعالية» and offers the home page, instead of a
    retry that cannot help; `visitor/me` and the SMS sign-in answer 404 `EVENT_NOT_FOUND` there, like `/live`,
    not 503 (OpenAPI updated).
  - On a 320 px phone the crowd theater no longer scrolls sideways (its page grid could not shrink), and the
    organizer's «الزوار» list no longer does on any phone: the table's screen-reader caption escaped the
    table's own sideways scroll.
  - The accessibility sweep bounds its wait for an idle network to 10 s; on Firefox an unbounded wait used
    up the whole test on a page that had already rendered.
- `npm run verify:local` no longer fails with a bare 401 when visitor registration is on locally: the three
  anonymous-visit flows are marked skipped, with the command that runs them with registration off.
- Identity guide and emoji sheet, applied to the visitor app:
  - Dark mode in the guide's night purple (not black), with the brand teal, yellow and orange as text accents. It
    follows the phone; «أنا ← المظهر» pins it to light or dark with a device cookie the server reads, so the first
    paint is already right. Only the visitor app changes; the kiosk, board and home page keep their look, and
    browsers without `light-dark()` stay light. Every hard-coded colour on the visitor screens became a token
    whose light value is the old colour, so light mode is unchanged. The map stays a light illustration and the
    mascot sits on a white sticker at night.
  - «كيف كانت ليلتك مع ونيس؟» uses Wanees's five faces from the emoji sheet instead of phone emoji, in light
    rounded tiles like the sheet.
  - The guide says no emoji in interface controls: «حولي», the compass guide, the voice call and the chat
    buttons use thin outline icons (`app/components/UiIcon.tsx`). Chat messages keep their emoji.
  - «إيه، تذكّرني» was a plain browser button; it is now the brand's primary button.
  - Tests: the accessibility sweep (contrast included) runs on every visitor screen in dark mode, the «المظهر»
    choice survives a reload and clears its cookie on «تلقائي», and the rating card shows the five drawn faces.
- The browser suite waits up to 15 s (not 5 s) for an assertion, because building the first plan on a cold CI
  runner with two browsers at once sometimes took longer.
- UX pass on the phone screens:
  - After «يلا» the visitor sees their sentence go out as a chat bubble and Wanees typing, instead of only the
    button label changing.
  - The «now / next» card has one main action («دلّني عليها» / «دلّني داخل المحطة»), the time left («باقي 12 د»,
    «تبدأ بعد 6 د», «الموقع يفتح 18:00»), the zone and the walk, then three small tiles: on the map, find a place,
    ask for help. Its notes are one line. The banner under it that repeated the same stop is gone.
  - On the opening screen «اعثر على مكان» says what it finds (حمام، بوابة، إسعاف) and, like the operator link, no
    longer competes with the chat.
- The visitor app turns off the Next.js development badge (`devIndicators: false`): on a phone it covered the
  bottom navigation's «أنا» tab. Build and runtime errors still open the development overlay.

### Accessibility sweep and contrast

- `tests/ui/accessibility.spec.mjs` checks WCAG 2.2 basics without a new dependency, on the visitor home, both
  events, a built plan, the live board, the kiosk page, organizer sign-in, the dashboard and the event workspace,
  in Chromium, Firefox and WebKit. It checks the Arabic RTL document, landmarks, an accessible name on every
  control, labelled fields, alt text, unique ids, 24 × 24 px buttons and text contrast (4.5:1, 3:1 large). A
  self-check plants one fault of each kind and requires the sweep to report it. Text over gradients or images is
  skipped and still needs a visual check.
- Contrast fixes it found. Muted labels (`--ink-3`, `--dim`) went from `#857c9e` (3.9:1 on white) to `#6a6286`
  (5.7:1), the value the visitor flow already used. Prices (`--gold`) are now `#9c6118`, success green (`--ok`)
  `#137a4f`, and the brand teal for text (`--teal`) `#007766`, so the organizer's badges reach 4.5:1 on their
  tinted backgrounds.

### Kiosk screens in the organizer app

- The event page has a «شاشات الاستعلام» panel (`admin/app/events/[eventSlug]/kiosk-screens.tsx`). Owners and
  admins add a screen by name at an open walkway node of the published catalog and get its link once, with a QR
  code to scan from the screen; the token stays in the link's fragment and only its hash is stored. Revoking asks
  first, ends the screen's open visit, and folds the screen under «الموقوفة». Operators see the list. It uses the
  existing kiosk API; there is no schema change.
- Browser test: an organizer adds a kiosk on a phone, opens it from the link on another device, and revokes it.
- A database error while loading a published catalog is now logged in production (`wanees.catalog`
  `catalog_load_failed`) instead of silently becoming «الفعالية غير متاحة». CI prints the servers' logs when the HTTP
  integration job fails.

### Engineering audit — phase 6 (proof)

- Nightly agent eval with the real model (`.github/workflows/agent-eval-nightly.yml`,
  `scripts/nightly-agent-eval.mjs`): 3 runs on Boulevard World and the sample festival, failing on any guardrail
  or grounding failure or a pass rate under 95%. It needs the `OPENAI_API_KEY` repository secret and builds
  the apps on the runner (or evaluates `vars.WANEES_EVAL_BASE_URL`, a staging server). New personas: no survey,
  a plane-loving child, categories, a located visitor, a returning visitor, a kiosk, Saudi slang, French and
  Urdu (French and Urdu run only with `--model`). `agent-eval` gains `--model`, `--min-pass`, a GitHub step
  summary, and waits out the session rate limit instead of failing.
- Per-visitor AI fallback (`app/lib/circuit-breaker.ts`): one visitor's timeouts no longer switch the model
  off for everyone. Each visit has a breaker (5 failures in 60 s open it for 30 s, then one trial), plus a
  shared breaker at 25 failures for a provider outage. Classification timeouts are 3 s.
- Request hardening: state-changing API requests from another site's page get 403 `ORIGIN_FORBIDDEN`
  (native apps, kiosks and webhooks send no Origin; `WANEES_ALLOWED_ORIGINS` trusts more), and pages in both
  apps carry a per-response nonce `script-src` with `'strict-dynamic'` (`packages/contracts/src/web-security.ts`).
  Every page now renders per request.
- The second event end to end: `sample-festival` is a whole event (`app/data/sample_festival.json`) with its own
  GPS calibration, gates, services, walkways, 16 described and tagged activities and schedules, seeded through the
  same helpers as Boulevard World. `npm run test:any-event` runs the visitor flow on any event from its catalog
  alone; CI runs it, the agent contract and the agent eval on the sample festival too.
- «وش أول شي نسويه؟» now asks for the next stop instead of falling to «وضح لي».
- Unticking «تذكّرني» in «أنا» could flip back on a slow connection, when the tab's own reading of the visit
  arrived after the change. Readings that started before a change, or while it is saving, are now ignored.

### Engineering audit — phase 5 (any screen)

- One agent contract for every screen (`packages/contracts/src/agent.ts`): the request (message or action, reply
  mode, position, language, link grant) and the response (text, A2UI, sources, proposal, directions). The
  assistant takes `language` (a language picked on the screen) and `linkGrantId`.
- Kiosk screens (`KioskDevice`, migration `20261128090000_kiosk_devices`): organizers register a screen at a walkway
  node and get its token once (`/api/v1/events/{slug}/kiosks` in the organizer app, with revoke). A kiosk visit
  is anonymous, has no memory, ends after 60 seconds idle, and counts every walking answer from the kiosk.
  With a phone's link code it reads that plan and refuses to change it.
- A plain kiosk test page at `/kiosk/{slug}` (large targets, Arabic and English, link code, «انتهيت»).
- `npm run test:agent-contract`: one scripted conversation through the phone, a live call and a kiosk at the same
  node returns the same facts; plus the kiosk's origin, no memory, read-only link and revoke. Unit tests in
  `app/lib/kiosk-test.mjs` and a browser test in `tests/ui/kiosk.spec.mjs`.

### Engineering audit — phase 4 (remember me, without a name)

- «تذكّرني للزيارة الجاية (بدون اسم أو جوال)» in «أنا», unticked by default, and asked once in the chat after
  the first plan (`PATCH /session { rememberMe }`). Unticking it deletes the anonymous profile and its cookie.
- A returning guest sees «هلا فيك من جديد! نفس جوّ المرة الماضية؟» and starts the same mood in one tap. The visit is
  counted (`GuestProfile.visitCount`, `lastVisitAt`), the new plan skips earlier visits' activities
  (`VisitorSession.previouslyVisited`) and the agent brief says «زائر عائد». A registered visitor gets the same.
- «اعرض مسارك على شاشة»: the phone shows a 6-character code and a QR (10 minutes, one use). A screen that enters it
  reads the plan only, until a minute without use, «انتهيت», or «أوقف الربط» on the phone
  (`/api/v1/events/{slug}/link`, `/link/redeem`, `/link/{grantId}`; `VisitorLinkGrant`).
- Registering merges a remembered guest into the visitor in one transaction (history, and taste when the visitor
  had none); the guest profile and cookie go.
- Migration `20261127130000_guest_memory_link_codes` (additive, with CHECK constraints and a rollback note).
- Tests: returning guest and link codes in `test:http` (single use, read-only scope, revoke, «انتهيت», another
  event), the merge in `test:visitors`, `app/lib/visitor-link-test.mjs`, and «تذكّرني» end to end in
  `tests/ui/app-shell.spec.mjs`.

### Engineering audit — phases 2 and 3 (an app, and where the visitor is)

- Real screens with their own URLs: `/e/{slug}` is «ونيس», and `/plan`, `/map`, `/nearby`, `/me` are the
  other tabs. Back moves between them instead of leaving the app; a deep link opens the right tab.
  `/events/{slug}` redirects to `/e/{slug}` with its query, `/demo` stays as the rehearsal alias, and the
  installed app starts at `/e/boulevard-world-demo`. Push nudges may reopen any `/e/…` tab.
- A bottom navigation with five tabs (ونيس، مساري، الخريطة، حولي، أنا) on phones, with `aria-current`, a badge
  on «مساري» while a proposal waits, hidden while the keyboard is up or the compass guide or a call is open.
  On a laptop it is a side rail beside the plan and the open panel. After the first message the visitor
  lands on «مساري».
- Sheets: Back closes an open sheet, the grab handle drags it down or switches it to full height, and the
  page behind does not scroll. Escape, the focus trap and focus return stay as before.
- Toasts with «تراجع», loading skeletons, a light haptic on tab change, and an install hint in «أنا»
  (Android prompt, or the two taps on iPhone).
- «حولي»: one tap to the nearest toilets, food, prayer room, first aid, information or seating, three results
  by real walking minutes, each with «دلّني» and «على الخريطة» (`GET /api/v1/events/{slug}/nearby`).
- «أنا»: what Wanees understood about this visit (all from the visitor's own words), the reply language
  (`PATCH /session`), privacy, and deleting the visit.
- Where the visitor is (`app/lib/visitor-position.ts`): the phone snaps GPS to the walkway graph and sends
  only the node id. The server accepts it when the node is on this event's open graph, GPS is under two
  minutes old and within 150 m; a spoken «انا عند …» lasts 20 minutes; a kiosk never moves. A refused
  position is reported (`positionRejected`), never used. Replies and «حولي» say where minutes are counted from.
- GPS in a crowd: fixes up to 150 m count as approximate, a jump faster than walking is ignored, and a timed-out
  fix is retried once. Staff and demo mode: `?gps=simulate&at=<nodeId>`.
- Activities can name their entrance node (`Activity.entranceNodeKey`, migration `20261127120000_activity_entrance`);
  directions end at the door. Organizers pick it per activity; the real entrances need the on-site survey.
- Step-free routing: a visitor who said wheelchair or stroller gets accessible walkways only, or a clear
  «ما لقيت طريق بدون درج» with a pointer to visitor services, never a guessed route.
- Tests: `tests/ui/app-shell.spec.mjs` (375 px nav, URLs, Back, sheets, «حولي» from a simulated position,
  language undo), `app/lib/visitor-position-test.mjs`, step-free routing in the walkway graph test, and HTTP
  checks for «حولي», GPS, foreign and stale nodes, spoken position and the reply language.

### Engineering audit — phase 1 (talk to Wanees, no surveys)

- The first screen is a conversation: «هلا والله! قل لي وش بالك الليلة», a message box with a mic
  button and example chips («معي عيالي»، «طلعة شباب»، «عندي ساعتين بس»، «أبي شي هادي») that only
  type a sentence. No quiz on the first visit. The first message starts the visit and a plan appears
  at once, with its defaults as tappable chips («3 ساعات · بدون رعب · ميزانية متوسطة»).
- Every message is understood (`app/lib/visitor-understanding.ts`): party, each child's age, likes per
  person mapped to controlled tags, unmatched interests, things to avoid, budget, time, mood,
  mobility and reply language. A deterministic Saudi-dialect parser covers it without a key; with a
  key the model may add facts only when it quotes the visitor's own words (zod-validated, 3 s).
- New facts re-plan: directly before the visit starts, as a proposal after. At most one question, only
  when it changes safety or the plan (the youngest child's age).
- Activities carry descriptions, controlled tags (طيران، حيوانات، سيارات، أنمي، كورة، رعب…) and
  highlights. Organizers edit them; suggested tags wait for approval. The catalog build fails for an
  active activity without a description or with fewer than 3 tags.
- Matching ranks by each person's likes and gives the engine's reason («لأن ولدك يحب الطيران»). Nothing
  above the youngest child's age limit is offered as a fit; horror only when asked for; with ages
  unknown, no age-limited or horror items. With no match it says so and offers the closest option.
- Categories are a hard filter: «ابي مطعم», «وين المطاعم», «انا عند جناح افريقيا، دلني على المطاعم»
  return only restaurants, nearest first by walking minutes from the place the visitor named.
- Follow-ups: «وكم سعرها؟» answers about the last suggestion, «كم الزحمة الحين؟» is a crowd question,
  and «تعبت ابي اقعد» is a new `rest` intent (nearest seating or calm spots, and an offer to shorten).
- Replies follow the visitor's language (Arabic by default; English, French and Urdu on a full
  message), facts carry `name_en`, and the grounding guard accepts either name.
- Persona v5 (`wanees-agent-v5`) with `<reply_language>`, `<visitor_position>` and `<channel>`.
- The agent eval passes 43/43 without the AI key (37 before).

### Engineering audit — phase 0 (live walking)

- One database pool per server process. The visitor app opened two pools of up to 30 connections (its own
  client and the engine's), outside a process-wide singleton in production, and warmed 24 connections at boot.
  Four servers on one database ran PostgreSQL out of connections ("too many clients already"), which reached
  visitors as «الفعالية غير متاحة» and empty 500s. Every Prisma module now reuses one client per process, sized
  by `WANEES_DB_POOL_MAX` (default 20); the boot warm-up opens at most 8.
- `generateVapidKeys` dropped a leading zero byte, so one private key in 256 came out 31 bytes and was rejected. It is now
  always 32 bytes.
- Live GPS guidance is now a venue setting with a GPS calibration (anchor, metres per unit,
  rotation), map accuracy and a staff simulation switch. Organizers edit it in «التوجيه وGPS»;
  every change is audited (`venue.navigation_change`). Boulevard World is seeded calibrated
  with live guidance on and `APPROXIMATE` accuracy.
- The phone's GPS snaps to the walkway graph with the venue's calibration (rotation included);
  fixes up to 150 m are used and approximate ones are flagged. Guides on an approximate map tell
  the visitor to follow site signs too.
- The illustrated park art, weather and presence sensing no longer assume Boulevard World; any
  calibrated venue gets a satellite map, weather and crowd sensing.
- Arabic counted nouns agree with the number everywhere (دقيقة، دقيقتين، 3 دقائق، 11 دقيقة،
  محطة، شخص), from one helper (`app/lib/ar-count.ts`).
- CI checks that `schema.prisma` matches the migrations (`npm run db:drift`).
- `GuestProfile.updatedAt` gets a default and `IdempotencyRecord` an event index.

- Closed the twelve open items of the [2026-11-26 audit](docs/AUDIT_2026-11-26.md) (section 6):
  organizer users and audit-log pages, event lifecycle (draft → published → live → completed → archived),
  analytics by zone, hour and party type with small-count suppression, a globally unique event slug,
  organization-scoped guest profiles, race-free visit history, per-person price labels, phone map zoom,
  an on-demand map and assistant bundle, an organizer section on the landing page, a catalog
  duplicate guard, and a visitor copy guide.
- Archived events are read-only for organizers (409 `EVENT_ARCHIVED`) until restored to draft.
- An invited member's one-time password no longer opens a session; the first sign-in sets a new
  password (12+ characters, not the one-time one, not containing the email).
- Analytics breakdowns hide the smallest other buckets alongside any bucket under 5 and label all
  of them «مخفي», so totals minus visible buckets can no longer reveal a small count.
- `/api/v1/guest` takes `?eventSlug=`; `POST` now requires it, and requests without it fail with
  409 `GUEST_PROFILE_AMBIGUOUS` when a browser has profiles at more than one organization.
- Landing page and metadata no longer describe WANEES as a hackathon entry; the phone mockups
  use real 2026 activities, the real first question and proposal buttons, and Western digits.
- Assistant walking directions say «من البوابة» before the visit starts instead of naming the
  entrance zone as if the visitor were standing in it.
- Seed data records the 2026-27 season catalog (`boulevard_world_2026.json`) as its source.
- Documentation index, contributing guide, this changelog, and the
  [2026-11-26 audit](docs/AUDIT_2026-11-26.md). Hackathon-era documents moved to `docs/archive/`.

## 2026-11-26

### Removed
- Third-party ticket-seller prices, their price note and the verified-price markers (PR #7).
  The published catalog now has 90 activities.

### Added
- Optional registered visitors behind `WANEES_FEATURE_VISITOR_REGISTRATION` (off by default):
  name and Saudi mobile verified by SMS (Twilio Verify), versioned consent, HttpOnly device
  cookie, «لست أنا» and «احذف بياناتي», organizer visitor list with masked phones and audited
  reveal, CSV export, retention in `db:cleanup` (PR #6).
- Per-phone SMS budget in the database, login-CSRF guard on OTP routes, test SMS provider limited
  to loopback and refused in production unless explicitly allowed.

### Changed
- Visitor app: party totals survive reloads, confirmation dialogs, service worker purges old
  caches, Arabic count grammar, operator link only on `/demo`, minimum 12px text.
- Organizer app: same-origin checks and rate limits on writes, global event slug check, help
  queue sorts lost-child reports first, session expiry redirects to login, Arabic labels.
- The public login page shows demo credentials only when `WANEES_PUBLIC_DEMO_*` is configured and
  the account is read-only (VIEWER in every organization); otherwise the panel is hidden.
- Legacy `/api/session` and `/api/admin/broadcast` are rate-limited and validated.
- Removed unused admin routes, components and about 5 MB of unreferenced media.

### Earlier
- WANEES visual identity applied across both apps; Hetzner production deployment documented;
  initial release of the visitor guide, organizer dashboard, deterministic planner and grounded
  assistant.
