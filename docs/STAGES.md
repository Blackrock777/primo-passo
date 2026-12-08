# Stage log

## Stage 1–2 (2026-12-08): first vertical slice
Project, content pack and validator, JourneyEngine, phrase card, 6-chapter demo, Today / My Journey / Help, persistence. 28 tests.

## Stage 3 (2026-12-08): correctness and trust, plus the core experience
Built against the Codex review of `c2977b8`.

### Phase 1: review findings
| # | Finding | Status |
|---|---|---|
| 1 | Newer-schema file could be overwritten | Fixed. `AppModel.storeHealth` locks all writes and the original bytes stay untouched. The only way out is "Start fresh", which moves the file aside. Tested through AppModel. |
| 2 | Route scope not enforced | Fixed. `TaskAccess`: out-of-scope and incomplete profiles get read-only reference tasks everywhere (My Journey, Help, direct links). Writes are refused in `AppModel`. |
| 3 | Card assertions not independently supported | Fixed. Tri-state `SituationFacts` (unknown ≠ no). "Submitted" no longer implies "not issued". Documents are one shared fact, used by both the card and every checklist. |
| 4 | Competing progress states | Fixed. `progress` is the single source of truth; `nil` = unanswered, `.notStarted` = explicit reset. `StateTransitions` owns side-effects. The onboarding answers are derived from progress and written back through transitions. v1 files migrate. |
| 5 | Dishonest persistence failures | Fixed. Saves commit to memory only on success; failures show an alert. Backups have unique names and backup failure propagates. "Delete my local data" removes recovery copies and reports failure. |
| 6 | Duplicate IDs trap | Fixed. Uses `uniquingKeysWith:`, and duplicates are reported as problems. |
| 7 | Institution filtering inconsistent | Fixed. One rule (`isApplicable`): PoliTO-only services need an explicit PoliTO answer, and Help topics use the same rule. Requirements are never filtered; only PoliTO notes are. |
| 8 | Next actions not actionable | Fixed. Every action kind routes somewhere: task, support view, appointment, staff instructions or the profile form. |
| 9 | English formatting | Fixed. `RomeTime.format` sets the en_GB locale explicitly, and the root view sets locale and timeZone for all controls. |
| 10 | Content accuracy | Fixed after re-reading live sources (see CONTENT-REVIEW-CHECKLIST): 4 photos, 2 copies each + A4, duplicate tax code, deposit tip marked editorial, Accommodation Desk wording, desk contacts. Sources marked "checked by AI assistant", not human-reviewed. |

### Phase 2: new experience
- Personal situation card, with "Why this sentence?", large-text mode, and correction at any time
- "Rehearse the counter": an authored branching scene with 4 opening answers, an uncertainty branch, a missing-receipt branch and a request for the next step in writing. No score. Facts go into the card only when the student confirms.
- Contextual glossary (9 terms) in the rehearsal and task details; "One step at a time" reading mode
- After the visit: staff instructions recorded by the student, kept separate from sourced guidance, and fed into the next action
- Appointments: add, edit, delete. `ReminderService` sits behind the injectable `NotificationScheduler`.
- Contextual support: why each service helps, contacts with source and an "Needs internet" label, and saved questions/notes in Help
- Demo re-paced into 6 chapters: moment, words, rehearse, prepare, support, next move

### Validation actually performed
- `xcodebuild test`: **61 tests in 9 suites passed** (iPhone 17 simulator, iOS 27.2 SDK, Xcode 27.2). Zero compiler warnings in app sources.
- Simulator screenshots checked by eye: iPhone light and dark mode, iPhone at the largest accessibility text size (found and fixed broken footer and badge layout), iPad Pro 13" (M5) portrait.
- Static check: the source contains no URLSession, Network framework or NWPathMonitor. The only outbound action is a user-tapped `mailto:` link, labelled "Needs internet".

### Not performed (still open)
- VoiceOver walkthrough on a device or simulator (focus moving to the chapter title is implemented but not listened to)
- Reduce Motion toggled on (code paths exist, not visually checked)
- A real airplane-mode fresh install on a device
- iPad landscape and rotation; iPhone landscape
- Real notification delivery and the permission prompt on a device
- Human review of content against sources (the status still says "checked by AI assistant")

### Deferred on purpose
Foundation Models classifier, PDF export, widgets, Live Activities, App Intents, community platform, decorative map.
