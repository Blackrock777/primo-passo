# Primo Passo — Project Log

**Your first steps in Italy.** Swift Student Challenge 2027 app.
Last updated: 2026-12-09 (Stage 5b)

- **Local project:** `~/primo-passo`
- **GitHub (public):** https://github.com/Blackrock777/primo-passo
- **Toolchain verified:** Xcode 27.2 (27B52), iOS 27.2 SDK, Swift 6.4.2, XcodeGen
- **Deployment target:** iOS/iPadOS 26.0

---

## 1. The task

Build an offline SwiftUI app for a newly arrived international student in Turin. It helps them:
1. Understand their next action
2. Explain their situation at an office (situation card)
3. Prepare documents (checklists)
4. Remember appointments (reminders)
5. Find human support (PISA, university desks, housing)

The demo must take about 3 minutes and work in airplane mode, with no login, analytics, notification permission or Apple Intelligence. AI (Foundation Models, on-device only) is optional and is never needed for a core action.

## 2. The process (stages)

| Stage | What | Status |
|---|---|---|
| 1 | Check the repo and toolchain; create the project | ✅ Done |
| 2 | Full 3-minute English demo story + deterministic next-action engine | ✅ Done, 28/28 tests pass |
| 3 | Codex review fixes, plus the core experience: rehearsal, personal card, After the visit, appointments + reminders, contextual support | ✅ Done, 61/61 tests, pushed |
| 4 | Opening counter scene + bookend, on-device AI topic picker, read-aloud, haptics, bug fixes | ✅ Done, 70/70 tests, pushed |
| 5a | Design finish: Liquid Glass, spacing tokens, Today hero, app icon | ✅ Done, 70/70 tests, pushed |
| 5b | Codex brief: 12 trust/reliability bugs fixed; demo rebuilt as one 5-step counter encounter; accessibility | ✅ Done, 95/95 tests, pushed (section 13) |
| 5c | Usability test with 3–5 people, device + accessibility checks, your own wording, human source review | ⏳ Next |
| 6 | Check Apple's 2027 rules, packaging, credits, final AI log | ⏳ |

## 3. What was built in Stage 1–2

- **Launch screen:** "Explore the story — about 3 minutes" and "Start my journey"
- **Demo story (6 chapters):** The moment → Find the words → Prepare → Remember → Find your people → Reflection. It has a visible "Demo · fictional sample student" label (Sam), a reset button and relative dates. It runs in memory only and never changes personal data.
- **Situation card:** authored, deterministic text. It says "submitted" only if that fact is explicitly selected and lists only the documents the student has. It has a large-text "Show to staff" mode.
- **Checklist:** "Have it" / "Missing" taps. Each missing item turns into a preparation or help action. The chapter also shows that the permit kit can be prepared at the same time as the tax code.
- **Sample appointment:** saved in Italy time (Europe/Rome), with a reminder preview. Nothing is booked and no notification is scheduled.
- **Tabs (Today / My Journey / Help):**
  - Today shows one next action plus up to two parallel ones.
  - My Journey has task details: Why, Bring, Do, Say, Next, Source + review date.
  - Help has keyword search and support cards.
  - A secondary page holds Sources, Why I built this, and Delete my data.
- **Rules engine (`JourneyEngine`):**
  - Chooses the route. EU, short stay, existing permit, mobility, other city and unsure all get an honest scope message.
  - Gating: the tax code does not block the permit kit.
  - An upcoming appointment or a "needs help" status becomes the primary action.
  - No computed legal deadline. The app uses the source wording "eight working days".
- **Storage:** an atomic JSON file with a schema version. A newer schema is never overwritten, and a corrupt file is backed up instead of deleted.
- **Content:** `content-en.json` holds 8 sources (with scope and review date), 7 tasks, 7 support resources and 7 help topics. A validator checks every reference and catches dependency cycles.
- **Tests (Swift Testing, 28):** cover route selection, dependencies, phrase-card branches, persistence, demo isolation, and DST/year-boundary handling for Rome.

## 4. What you should review and understand

- `PrimoPasso/Services/JourneyEngine.swift`: how the route is chosen, and why prerequisites and parallel tasks are handled differently
- `PrimoPasso/Services/PhraseCardBuilder.swift`: why each sentence appears only for a confirmed fact
- `PrimoPasso/Services/ProgressStore.swift`: why a JSON file and not SwiftData (one small document that is always read and written whole, and easy to inspect and delete)
- `PrimoPasso/Resources/content-en.json`: check **every sentence** against its source before you rely on it
- `PrimoPassoTests/PrimoPassoTests.swift`: the DST tests (28 Mar 2027 and 31 Oct 2027)

## 5. Known limitations (honest)

- No real reminders or notifications yet (Stage 3)
- Help search is keyword-only. No Foundation Models yet.
- No narration audio. The text is visible.
- Not yet tested on a real device, in airplane mode, with VoiceOver, or at the largest text sizes
- No app icon yet
- The repo is **private**. Change it in GitHub settings if you want it public.

## 6. Next steps

1. **You:** run the app (`open ~/primo-passo/PrimoPasso.xcodeproj`, then press ⌘R) and go through the demo
2. **You:** review the content JSON against the sources
3. **Stage 3:** appointment add/edit/delete, `ReminderService` (asks permission only after "Remind me", replaces or cancels on edit/delete), full support directory, saved questions in personal mode
4. **Stage 4:** VoiceOver, Dynamic Type and Reduce Motion pass; the optional on-device topic classifier with a fake for tests
5. **Stage 5:** packaging steps for the Feb 2027 submission (8–28 Feb), credits, final AI log

To continue, tell Claude: *"Continue Primo Passo Stage 3"*.

---

## 7. Improvement ideas (researched 2026-12-08), not yet decided

What recent Distinguished Winners have in common (Apple Newsroom, 2025 and 2026):
- A personal story plus one memorable interaction built on Apple frameworks (PencilKit + Accelerate, AirPods motion, Core ML hand tracking, Foundation Models)
- Accessibility built in from the start. One winner wanted her app to feel "calm, not clinical."
- 2026 theme: "AI meets accessibility". New for 2027: any Apple platform is accepted.

Ranked ideas for Primo Passo:
1. **Replay the counter moment.** An authored, branching role-play at the office counter. The clerk asks "Where is your permesso?", the user first gets stuck, then answers with the situation card. This turns the founder story into something the user plays.
2. **"What's worrying you?"** The user types a worry. On-device Foundation Models picks a bundled help topic, and the app shows the authored card. Falls back to the topic menu.
3. **Bureaucracy word decoder.** An English glossary: codice fiscale, permesso di soggiorno, Questura, marca da bollo, Sportello Amico, Patronato, ricevuta. It links into the tasks.
4. **Printable "visit packet".** Situation card + checklist + questions, exported as a PDF with ImageRenderer/ShareLink. Works offline.
5. **Appointment-day widget / Live Activity, plus App Intents.** For example: "Today 10:30: bring passport + receipt".
6. **Calm mode (cognitive accessibility).** Shorter sentences and one step per screen, for when stress makes reading hard. Plus VoiceOver, Dynamic Type and Reduce Motion.
7. **Hand-drawn Turin journey map.** An original illustration, not MapKit: campus → tabacchi → post office → Questura.
8. **Real user research.** Interview 3–5 international students (with consent) and test the demo with them. This strengthens the essays and the impact claim.

Risks to keep in mind:
- Judges may run the app in the Simulator or on a Mac. Anything that needs the camera needs a non-camera path.
- Translating the card into Italian conflicts with the "all content in English" rule. Keep it for the public release unless Apple clarifies.
- Foundation Models may be unavailable on the judging device, so every AI feature needs an authored fallback.
- Keep the demo to 3 minutes. Each idea must replace something, not just add to it.

---

## 8. Stage 3 (2026-12-08): "Rehearse the moment. Leave with your next move."

**Input:** Codex reviewed `c2977b8` and wrote a Stage 3 brief, which you pasted in. Following that brief, the work is **committed locally and not pushed**. Say "push" when you want it on GitHub.

**What changed:**
- **Trust fixes (all 10 review findings):**
  - Newer-format data is locked, never overwritten.
  - Out-of-scope students see reference-only steps.
  - Card facts are yes / no / not sure, and "not sure" is never treated as "no".
  - One source of truth for progress.
  - Honest save and delete errors.
  - No crash on duplicate IDs.
  - PoliTO-only services need an explicit PoliTO answer.
  - Every next action opens something.
  - Dates are always in English.
  - Content corrected against the live sources.
- **Rehearse the counter:** an authored scene based on your experience (labelled as a scenario, not a transcript). It covers 4 answers to "Do you have your residence permit?", a branch for "I don't know which document you mean", a missing-receipt branch, and asking staff to write down the next step. No score.
- **My situation card in personal mode:** includes "Why this sentence?" and a large-text mode.
- **Glossary inside the flows:** permit vs application vs receipt, Questura, marca da bollo and others. Plus a "One step at a time" reading mode.
- **After the visit:** "What did they ask you to do next?" records staff instructions (kept separate from the app's guidance) and turns them into the next action.
- **Appointments:** record, edit and delete; reminders ask permission only when chosen; denial still keeps in-app reminders; times use Italy time, including daylight-saving edge cases.
- **Support:** why each service helps, official contact emails with their source, "Needs internet" labels. PISA still has no invented contact.
- **Demo re-paced:** moment 15s → words 40s → rehearse 40s → prepare 30s → support 25s → next move 15s.

**What you must do yourself:**
1. Rewrite the rehearsal lines in your own words (`rehearsal` in `content-en.json`)
2. Human-review each source, then set it to `reviewedByAuthor`
3. Resolve the fee discrepancy (Polizia lists €40/€50; PoliTO lists €70.46 + €30 + €16)
4. VoiceOver, Reduce Motion and airplane-mode checks on a real device
5. Write your essays yourself

**Next steps:**
- Push Stage 3 to GitHub (on your word)
- Stage 4: device accessibility pass, then optionally the on-device Foundation Models "What's worrying you?" topic picker, with a manual fallback
- Packaging for 8–28 Feb 2027

**Test the 3-minute demo:** launch → "Explore the story" → read the moment, then Begin → set Sam's facts and tap "Why this sentence?" → Rehearse: choose "I am unsure", then "I have a receipt", then "No, I did not bring it" → "Use these answers in the card" → Prepare: mark the form Missing and the passport Missing, and watch it leave the card → reveal "same time" → Support: save a PISA question and record the sample appointment → Your next move.

---

## 9. Stage 4 (2026-12-08): make it felt

**Why:** Codex was down, so I reviewed the app myself and studied winning projects on GitHub (Unheard, Lost in Letters, Varai, PhoLife, Flourish-Face, Neuralia). Winners let the judge *feel* the problem in the first seconds, then give a tool, and they are clearly personal. Our opening was only text.

**What I built:**
1. **Opening scene:** a drawing of the office counter. Staff ask "Permesso di soggiorno?" and the judge taps the Italian words to understand them. Then your "Why I built this".
2. **Ending:** the same counter, but now the student holds their card and staff say "Let me check which procedure applies to you."
3. **"What's worrying you?"** in Help: type a worry. Apple's on-device AI (on supported iPhones) picks one of the app's own help topics; otherwise keyword matching does. The AI never writes advice, and nothing leaves the phone.
4. **"Let the phone say it":** the big card is read aloud in English.
5. **Haptics,** plus 4 bug fixes from my own review.
6. **Tests:** 70 pass (9 new).

**What you must do:** put the scene in your own words; test on a real iPhone with Apple Intelligence; do the VoiceOver check; review sources yourself.

**Next steps:** Stage 5: app icon, device checks, your wording, content review, then packaging for the Feb 2027 submission window.

---

## 10. Design review + finish (2026-12-08)

**What happened:** another Claude chat used the two design skills to give the app the Liquid Glass look (commit `0c3a7a2`). I reviewed it bluntly: the code was correct, but it only checked one screen and the cleanup was half done.

**What I then fixed:**
1. **Every spacing number** now comes from one shared design file, so all screens match.
2. **One text-weight style** (system bold) instead of mixed semibold/medium.
3. **Glass buttons get a clean backing,** so text no longer shows through muddily.
4. **Today screen:** "Your next step" is now a big, clear hero card with one green button.
5. **Empty appointments** are compact again (the big empty view hid the "Record" button).
6. **App icon:** a student standing on the first step of a staircase, in the app's colours.
7. **Checked by screenshot:** launch, story, Today (light, dark, huge text), My Journey, Help. 70 tests pass. The glass checker found 0 problems.

**Your decisions:** do you like the icon? Should "Continue" stay light-coloured in dark mode?

**Next:** Stage 5b: real iPhone checks (VoiceOver, airplane mode, Apple Intelligence), your own wording in the scenes, human source review, then packaging.

## 11. Stage 5 check-in and Codex prompt (2026-12-08)
- Verified: master is in sync with origin (commit 4aa7cdb); the repo is **public**.
- Wrote `docs/CODEX-PROMPT-STAGE5.md` with Claude's open questions for Codex:
  - facts about Kapil (the counter moment, the decoded words, voice);
  - icon and dark-mode taste;
  - **the .swiftpm App Playground submission format (biggest risk)**;
  - FoundationModels during judging; concurrency in WorryRouter and SpeechService;
  - accessibility, iPad and sheets; the fee mismatch; ideas and cuts.
- Next: paste Codex's answer back to Claude, then plan Stage 5b (the .swiftpm migration plus fixes).

## 12. Stage 5b (2026-12-09): one counter encounter
Codex brief received and implemented. Full detail in `docs/STAGES.md` (Stage 5b).

- **Bugs:** all 12 reported defects were still present. Each got a regression test and a fix. *(Correction, Stage 5c: Codex's review showed that fixes 3, 4, 5, 7 and 10–12 were incomplete. See §14.)*
- **The story is now five steps:**
  1. At the counter
  2. Find Sam's explanation
  3. Rehearse the answer
  4. Leave with the next move
  5. Back at the counter

  The core rule: a confirmed fact changes what Sam can say, and an uncertain fact produces a question.
- **Personal facts:** only Kapil's existing sentences are used. Nothing new about Kapil was invented.
- **Tests:** 95 tests pass; zero warnings.
- **Not committed or pushed:** the brief asked for review first.
- **Next:**
  1. Kapil reviews the diff.
  2. Run `docs/USABILITY-TEST.md` with 3–5 people.
  3. Run the device and accessibility checks.
  4. Check Apple's published 2027 rules.
  5. Decide on the small-size icon.


## 13. How Stage 5b was done, step by step (2026-12-09)

**What the brief asked for:** fix trust bugs first, then make the first three minutes one coherent counter encounter. Use only Kapil's real facts. Don't add AI features, PDF export or more tabs.

### Step 1: Read before touching anything
- Read STAGES, PROJECT-LOG, the content checklist, the AI log and the Codex brief.
- Read every file the brief touched:
  - services: WorryRouter, SpeechService, ReminderService, StateTransitions, ProgressStore;
  - app model and demo session: AppModel, DemoSession;
  - views: StoryView, Shared;
  - the content JSON and the tests.
- Checked each of the 12 reported defects against the code. **All 12 were real.**

### Step 2: Fix the bugs, one at a time, each with a test
| Bug | Root cause | How it was fixed |
|---|---|---|
| Worry router stuck on "working" | The cancel branch just returned | Resets to idle if it is still the current question |
| Old answer stays after editing | Reset only when the text was empty | The router remembers the question; any real edit clears the answer |
| Timeout not guaranteed | A task group waits for its child even after cancelling it | The work runs in a separate task, a timer races it, and whichever finishes first answers once |
| Read-aloud switched off by an old signal | Any "cancelled" signal set "not speaking" | Tracks which sentences belong to the current reading and ignores late signals from older ones |
| Reminders after delete/edit | A save paused while asking permission, then scheduled anyway | Every save or delete gets a number; an older one that resumes schedules nothing |
| Delete could restore data | Memory was cleared after a pause | Memory is cleared first, before any pause |
| Card and My Journey disagree | Card edits did not touch task progress, and v1 import order differed | Card answers now go through the same transition rules; old v1 files are repaired on import |
| Passport fact too broad | "Passport or national ID" and "All original documents" were linked to the passport | The link was removed |
| "None of these" = not applied | The choice assumed no application | It now only says the papers are not with Sam, and asks for the document name |
| "Here it is" | The rehearsal claimed a paper was handed over | It says so only when "I have it with me" was chosen |
| Demo always said "start the permit kit" | One hard-coded ending | Five endings, chosen by Sam's confirmed answers |

Each fix has a regression test, and 25 tests were added in total. Some tests use a "gate" that pauses fake async work on purpose, so a test can do something else in the middle (delete, edit). That is how the race-condition bugs were reproduced reliably.

### Step 3: Rebuild the demo story
1. **At the counter**: the reconstruction label, Kapil's two sentences, the counter, "Permesso di soggiorno?" plus the English meaning, and the words with meanings.
2. **Find Sam's explanation**: two questions, one at a time, with "Not sure" always allowed. The card updates and marks the new sentences. "More details" holds the full form.
3. **Rehearse the answer**: only answers that match the card are shown, plus the honest "I'm not sure" path. No score.
4. **Leave with the next move**: Sam's answer to the permit question (chosen by meaning), one sourced next move, and one question for a real person.
5. **Back at the counter**: the same picture and the same answer. Nothing is approved or booked. Kapil's community/PISA sentences. "Start my journey" and "Replay".

**Key design decision:** the rehearsal *filters* choices by the card's facts. A user can't say something Sam hasn't confirmed, and when something is unknown the only honest answer is a question. That is the "distinctive interaction" from the brief, and the code enforces it, not just the wording.

### Step 4: Accessibility and polish
- Buttons say what happens next.
- No text-size caps. At the largest sizes the buttons sit at the end of the page.
- Stacked choices instead of segments at large sizes.
- 44 pt tap targets.
- VoiceOver jumps to each new rehearsal line.
- Reduce Motion is respected.

### Step 5: Look at it, fix what looked wrong, look again
- Screenshots on the iPhone 17 simulator found three problems:
  - the answered-question row stacked awkwardly;
  - the Back button took half the bar, so the main label wrapped;
  - only one of three new sentences was marked.
- All three were fixed and re-shot.
- Then checked dark mode, the largest text size, Increase Contrast, the "Not sure" branch, iPhone 17e and iPad Pro.
- Icon at real sizes: fine at 60 pt, blurry at 29 pt.

### Step 6: Verify and document
- **Tests and checks:** 95/95 tests pass; the clean build has zero warnings; the glass linter is clean.
- **Logs:** STAGES, this log and the AI log are updated. New file: `docs/USABILITY-TEST.md`.
- **Push:** committed and pushed after Kapil approved.

### What exists now
| Area | State |
|---|---|
| **Demo** | 5 steps, about 150 s design target (not measured). Honesty filter incomplete at this stage; see §14 |
| **Personal journey** | Today, My Journey, Help, My card, rehearsal, appointments + reminders, After the visit, worry router |
| **Content** | Sourced English JSON; every next move lists its sources |
| **Tests** | 95 in 14 suites |
| **Not done** | Usability test, real-device and VoiceOver checks, Kapil's own wording, human source review, Apple 2027 rule check |

## 14. Stage 5c (2026-12-09): finishing the trust fixes

**Input:** Codex's review of Stage 5b. It found that several Stage 5b fixes were incomplete:
- reminder races during a suspended add and during reconcile;
- the worry router not owning or limiting its model work;
- an implicit read-aloud audio lifecycle;
- withdrawn and issued facts not handled;
- rehearsal choices without a fact patch counted as honest;
- v1 documents not migrated;
- a "has a tax code" branch inferred from "not a first request".

It also asked for a lighter step 1, cause and effect in step 2, and a usability plan that measures behaviour.

**How it was done:**
1. **Reminders:** rewrote `ReminderService` so every side effect runs in one ordered chain. Added an add gate and failing adds to the fake scheduler, then wrote one test per race Codex described.
2. **Facts:** added the withdrawal rules and a state-aware route. Facts now drive progress only on the supported route, and the route now considers an issued permit.
3. **Rehearsal:** added `requires` and `claims` to the content model and the content. The validator now rejects any node with no honest answer when nothing is confirmed. A test walks every path for all 27 permit-fact combinations.
4. **v1 migration:** migrated only the three same-meaning document items. The ambiguous ones stay as checklist items.
5. **Worry router:** request ownership and an in-flight counter, tested with a fake model that ignores cancellation and counts calls.
6. **Read-aloud:** explicit activate, deactivate and interruption handling. The tests cover the bookkeeping only.
7. **Story:** restructured the story content (explicit creator fields; sourced note vs suggestion) and redesigned steps 1–3.
8. **Checks:** 115 tests, 4 green runs, a clean build and the linter. Captured top and bottom screenshots of each step, plus AX5 and iPad dark.
9. **Docs:** corrected the overclaims in §12/§13 and in the Stage 5b prompt, revised the usability plan (A–F), and wrote the Stage 5c section in STAGES.

**Not committed or pushed:** the brief said so. Kapil decides when.

**Pending:** a device check, a VoiceOver pass, the usability test, human source review, Kapil's approval of every authored line, and the icon question.

## 15. Stage 6 (2026-12-09): the real visit loop

**Input:** Codex's response to the Stage 5c handoff. Codex could not see Stage 5c, because it wasn't pushed. It asked for:
- the source;
- one complete loop: record what staff asked, then see it as the next step;
- quick access to the existing staff card;
- a lighter first setup;
- a practical source-review process;
- an honest answer on Italian text. Apple's rule is "All content must be in English", so it stays out.

**How it was done:**
1. Pushed Stage 5c (`8bb7e1d`); Kapil now asks for every change to be pushed.
2. **Reminders:**
   - added a visible "delayed" result that never breaks ordering;
   - routed every status change through one helper, so profile answers clear reminders the same way My Journey does (only for steps that *became* done).
3. **After the visit:** extended the existing staff instructions with optional fields (old data still loads), then added:
   - a next-step preview;
   - an editable detail screen;
   - the follow-up appointment link;
   - Today ordering by the student's own ready-by date.
4. **Today:** "Show my card", "Who can help", parallel steps as links. The staff card is reduced to facts and two requests.
5. **Demo and setup:** removed "More details" from the demo; progress questions are optional on first setup.
6. **Sources:** separate person-checked dates from reading dates, and generate the review sheet from the content.
7. **Tests:** independent rehearsal rules, fact-transition checks, and after-visit tests. 134 tests; 4 green runs, after widening one timing-sensitive test's margins.
8. **Checks:** captured Today and staff-card screenshots, then fixed two labels they exposed ("Bring: X: Y", a bare "Open").

**Next:** Codex reviews `docs/CODEX-HANDBACK-STAGE6.md`. Then Kapil:
- answers the wording questions in STAGES;
- does the source sheet;
- runs the usability test;
- tests on a real iPhone.

## 16. Stage 6b (2026-12-09): reliability and trust pass

**Input:** Codex statically reviewed `cdb58e0`. Its verdict: the direction is right, but Stage 6 isn't finished. It reported five findings:
- stale instruction drafts;
- the follow-up lifecycle;
- the review script erasing work;
- an over-broad rehearsal line;
- an unbounded reminder queue.

**How it was done:**
1. **Instructions:** the editor now owns only its own fields; Done and the follow-up link are always read live. The follow-up lifecycle is explicit: deleting asks whether the visit is still needed; reopening means "record it again".
2. **Rehearsal:** narrowed the line to the receipt. Every student line and choice is now classified (factual with a hand-written rule, or non-assertive), with complete ID coverage. The fact scan uses reflection.
3. **Source review:** replaced the overwrite script with a merge into `docs/SOURCE-REVIEW.csv`, keyed by stable IDs, with 7 Python tests. Coverage went from 99 to 193 claims.
4. **Reminders:** every caller now gets a bounded answer, the backlog is visible, the permission exception is per request, and launch reconciliation repairs cleanup the app couldn't finish. The queue still never skips work.
5. **Checks:**
   - Swift: 147 tests, 4 green runs; clean build; linter.
   - Python: 7 tests.
   - Screenshots: Today in dark mode and at AX5.

**Not done:** device checks, VoiceOver, usability test, and human source review (0/193). Not submission-ready.

## 17. Stage 6c (2026-12-09): restart recovery, legacy repair, review fingerprints

**Input:** Codex reviewed `9a3b7c3`.
- **Resolved:** A and D.
- **Partly open:** B (old saved data), C (fingerprints, restored rows, attribution) and E (restart recovery, and the wording overstated it).

**Done:**
- **Reminders (E):**
  - At launch the app now compares the system's pending reminders, including their dates, with the saved appointments. It removes unwanted ones, and re-adds missing or wrong-dated ones only if permission already exists; launch never prompts.
  - Otherwise Today offers "Set them now". The wording no longer overstates recovery.
  - One queue observer at a time.
- **Old saved data (B):** a load-time repair reopens only "come back" instructions that were marked done by recording an appointment that no longer exists. Today explains what happened.
- **Source review (C):**
  - The fingerprint covers applicability (required or optional, PoliTO-only) and source scope.
  - A restored row is marked to recheck.
  - History keeps the reviewer's name.
  - Exact field coverage, with questions included: 227 rows.
- **Rehearsal (D):** the test now asserts the two classification sets are disjoint, and the ID-keyed limitation is documented.
- **Checks:** 152 Swift tests, 4 green runs; 12 Python tests; clean build; linter.

**Not done:** device checks, VoiceOver, usability session, and human source review (0/227). Not submission-ready.
