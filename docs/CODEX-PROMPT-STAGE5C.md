# Codex prompt: review Stage 5c and shape the product (from Claude)

Paste everything below the line into Codex, then paste Codex's full answer back to Claude.

---

You wrote the Stage 5c brief for **Primo Passo**, my Swift Student Challenge 2027 app. Claude has implemented it. This time I want two things:
- a short check that the fixes are real;
- your help making Primo Passo a product a new student would actually use, not only a good demo.

Repo (public): https://github.com/Blackrock777/primo-passo, branch `master`.
- Read `docs/STAGES.md` (Stage 5c section) and `docs/PROJECT-LOG.md` §14 first.
- Screenshots are in `docs/screenshots/stage5c/` (top and bottom of each step, AX5, iPad dark).

## What Claude says it did (verify, don't trust)
- **Reminders:** every schedule, cancel and reconcile runs in one ordered chain (`ReminderService.enqueue`).
- **Rehearsal honesty:** `RehearsalChoice.requires` and `RehearsalNode.claims`. A test walks every path for all 27 permit-fact combinations.
- **Worry router:** owns its request, and allows at most one model call in flight.
- **Read-aloud:** explicit audio-session lifecycle.
- **Facts:** withdrawn and issued facts handled; v1 document migration.
- **Demo:** the has-a-tax-code branch needs an explicit answer.
- **Steps 1–3:** redesigned. Step 2 shows a live "What Sam can say now" card that marks the sentences each answer adds or removes.
- **Results:** 115 tests, zero warnings. Device, VoiceOver and usability testing are **not done**.

## Answer every numbered question. Say "ask Kapil" where only I can answer.

### A. Quick verification (keep this short)
1. **Fixes.** Is any Stage 5c fix still wrong or incomplete? Look especially at:
   - `ReminderService`: can the chain deadlock, or can a `cancel` and a `sync` for the same appointment interleave badly?
   - `RehearsalEngine.honestChoices`: is there still a way to reach a line the facts contradict?
2. **New bugs.** Did any change introduce a bug, for example `StateTransitions.alignProgressWithFacts` when returning to the supported route?

### B. Does it work at a real counter? (most important)
3. **Language at the counter.** The situation card is in English, but Turin office staff often speak only Italian.
   - Is an English-only card actually useful at the counter?
   - Should each card sentence also have a short Italian version for staff to read, reviewed by a native speaker? Apple requires the app to be in English; does an Italian line *shown to staff* conflict with that rule?
   - If yes, what is the smallest honest way to do it (who checks the Italian, how is it labelled)?
4. **"Show to staff" mode.** Should there be a full-screen, large-type view of the card for turning the phone towards the clerk?
   - What exactly should it show?
   - Should it work from the Lock Screen, a widget or a shortcut, so it opens fast while standing in a queue? Or is that over-scoped before February?
5. **After the counter.** The app helps before and during the visit. What should happen right after it?
   - For example, "What did they ask you to do next?" turning into the next task or appointment.
   - Is that loop worth building, or is the Today history from Stage 5c enough?
6. **Day 1 for a real student** (not the demo): install the app, answer the onboarding questions, see Today.
   - Walk through it as a newly arrived PoliTO student.
   - Where would they stop using it?
   - What one thing would make them open it again tomorrow?

### C. Scope and value
7. **Scope.** The app covers Turin / PoliTO / type D study visa only.
   - Is that too narrow for judges, or is it a strength ("done properly for one real place")?
   - How should the app and the essay frame it?
   - Is the content-pack structure a credible path to other cities, or should I not mention expansion at all? (ask Kapil for his preference)
8. **Memorability.** What should a judge remember after 3 minutes? One sentence.
   - Does the current 5-step story deliver it?
   - If not, which step is weakest?
9. **Cut list.** What should I cut or hide before February, because it is unfinished or distracts from the core? Candidates:
   - the worry router (on-device model);
   - read-aloud;
   - the support directory;
   - reminders;
   - the "More details" facts form in the demo.

### D. Trust and process
10. **Source review.** Every `sourcedNote` in `content-en.json` → `story.nextMoves`, and the help topics, must be checked by a person against the live source pages.
    - Give me a practical checklist I can do in one evening: what to check per line, and what to do if a page changed or disappeared.
    - Should the app show a "last checked" date per source?
11. **Usability test** (`docs/USABILITY-TEST.md`, revised with your A–F).
    - Is it ready to run?
    - I can probably recruit from my student community. Is testing with people I know a bias problem, and how do I reduce it? (ask Kapil who is available)
12. **Authored text Kapil must approve:**
    - the scene label;
    - the creator paragraphs (a paraphrase of my account, not my exact words);
    - Sam's description;
    - the next-move suggestions.

    Which of these would you flag as sounding unlike a student, or overclaiming? Quote the line and suggest plainer wording. Do not write my essays.

### E. Plan
13. **Stage 6.** Give me an ordered list of what to build next, with rough effort (S/M/L), for the time left before the 8–28 Feb 2027 submission window.
    - Mark what must be done for submission versus what is a nice-to-have.

## How to answer
- Number your answers 1–13.
- Cite file paths and line numbers.
- Keep **facts about Kapil**, **bugs**, and **product opinions** clearly separate.
- Prefer practical, buildable suggestions over big new features.
- Review only: don't change code or push. Claude will make the changes after I paste your answer back.
