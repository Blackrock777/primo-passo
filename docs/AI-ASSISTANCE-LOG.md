# AI assistance log

Apple's rules require full disclosure of AI assistance. This log is a factual record. The submission essays are written by the student, not by AI.

| Date | Tool | Task | What the student should review/own |
|---|---|---|---|
| 2026-12-08 | Claude Code (Claude Opus 5.5) | Stage 1–2: created the XcodeGen project, data models, JourneyEngine rules, PhraseCardBuilder, file-based ProgressStore, Europe/Rome time helpers, English content JSON drafted from the student's brief and listed sources, the 6-chapter demo story, the Today/My Journey/Help tabs and 28 unit tests | Read and be able to explain: route rules, prerequisite vs parallel logic, why the store is a JSON file and not SwiftData, DST tests, and every sentence of content against its source |
| 2026-12-08 | Codex (OpenAI) | Reviewed the `c2977b8` baseline and wrote the Stage 3 brief: review findings, product direction "Rehearse the moment. Leave with your next move." | Decide which findings you agree with; the brief's direction is your product decision |
| 2026-12-08 | Claude Code (Claude Opus 5.5) | Stage 3: fixed the 10 review findings; added tri-state facts, StateTransitions, schema v2 + migration, honest save/delete/backup handling, scope enforcement, the rehearsal scene, glossary, After the visit, appointments + ReminderService, contextual support; re-read live sources with a web-fetch sub-agent and corrected content; 61 tests; simulator screenshots | Be able to explain: why `nil` ≠ `.notStarted`, why documents are one shared fact, how the newer-schema lock works, and how reminder IDs avoid duplicates. Re-read the rehearsal lines: they are authored by AI from your story, so change them to your own words. Human-review every source |
| 2026-12-08 | Claude Code (Claude Opus 5.5) | Stage 4: researched winner READMEs; wrote the opening counter scene, bookend, Canvas illustration, WorryRouter + on-device classifier, read-aloud, haptics, 4 self-review bug fixes, 9 tests. Authored the staff lines "Permesso di soggiorno?" and "Let me check which procedure applies to you." | Replace the scene wording with your own memory of the moment. Be able to explain why the model can only pick a topic ID and why keyword ties are not guessed. Test on an Apple Intelligence device |

The product idea, personal story, research brief, scope decisions and design direction come from the student.
