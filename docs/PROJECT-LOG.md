# Primo Passo — Project Log

**Your first steps in Italy.** Swift Student Challenge 2027 app.
Last updated: 2026-12-08

- **Local project:** `~/primo-passo`
- **GitHub (private):** https://github.com/Blackrock777/primo-passo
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
| 3 | Personal mode: appointments editor, ReminderService (UserNotifications), full support directory | ⏳ Next (onboarding form + persistence already started) |
| 4 | Accessibility and offline/error checks, then the optional on-device Foundation Models help classifier | ⏳ |
| 5 | Packaging instructions, credits, AI-assistance log, content-review checklist | ⏳ (log + checklist already started in `docs/`) |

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
