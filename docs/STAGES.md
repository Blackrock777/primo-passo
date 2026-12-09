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

## Stage 4 (2026-12-08): "Make it felt": opening scene, bookend, on-device AI, voice
Codex was unavailable, so Claude did its own review and research instead (see `docs/RESEARCH-WINNERS.md`).

### Why
Recent winners (Unheard, Lost in Letters, Varai, PhoLife, Flourish-Face) share a pattern: the judge *experiences* the creator's problem in the first seconds, then gets a tool, and the app is plainly personal. Primo Passo opened with a paragraph of text, so the judge read about the moment instead of standing in it.

### What changed
- **Opening scene (chapter 1):** a Canvas illustration of the counter with a staff speech bubble, "Permesso di soggiorno?". The judge taps the unfamiliar words (permesso, codice fiscale, ricevuta) to decode them. It is labelled "authored reconstruction, not a transcript", and the creator's "Why I built this" follows.
- **Bookend (chapter 6):** the same counter. The student now holds the card, and the speech bubble is the card's real sentences. Staff answer "Let me check which procedure applies to you", with an honest note that staff still decide.
- **"What's worrying you?" in Help:** an optional on-device Apple Foundation Models classifier (`OnDeviceWorryClassifier`, `@Generable` enum, greedy sampling). It may **only pick one bundled topic ID** and never shows generated text. Keyword matching is used when the model is unavailable, errors, times out (8 s), invents an ID, or is unsure. Ambiguous keyword ties are not guessed. No Private Cloud Compute.
- **"Let the phone say it":** the large card can be read aloud with the built-in en-GB system voice (AVSpeechSynthesizer, offline). The text stays on screen.
- **Haptics:** selection feedback on checklist answers and decoded words; light impact on rehearsal steps.
- **Pacing:** 25 / 35 / 40 / 25 / 25 / 20 s = 170 s (a test enforces ≤ 180 s).
- **Self-review bug fixes:**
  - My Card no longer saves (and alerts) just because the screen appeared.
  - Own questions are no longer tied to the "community" resource.
  - The After-the-visit desk question no longer assumes PoliTO.
  - Going Back in the demo rehearsal resets "applied" state.

### Validation actually performed
- 70 tests in 11 suites pass (iPhone 17 simulator); zero warnings.
- New tests: every model topic maps to a bundled HelpTopic; invented IDs are discarded; unavailable, error and timeout fall back; ambiguous ties are not guessed; opening-scene terms exist in the glossary; pacing is ≤ 180 s.
- Screenshots checked: `stage4-moment.png`, `stage4-bookend.png`.

### Not performed
- The real Foundation Models path on an Apple Intelligence device (the simulator path was only exercised through fakes).
- Help-screen screenshot, read-aloud audio, haptics on a device.
- Everything still open from Stage 3 (VoiceOver, Reduce Motion, airplane mode, rotation, notifications, human content review).

## Stage 5a (2026-12-08): design finish (follows the glass restyle `0c3a7a2`)
Review of the glass restyle found it correct but under-verified and half-finished. This pass:
- **Spacing:** every layout spacing/padding number now uses `Theme.Spacing` (52 replaced; only the Canvas artwork keeps its own geometry).
- **Text weights:** all `.weight(.semibold)` / `.weight(.medium)` became the system `.bold()` or regular weight (swiftui-pro rule).
- **Glass bars:** the story footer and launch actions use `.scrollEdgeEffectStyle(.hard, for: .bottom)`, so text no longer shows muddily between the glass buttons (documented liquid-glass behaviour).
- **Today:** "Your next step" is now a hero card (sage tint, eyebrow label, full-width primary button). The empty-appointments block is compact again, because `ContentUnavailableView` inside a card pushed "Record an appointment" off screen. The hero's icon is hidden at accessibility text sizes.
- **App icon:** an original staircase mark (a student on the first step), generated by `tools/make-icon.swift`.
- **Debug:** `-tab N` launch argument for screenshots.

### Validation actually performed
- 70/70 tests pass; zero warnings; liquid-glass linter: 0 errors, 0 warnings.
- Screenshots checked in `docs/screenshots/stage5/`:
  - launch, words (light and dark), Today (light, dark, accessibility XXXL), My Journey, Help;
  - the home-screen icon (looked at, not saved, because it showed other apps).

### Not performed
- Sheets (profile, appointment editor, after-visit) and the iPad layout.
- Any real-device check.
- Dark-mode Continue colour: it inverts to a light pill. That is a design decision left to the student.

## Stage 5b (2026-12-09): one counter encounter, plus trust fixes
Built from the Codex brief "Make the first three minutes one coherent counter encounter."

### Bugs (each reproduced with a focused regression test, then fixed)
| # | Defect | Fix | Test |
|---|---|---|---|
| 1 | WorryRouter stayed `.working` after `CancellationError` | Returns to `.idle` if still the current question | `cancellationNeverLeavesTheScreenWorking` |
| 2 | Editing the text kept the old question's result | `question` is stored; `textChanged` resets on any real edit | `editingTheQuestionClearsTheOldAnswer`, `aLateAnswerForAnEditedQuestionIsDropped` |
| 3 | Task-group timeout waited for a classifier that ignored cancellation | Unstructured work task + timer + resume-once continuation: a hard UI deadline | `timeoutHoldsEvenWhenTheModelIgnoresCancellation` |
| 4 | Old speech cancellation could switch off new playback | `SpeechBatch` tracks the current utterances; late callbacks from older batches are ignored. Audio session `.playback/.spokenAudio` so it works with the silent switch on | `aLateCancellationFromOldPlaybackIsIgnored` |
| 5 | Older reminder sync could schedule after an edit or delete | Per-appointment operation counter; superseded syncs schedule nothing and undo their part (`.superseded`) | `deleteDuringPermissionCheckSchedulesNothing`, `olderEditCannotOverwriteNewerReminders` |
| 6 | Delete suspended before clearing memory | Memory is cleared before the first `await` | `saveDuringDeleteCannotRestoreDeletedData` |
| 7 | Card facts, progress and v1 data could disagree | `StateTransitions.setFacts` (card → My Journey on the supported route), `permit-submit` preparing/not started → "not submitted", undoing tax-code "Done" clears the derived fact, `alignFactsWithProgress` after v1 migration | suite `FactsAndProgressAgree` |
| 8 | "All original documents" shared the passport fact | `documentID` removed | `broadChecklistItemsNeverConfirmAPassport` |
| 9 | "Passport or national ID" confirmed a passport | `documentID` removed (now a task-local checklist item) | same |
| 10 | "I have none of these" claimed no application | Now "I have none of these with me." → asks for the document name; no fact proposed. "I have not applied yet" is a separate choice | `noneOfTheseDoesNotClaimNoApplication` |
| 11 | "Here it is" without confirmed possession | Removed from the permit line; the receipt answer is "Yes, I have it with me." and records possession | `nothingIsHandedOverUnlessPossessionIsConfirmed` |
| 12 | Demo always concluded "start the permit kit" | `DemoBranch` from confirmed facts: has tax code / issued / submitted / not applied / unsure, each with its own authored, sourced next move | `everyAnswerLeadsToItsOwnNextMove` |

### The new default story (5 steps, target 150 s)
1. **At the counter** (20 s): the reconstruction label comes first, then Kapil's two sentences, the counter, "Permesso di soggiorno?" with "In English: Your residence permit?", and the vocabulary list (tap for meaning).
2. **Find Sam's explanation** (35 s): two questions, one at a time, as stacked choices. "Not sure" is always there. The situation card updates below the questions and marks the new sentences "Just added". The full facts and documents form is behind "More details".
3. **Rehearse the answer** (45 s): the same staff question. **Only answers that match the card are offered**, plus the uncertainty path. No score, no "apply facts" step. "Back one line" and "Try again".
4. **Leave with the next move** (35 s): the answer to "Permesso di soggiorno?" (card sentences chosen **by meaning**, not `prefix(2)`), or a question if nothing is confirmed. Also one sourced next move and one question for a real person, which can be saved.
5. **Back at the counter** (15 s): the same illustration and the same answer. Staff "Let me check which procedure applies to you." Nothing submitted, approved or booked. Kapil's community/PISA paragraphs. "Start my journey" and "Replay the story".

Removed from the demo (still in the personal journey): the checklist tour, the support cards, the sample appointment and reminder preview, and the decode-to-continue chips. AI routing was never in the demo.

### UI and accessibility
- Every forward button says what happens next ("Help Sam answer", "Rehearse with this card", "See Sam's next move", "Back to the counter", "Start my journey"). In-rehearsal "Continue" became "Next line".
- AX1 caps removed from the story footer, launch actions and demo label. At accessibility sizes the controls end the page instead of floating over it.
- Segmented tri-state pickers become stacked choices at accessibility sizes.
- 44 pt targets: "Why this sentence?", glossary links, rehearsal controls, "Change", vocabulary rows.
- VoiceOver focus moves to each new rehearsal line.
- The custom button press animation and "Why this sentence?" respect Reduce Motion.
- The light primary button stays in dark mode; the icon is unchanged.

### Validation actually performed
- `xcodebuild test`: **95 tests in 14 suites pass** (iPhone 17 simulator, iOS 27.2 SDK). Clean build: zero compiler warnings. Liquid-glass linter: 0/0/0.
- Simulator screenshots checked by eye (`docs/screenshots/stage5b/`):
  - all 5 steps in light mode, steps 1, 2 and 4 in dark mode;
  - AX5 (step 2, step 3, launch) and Increase Contrast (step 2);
  - the unsure branch (steps 3 and 4);
  - iPhone 17e, and iPad Pro 13" steps 2 and 4.
- These are first-screen captures only; content below the fold was not seen in screenshots.
- Icon rendered at 60 pt and 29 pt: readable at 60 pt; at 29 pt the steps merge into one shape.

### Not performed
- **Usability test with people**: plan in `docs/USABILITY-TEST.md`, not yet run.
- **Device and accessibility checks**: VoiceOver, Reduce Motion, Reduce Transparency, landscape, narrow iPad windows, sheets with the keyboard visible, read-aloud with the silent switch, any real device.
- **Apple's 2027 rules**: the final check of the published rules (App Playground vs Xcode project) is still open.

## Stage 5c (2026-12-09): finish the trust fixes, lighter story steps
Built from Codex's review of Stage 5b. **Not committed or pushed** (per the brief).

### Corrections to Stage 5b
- "All 12 fixed" was too strong. Codex reproduced remaining problems in fixes 3, 4, 5, 7 and 10–12.
- The rehearsal was not "honest by construction": a choice with no fact patch was always offered.
- The creator paragraphs are an authored paraphrase of Kapil's account, not his verbatim words. Kapil approves them.

### Correctness (each with a regression test)
| Area | Change | Tests |
|---|---|---|
| Reminders | All scheduling, cancelling and reconciling run one at a time in order (`ReminderService.enqueue`). A sync re-checks it is current before each add. A failed add removes what it added (`.failed`). `reconcile(current:)` reads appointments when it runs, not when it was called | `deleteDuringFirstAddLeavesNoOrphan`, `newerEditSurvivesAnOlderSuspendedAdd`, `reconcileNeverRemovesAnAppointmentSavedDuringIt`, `partialSchedulingIsUndoneAndReportedAsFailed`, `olderEditCannotOverwriteNewerReminders` (rewritten) |
| Worry router | Owns its lookup (`start`, `cancel`, cancelled when the Help tab disappears). At most one model call in flight (`InFlightCounter`). While a call that timed out is still running, new questions use keywords | `timeoutReturnsAnImmediateResult`, `cancellationBeforeTheGateIsInstalledStillThrows`, `competingResultAndTimeoutResumeExactlyOnce` (×200), `aStuckModelCallIsNotRepeatedForLaterQuestions`, `leavingTheScreenCancelsTheOwnedLookup` |
| Read-aloud | Explicit session lifecycle: activates on tap; if that fails, nothing is spoken and an error is shown; deactivates with `notifyOthersOnDeactivation` on stop or finish; stops on an interruption. Safety argument for `nonisolated(unsafe)` written down | Existing `SpeechBatch` tests cover **bookkeeping only**. Audio behaviour is untested; it needs a device |
| Withdrawn facts | "Not sure" after "submitted" clears `permit-submit` and fingerprinting status to unanswered. "Not sure" after "not applied" clears a not-started/preparing status | `withdrawingAConfirmationClearsTheStatusItImplied` |
| Issued permit | `JourneyEngine.route(for: JourneyState)`: a confirmed issued permit → out of scope (existing permit), used by `AppModel.route`, `plan` and `setFacts`. Progress is kept, read-only. On return to the supported route, progress is aligned with the card | `anIssuedPermitEndsFirstApplicationGuidanceButKeepsHistory`, `returningToTheSupportedRouteRecordsWhatTheCardConfirms` |
| Rehearsal honesty | `RehearsalChoice.requires` (what the label states) and `RehearsalNode.claims` (what the student line states). A choice is offered only if its patch, its requirement and its next line's claim are all confirmed. The validator requires honest choices with nothing confirmed | `receiptKnownTrueFalseAndUnknownThroughTheUncertaintyBranch`, `everyFactCombinationHasHonestPathsToAnEnd` (all 27 permit-fact combinations) |
| v1 documents | Only same-meaning items migrate: `tc-visa`→visa, `ps-originals`→passport, `qf-receipt`→permit-receipt. Ambiguous items stay in the checklist; conflicting answers stay unknown | `v1DocumentAnswersMigrateOnlyWhereTheMeaningIsTheSame` |
| Demo branch | "Has a tax code" needs the explicit "already has an assigned code" answer. "No" in More details is not enough | `notAFirstRequestIsNotTheSameAsHavingACode`, `branchFollowsConfirmedFacts` |
| Wording | Support questions no longer assume a first request. Next moves are split into `sourcedNote` + `sourceIDs` and a labelled "Primo Passo suggests" `suggestion`. The receipt answer is explicit. Sam's scope (fictional, type D, PoliTO) is in step 2 | `savedQuestionsDoNotAssumeAFirstRequest` (×4), `storyFieldsAreExplicitAndSourcedSeparately` |
| Today | "Past appointments (n)" link to a history list, so past visits stay editable | none (UI) |

### UX
- **Step 1:** short label "Illustrative scene inspired by my experience." with "About this scene" for the full note. Explicit `creatorOpeningParagraphs` / `creatorClosingParagraphs`; Settings shows both. Smaller illustration. The English meaning is in the bubble. One glossary link replaces the vocabulary list. The Sam card is removed.
- **Step 2:** one active question; answered ones collapse to a one-line summary with "Change". A compact live "What Sam can say now" card under the questions marks added (+) and removed (struck-through) sentences; "Not sure" says it adds nothing. "See the full card" opens a sheet. VoiceOver announces only the change.
- **Step 3:** until the exchange ends, the footer shows a secondary "Skip to the next move" instead of the primary button.
- DEBUG `-scrollToBottom` launch argument for below-the-fold screenshots.

### Validation actually performed
- `xcodebuild test`: **115 tests in 17 suites pass**, 4 consecutive runs (iPhone 17 simulator, iOS 27.2 SDK). Clean build: zero warnings. Liquid-glass linter: 0/0/0.
- Screenshots checked by eye, in `docs/screenshots/stage5c/`:
  - steps 1–5, top and bottom of each, iPhone 17 light;
  - the not-sure branch in step 2;
  - the issued branch in step 4;
  - AX5 for step 2, top and bottom, and for step 3;
  - iPad Pro 13" dark, steps 1 and 2.

### Still pending (not done, not claimed)
- Real-device test: read-aloud with the silent switch, interruptions, ducking with VoiceOver; notifications; the on-device model.
- A VoiceOver pass and the usability test (revised plan in `docs/USABILITY-TEST.md`).
- Human source review of every `sourcedNote`.
- Kapil approves or rewrites the creator paragraphs, the scene label and all authored lines.
- Icon legibility at 29 pt: ask Kapil.
- **Packaging:** Codex checked Apple's 2027 rules. An Xcode app project is accepted, so no `.swiftpm` is needed. The ZIP (≤ 500 MB) must include the generated `PrimoPasso.xcodeproj`, not only `project.yml`.

## Stage 6 (2026-12-09): the real visit loop
Built from Codex's response to the Stage 5c handoff. Stage 5c was pushed first (`8bb7e1d`) so Codex can review its actual source.

### Already in place before this stage (finished, not rebuilt)
Codex pointed to these:
- the staff card (`LargeCardView`);
- after-visit recording (`AfterVisitView`, `InstructionsView`);
- staff instructions on Today;
- per-source dates (`SourceRecord`).

### Changes
| Area | Change | Tests |
|---|---|---|
| Reminders: stalled system | The caller gets `.delayed` after `responseTimeout` (10 s). The wait is not cut short while the permission prompt is open. The queue keeps its order and drains when the system answers. Launch reconciliation removes leftovers | `aStalledSchedulerIsReportedAndTheQueueRecoversInOrder`, `thePermissionPromptIsNotCutShort` |
| Reminders: ordering | `cancel` now uses the same `enqueue` as sync and reconcile. Invariants are documented on `enqueue` | `aFailureDoesNotStopTheNextOperation`, `deletingThenRecordingANewAppointmentKeepsOnlyTheNewOne` |
| Reminders: consequences | Profile answers, card facts and My Journey all go through `commitJourney`. A step that *becomes* done or not applicable stops its appointment's reminders. A reminder chosen later for an already-finished step is left alone | `completingAStepFromTheProfileClearsItsRemindersLikeMyJourneyDoes`, `aReminderChosenLaterForAFinishedStepIsLeftAlone` |
| After the visit | Outcomes: bring a document / come back for an appointment / ask a person or office / not sure, save a note. The sheet previews "Your next step" before saving. Bring-a-document takes an optional ready-by date and visit. Come-back opens the appointment editor; cancelling it keeps "Record the date" on Today. Each instruction has an editable detail screen with Done. Done never marks an official step complete or records a document | suite `AfterTheVisit` (7 tests, including loading pre-Stage-6 data) |
| Today | The primary action opens the instruction itself. Ordering: earliest ready-by, then oldest. An approaching visit lists what staff asked you to bring. "Who can help with this" plus an offline note. Parallel steps are links. "Show my card" opens the staff card in one tap; an empty card is never shown | covered by the plan tests above |
| Staff card | "My situation", the confirmed facts, then the two requests (which procedure; write down the next step), Close. Read-aloud is optional, below a divider. No sources, editing or explanations | screenshot only |
| First setup | Progress questions sit behind "I have already started some steps" (off for new students). Hiding them discards unsaved answers there | none (UI) |
| Demo | "More details" removed from the three-minute path; the full facts editor stays in personal mode | existing demo tests |
| Copy | Scene note, Sam's description and the not-applied suggestion (Patronato, which is in PoliTO's source). See "Wording for Kapil" | `momentTermsAreGlossaryEntries` (still "not a transcript") |
| Sources | `humanCheckedOn` and `checkLine`: "Checked by a person on …" only with a real date; otherwise "Read … · not yet checked by a person". The validator rejects a person-checked status with no date. `tools/make-source-review.py` generated `docs/SOURCE-REVIEW-SHEET.md` (99 rows) *(replaced in Stage 6b: the rerun erased human work)* | `aReadingDateIsNeverShownAsAPersonsCheck` |
| Rehearsal | Hand-written meaning rules, independent of `patch`/`requires`/`claims`, checked on every reachable line for all 27 combinations. A guard test fails if the content ever states a fact dimension the walk doesn't cover. Back, restart and answer changes in the demo are also covered | `noReachableLineOrOfferedChoiceSaysSomethingUnconfirmed`, `theWalkCoversEveryFactTheContentCanState`, `changingTheAnswerRestartsTheExchangeAndBackStaysHonest` |
| Facts | Idempotent normalisation; an unrelated edit doesn't restore a withdrawn answer; leaving the route keeps records, read-only | suite `Stage6Facts` |

### State transitions (Codex question 2)
| Start | Action | Result |
|---|---|---|
| Pilot, nothing recorded | Card: submitted = yes | `permit-submit` = submitted |
| permit-submit submitted, fingerprinting waiting | Card: "Not sure" | both statuses unanswered; Today stops suggesting fingerprinting |
| Card: not applied, nothing in progress | Card: "Not sure" | nothing to clear |
| permit-submit not started (from "not applied") | Card: "Not sure" | permit-submit unanswered |
| Withdrawn submitted | Card: passport = have | submitted stays unknown; status stays unanswered |
| Any pilot state | Card: issued = yes | route → out of scope (existing permit); progress kept, read-only; no first-application step |
| EU route, card submitted = yes | Profile → pilot, no progress answers | permit-submit = submitted (aligned with the card) |
| Pilot | Profile → EU | notes and instructions kept; checklist read-only |
| v1 file with `tc-passport`, `qf-originals`, `pk-enrolment` | Migrate | checklist values kept; no document fact set |
| Any | Normalise twice | identical state |
| Appointment for health cover with reminders | Profile: health cover = have receipt | reminders cancelled; appointment kept |

### Validation actually performed
- `xcodebuild test`: **134 tests in 23 suites pass**, 4 consecutive runs (iPhone 17 simulator, iOS 27.2 SDK). Clean build: zero warnings. Liquid Glass linter: 0/0/0.
- One test was timing-sensitive on its first full run (`thePermissionPromptIsNotCutShort`, 50 ms limit under load). The margins were widened; the behaviour was not changed.
- Screenshots in `docs/screenshots/stage6/`, checked by eye:
  - Today with a recorded instruction (seeded with the DEBUG `-seedPersonal` flag);
  - the staff card at default size and at AX5;
  - demo step 2 without "More details".

### Not done, and why
- **No bilingual staff text.** Apple's published rule says "All content must be in English". Kapil may ask Apple; Claude does not contact Apple for him.
- **No widgets, shortcuts or Lock Screen card.** Deferred until the basic path is tested.
- **No city selector or expansion work.** Scope stays a Turin pilot: the route engine supports Turin situations, and PoliTO-only services need an explicit PoliTO answer. Copy should say "Turin", with PoliTO details where they apply.

### Still pending
- Real-device checks: offline launch, model unavailable, VoiceOver, AX5, speech interruptions, notifications, persistence.
- The usability study.
- Human source review (fill in the sheet).
- Kapil's wording decisions.
- The icon.

### Wording for Kapil (answer before submission)
1. Codex's B: "I built Primo Passo to help the next student explain their situation and know what to do next." Use it, or keep your current sentence?
2. Codex's C: "I also didn't know who to ask for help. I hadn't heard of PISA." Use it, or keep the current longer sentence?
3. The scene note now reads: "The dialogue and Sam are fictional. It is not a transcript, and real offices may ask different questions." Is that accurate to you?
4. Do you want expansion mentioned at all? The truthful line is: "The guidance is separated from the interface so another reviewed local guide could be added."
5. Will you ask Apple whether an Italian staff-facing line is allowed? It stays out unless Apple says yes.

## Stage 6b (2026-12-09): reliability and trust pass
Built from Codex's static review of `cdb58e0`. Codex did not run Xcode, so its review is a code reading, not a device or live-source check.

### Codex's five findings
| # | Finding | Resolution | Tests |
|---|---|---|---|
| A | Saving an older instruction draft could undo Done or drop a follow-up link | The editor holds only the fields it owns (`AppModel.InstructionEdit`: detail, document, ready-by, visit). `editInstruction` writes only those. Done, the link, the kind and the recorded date are always read live | `anOlderEditorDraftCannotUndoDoneOrTheFollowUpLink`, `aFailedEditChangesNothing` |
| B | A follow-up could not come back after its appointment was deleted or Done was turned off | Explicit lifecycle. Deleting a linked appointment asks whether the visit still has to happen: "ask me for the new date" reopens the instruction; "no longer needed" keeps it done. Either way the link is cleared. Turning Done off on a "come back" means "record it again" and clears the link (the old appointment stays). "Record a different date" relinks. A link to a missing appointment never hides an open instruction. Deleting a visit keeps what-to-bring items but unlinks them | `deletingTheRecordedAppointmentAsksForTheDateAgain`, `deletingItAsNoLongerNeededKeepsItDone`, `reopeningMeansRecordItAgainAndKeepsTheOldAppointment`, `aLinkToAMissingAppointmentNeverHidesAnOpenInstruction`, `recordingADifferentDateRelinks`, `deletingAVisitKeepsWhatToBringButUnlinksIt` |
| C | Rerunning the review script erased human review work; contact IDs repeated | Replaced by `tools/source_review.py` and a durable `docs/SOURCE-REVIEW.csv` with stable row IDs. Merge rules: unchanged rows keep their review; changed text or URL becomes "changed: recheck" (passage kept, old decision moved to notes); removed rows with work are kept. Writes are atomic. Coverage grew from 99 to 193 rows: what-if-missing, glossary detail, resource "why it helps", offers, contact notes, scope messages, help topics' resource sources, and the staff/guide lines and notes of the rehearsal. Contacts are keyed by kind and value | `tools/test_source_review.py`: 7 tests (second run keeps work, changed claim flagged, changed URL flagged, removed rows kept, unique IDs, coverage, never marks reviewed) |
| D | "I have none of these with me" claimed more than receipt = no | Narrowed to "I do not have the post-office receipt with me." (choice and spoken line). Every student line and every choice is now classified as factual (with a hand-written rule) or non-assertive, and the test fails if any ID is unclassified. The fact-dimension scan uses reflection, so a new `FactPatch` property is noticed automatically. The 27-state walk stays | `everyStudentLineAndChoiceIsClassified`, `noReachableLineOrOfferedChoiceSaysSomethingUnconfirmed`, `theNoReceiptLineIsAboutTheReceiptOnly`, `theWalkCoversEveryFactTheContentCanState` |
| E | A never-returning system call blocks the queue; cleanup callers had no bounded answer; the permission exception was service-wide | The queue still never skips work (skipping could leave a stale reminder). Bounded answers: sync gives `.delayed`; `reconcile` returns `false`; deleting all data finishes and says cleanup is waiting. `settled()` and `drained()` drive a visible "Reminder changes are waiting" note on Today. Launch reconciliation finishes cleanup interrupted by closing the app. The permission exception now belongs only to the request that opened the prompt (`permissionOwner`) | suite `ReminderLiveness`: never-returning call (bounded, visible, late completion removed), delete-all while stuck, reopened app finishes cleanup, queued caller does not inherit the prompt exception |

**What is bounded, precisely** *(corrected in Stage 6c; the first version said "every caller", which was too broad):*
- `sync`, `reconcile` and `settled` return within `responseTimeout`. The exception: `sync` keeps waiting while *its own* permission request is outstanding.
- Background drain observers (`drained`, `idle`) and the scheduling queue itself can wait indefinitely.
- Recovery after a restart is conditional on the system responding then.

### Validation actually performed
- `xcodebuild test`: **147 tests in 24 suites pass**, 4 consecutive runs (iPhone 17 simulator, iOS 27.2 SDK). Clean build: zero warnings. Liquid Glass linter: 0/0/0.
- `python3 -I tools/test_source_review.py`: 7 tests pass.
- Simulator screenshots in `docs/screenshots/stage6b/`: Today in dark mode and at AX5 (text wraps and scrolls), plus the unsure rehearsal branch.

### Human validation: not done (needs a device or people)
| Check | Status |
|---|---|
| Airplane mode on a real iPhone | pending |
| VoiceOver: reading order of Today, the staff card, the after-visit sheet | pending |
| Largest Dynamic Type on a device | simulator screenshots only |
| Reduce Motion | pending (code respects it; not observed) |
| Notifications denied | covered by fake-scheduler tests only |
| Foundation Models unavailable | keyword fallback tested with a fake only |
| First-time user timed through the demo without coaching | pending (`docs/USABILITY-TEST.md`) |
| Human source review | **0 of 193 rows reviewed** (227 after Stage 6c) |

This is not submission-ready: the human checks above are still open.

## Stage 6c (2026-12-09): restart recovery, legacy repair, review fingerprints
Built from Codex's review of `9a3b7c3`. Codex's verdicts:
- **A:** resolved.
- **B:** resolved for new operations; legacy state still open.
- **C:** still open.
- **D:** resolved.
- **E:** callers bounded; restart recovery still open.

| Item | Change | Tests |
|---|---|---|
| E: restart recovery | Launch reconciliation (`reconcile(current:restore: true)`) now compares the system's pending reminders *and their fire dates* with the saved appointments. It removes unwanted ones, and re-adds chosen ones that are missing or have the wrong date, but only if permission was already given: launch never prompts. Without permission, Today shows "Some reminders are not set" with **Set them now** (`retryReminders`), which may prompt because the student asked. Notifications off: nothing to retry. Banner wording now says recovery depends on the system responding. One queue observer at a time | `restartFinishesAnInterruptedDeletion` (cancel really queued behind a stuck call), `restartRestoresAnInterruptedFirstScheduling`, `restartReplacesRemindersLeftWithAnOldDate` (same IDs, new dates), `restartNeverPromptsAndOffersARetry`, `restartRespectsNotificationsBeingOff` |
| B: legacy orphans | `StateRepair.repairOrphanFollowUps` at load changes only one exact state: a "come back" instruction, done, linked to a missing appointment. It is reopened with `recordedAppointmentMissing`, and Today explains that the recorded appointment is no longer in the app (record it again, or mark done). Other completed instructions are untouched. The repair is saved | `aSavedStage6OrphanIsReopenedWithAnExplanationAndNothingElseChanges` (a real saved file) |
| C1: fingerprints | Each row has an `applicability` column (required/optional, PoliTO-only, provenance, contact status). The fingerprint covers text + applicability + source URLs + source scope | `test_a_scope_change_asks_for_a_recheck`, `test_an_optional_flag_change_asks_for_a_recheck` |
| C2: reappearance | A row back after "removed from app" becomes "reappeared: recheck"; the old review moves to notes | `test_a_restored_row_is_rechecked_with_history` |
| C3: attribution | History keeps the reviewer, date, decision and the claim fingerprint it applied to | `test_a_change_keeps_the_reviewers_name_in_history` |
| C: coverage | `FIELD_POLICY` classifies every field of every content entity as reviewed or excluded with a reason; a new field fails the test. Questions are now listed (they can carry assumptions). Task order (comes after / alongside) is a row. 227 rows | `test_every_content_field_is_classified_exactly_once`, `test_every_covered_text_field_produces_rows` |
| D: test | Factual and non-assertive sets asserted disjoint. Limitation documented: rules are keyed by ID, so reworded lines need a person to re-read the rule | `everyStudentLineAndChoiceIsClassified` |

### Validation actually performed
- `xcodebuild test`: **152 tests in 24 suites pass**, 4 consecutive runs (iPhone 17 simulator, iOS 27.2 SDK). Clean build: zero warnings. Liquid Glass linter: 0/0/0.
- `python3 -I tools/test_source_review.py`: 12 tests pass. `docs/SOURCE-REVIEW.csv` regenerated: 227 rows, all "not reviewed"; a second run changes nothing.

### Still not done
- Device checks, VoiceOver, the usability session, and human source review (0 of 227).
- Not submission-ready.
