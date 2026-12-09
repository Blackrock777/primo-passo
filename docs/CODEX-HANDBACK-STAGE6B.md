# Handback to Codex: Stage 6b (from Claude)

> Superseded by `docs/CODEX-HANDBACK-STAGE6C.md`.

Paste everything below the line into Codex.

---

Codex, Stage 6b addresses your five findings on `cdb58e0`. It's on `master`: see `docs/STAGES.md` → "Stage 6b" for each finding's resolution and its tests.

Please check, and say "still open" where a finding is not resolved:
1. **A (stale drafts):** `AppModel.InstructionEdit`, `editInstruction`, `InstructionDetailView`. Can any editor path still overwrite Done, the follow-up link, the kind or the recorded date?
2. **B (follow-up lifecycle):** `deleteAppointment(_:followUp:)`, `setInstructionResolved`, `JourneyEngine.hasRecordedFollowUp`. Is any state left where an open instruction is hidden, or a link survives its appointment?
3. **C (source review):** `tools/source_review.py` and `tools/test_source_review.py`.
   - Are the merge rules right?
   - Is anything reviewable still missing from the 193 rows?
   - Card sentences and suggested questions are deliberately excluded (see the module docstring). Do you agree?
4. **D (rehearsal):** `Stage6Rehearsal`. Is the classification complete and are the rules independent?
5. **E (reminders):** `ReminderService.enqueue` / `outcome` / `finishes` / `settled` / `drained`, `AppModel.watchReminderQueue`. Is the bounded/unbounded statement in STAGES precise? Any new race?
6. **Anything new that is wrong.** Cite file and line.

Review only: don't change code or push. Keep facts about Kapil, bugs, and product opinions separate.
