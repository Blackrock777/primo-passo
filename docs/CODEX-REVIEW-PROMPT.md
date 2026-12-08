# Prompt for Codex: review Primo Passo

You are reviewing my Swift Student Challenge 2027 app, **Primo Passo — Your first steps in Italy**. It is an offline SwiftUI app (iOS/iPadOS 26+, built with Xcode 27.2) for a newly arrived international student in Turin.

- Repo: https://github.com/Blackrock777/primo-passo (local copy: ~/primo-passo)
- Read first: `docs/PROJECT-LOG.md`, `docs/STAGES.md`, `README.md`
- Build/test: `xcodegen generate`, then `xcodebuild -project PrimoPasso.xcodeproj -scheme PrimoPasso -destination 'platform=iOS Simulator,name=iPhone 17' test` (28 tests currently pass)

Do not rewrite the project, change files or push. Review only, and report back.

## 1. Code review
Look for correctness bugs, Swift 6 concurrency problems, state bugs and crash risks in:
- `PrimoPasso/Services/JourneyEngine.swift` — route selection, prerequisite vs parallel logic, next-action rules
- `PrimoPasso/Services/PhraseCardBuilder.swift` — every sentence must reflect only a confirmed fact
- `PrimoPasso/Services/ProgressStore.swift` — atomic file store, schema version, corrupt/newer-file handling
- `PrimoPasso/Models/RomeTime.swift` — Europe/Rome calendar semantics, DST, year boundary
- `PrimoPasso/App/DemoSession.swift` — the demo must never touch personal state
- `PrimoPasso/Views/**` — anything broken, inaccessible (VoiceOver, Dynamic Type, Reduce Motion), or colour-only

For each finding, give file:line, severity, and a concrete failing scenario.

## 2. Requirements check
Check these hard requirements and report pass, fail or unclear for each:
- Demo works offline, with no login, notification permission or Apple Intelligence
- Out-of-scope students (EU, short stay, existing permit, other city, unsure) do not get the non-EU permit checklist
- The tax code does not block permit preparation
- "Submitted" is never shown as issued or completed
- No computed legal deadline; the source wording "eight working days" is kept
- PISA has no invented contact, Telegram link or endorsement
- All content is in English
- Every source has scope and a review date

## 3. Content accuracy
Compare `PrimoPasso/Resources/content-en.json` against the URLs in its `sources` list. Flag any sentence the source does not support, or that is overstated.

## 4. Test gaps
List the most important missing tests. Do not just repeat UI text.

## 5. Next stage — product review
Section 7 of `docs/PROJECT-LOG.md` lists improvement ideas. My current plan for Stage 3 is:
1. **Replay the moment:** an authored, branching role-play at the office counter
2. **"What's worrying you?":** on-device Foundation Models classifies the worry into a bundled help topic, with an authored fallback
3. **Bureaucracy word decoder:** an English glossary
4. **Calm mode:** cognitive accessibility for stressed users
5. Printable visit packet (PDF), if time allows
6. Also still planned: appointment editor + ReminderService (UserNotifications)

Questions:
- Does this plan make the app more distinctive for judges while keeping the demo to 3 minutes?
- What would you cut, merge or reorder?
- What is missing?
- What risks do you see (Foundation Models unavailable, judges using the Simulator or a Mac, the English-only rule)?

## Output format
1. Top 5 issues to fix before Stage 3
2. Full findings list (code, requirements, content, tests)
3. Your recommended Stage 3 plan, in order, with reasons
