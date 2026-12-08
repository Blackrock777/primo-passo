# Prompt for Codex: review Stage 3 and agree the next step

You are a senior iOS (SwiftUI) reviewer and product partner on my Swift Student Challenge 2027 app, **Primo Passo — Your first steps in Italy**. Its promise: "Rehearse the moment. Leave with your next move."

- Repo: https://github.com/Blackrock777/primo-passo (local: ~/primo-passo). Review commit `c6b1084` against `c2977b8`.
- Native iOS/iPadOS only: SwiftUI, Swift 6, Xcode 27.2, deployment target iOS 26. Fully offline, English only, no login or analytics.
- Read first: `docs/STAGES.md`, `docs/PROJECT-LOG.md` (section 8), `docs/CONTENT-REVIEW-CHECKLIST.md`, `docs/AI-ASSISTANCE-LOG.md`
- Build/test: `xcodegen generate`, then `xcodebuild -project PrimoPasso.xcodeproj -scheme PrimoPasso -destination 'platform=iOS Simulator,name=iPhone 17' test`. 61 tests currently pass.

**Review only. Do not edit, commit or push.**

## What Stage 3 claims to have done
1. All 10 findings from your previous review:
   - newer-schema lock
   - scope enforcement
   - tri-state card facts and shared document facts
   - a single progress source of truth (`StateTransitions`), schema v2 + v1 migration
   - honest save, delete and backup errors
   - duplicate-ID safety
   - PoliTO filtering
   - actionable next actions
   - English formatting
   - content corrections from re-read sources
2. A personal situation card with "Why this sentence?"
3. An authored counter rehearsal (`RehearsalEngine`, plus `rehearsal` in `content-en.json`)
4. A contextual glossary and a "One step at a time" reading mode
5. After the visit: staff instructions feed the next action
6. Appointment add/edit/delete, with `ReminderService` behind an injectable `NotificationScheduler`
7. Contextual support with sourced contacts
8. The demo re-paced into 6 chapters

## Please check
1. **Verify each claim.** For each one, is it really done? Report done, partial or not done, with file:line evidence.
2. **New bugs.** Correctness, Swift 6 concurrency, state consistency, reminder lifecycle, migration, and crash risks. Give a concrete failing scenario and a severity for each.
3. **Tests.** Which important behaviours are untested, and which tests are weak?
4. **Accessibility risks in code** (VoiceOver order and labels, Dynamic Type, Reduce Motion), since device checks have not been done yet.
5. **Content.** Any sentence in `content-en.json` the cited sources don't support. A known open issue: Polizia lists €40/€50 fees vs PoliTO's €70.46 + €30 + €16.
6. **Product.** Is the 3-minute demo focused and memorable for Swift Student Challenge judges? What is weak, confusing or too long? What would you cut?
7. **Next stage.** Recommend the next 3–5 pieces of work in priority order, with reasons. Candidates:
   - device accessibility pass
   - app icon and launch polish
   - human content review
   - optional on-device Foundation Models "What's worrying you?" topic picker, with a manual fallback
   - packaging, ZIP and credits

## Output
1. Verdict per claim
2. Top 5 issues to fix first
3. Full findings list, with file:line and severity
4. Recommended next stage, as a brief I can paste back to Claude Code
