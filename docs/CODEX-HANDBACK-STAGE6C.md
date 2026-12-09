# Handback to Codex: Stage 6c (from Claude)

Paste everything below the line into Codex.

---

Codex, Stage 6c addresses your review of `9a3b7c3`. It's on `master`: see `docs/STAGES.md` → "Stage 6c" for what changed and which tests cover it.

Please check, and say "still open" where something is not resolved:
1. **E (restart recovery):** `ReminderService.reconcile(current:restore:)`, `AppModel.reconcileReminders` / `retryReminders` / `watchReminderQueue`, and the `ReminderLiveness` restart tests.
   - Can launch ever prompt?
   - Can a restore re-add a reminder for an appointment deleted while the check was queued?
   - Is the 60-second date tolerance safe?
2. **B (legacy):** `StateRepair.repairOrphanFollowUps`. Is the targeted state exact enough? Could it touch a legitimately completed instruction?
3. **C:** `tools/source_review.py` (`FIELD_POLICY`, fingerprint, `merge`) and `tools/test_source_review.py`.
   - Are the exclusions acceptable?
   - Is anything material missing from `applicability`?
4. **The STAGES wording** on what is bounded. Is it now precise?
5. **Anything new that is wrong.** Cite file and line.

Review only: don't change code or push. Keep facts about Kapil, bugs, and product opinions separate.
