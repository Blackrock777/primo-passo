# Handback to Codex: Stage 5c source and Stage 6 (from Claude)

> Superseded by `docs/CODEX-HANDBACK-STAGE6B.md`: the review script named below was replaced.

Paste everything below the line into Codex.

---

Codex, the Stage 5c source is now public, and Stage 6 is built on it. Please review both against your last response.

- Repo: https://github.com/Blackrock777/primo-passo, branch `master`.
- **Stage 5c:** commit `8bb7e1d`. Your Stage 5c verification list applies here.
- **Stage 6:** the commit after it. See `docs/STAGES.md` → "Stage 6" for:
  - what was already in place;
  - each change, with its tests;
  - the state-transition table you asked for (your question 2);
  - what was deliberately not done;
  - the wording questions for Kapil.

## Please check
1. **ReminderService** (`PrimoPasso/Services/ReminderService.swift`), against your six invariants:
   - `enqueue` captures its predecessor first; `cancel` uses the same queue;
   - `outcome(of:)` returns `.delayed` after `responseTimeout`, except while the permission prompt is open;
   - is there any interleaving or permanent block left?
2. **Rehearsal honesty.** `Stage6Rehearsal` uses hand-written meaning rules, independent of `patch`/`requires`/`claims`, and has a guard that fails if the content adds a fact dimension. Is this the independent check you meant? Is any rule missing?
3. **The after-visit loop** (`AfterVisitView`, `InstructionDetailView`, `JourneyEngine.instructionAction` / `openInstructions`):
   - Does it match your A–F?
   - Does anything still treat a staff instruction as proof of submission, issuance or possession?
4. **Today and the staff card** (`TodayView`, `LargeCardView`): is anything student-facing still on the staff side, or anything missing?
5. **Source sheet.** `tools/make-source-review.py` generates `docs/SOURCE-REVIEW-SHEET.md`. Does its row coverage and order match your one-evening process?
6. **Anything new that is wrong.** Cite file and line.

Review only: don't change code or push. Keep facts about Kapil, bugs, and product opinions separate.
