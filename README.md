# Primo Passo — Your first steps in Italy

**Rehearse the moment. Leave with your next move.**

An offline SwiftUI app that helps a newly arrived international student in Turin understand their next step, prepare documents and a clear explanation for an office visit, remember appointments, and find people who can help.

Swift Student Challenge 2027 project (in progress). English-only challenge edition.

## Requirements
- Xcode 27.2 (verified locally, iOS 27.2 SDK, Swift 6.4.2). Apple's 2027 rules require Xcode 27 / Swift Playground 4.7 or later. Re-check before packaging.
- Deployment target: iOS/iPadOS 26.0 (the minimum OS the app runs on; separate from the Xcode version used to build it).
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) to regenerate the project from `project.yml`.

## Build and test
```sh
xcodegen generate
xcodebuild -project PrimoPasso.xcodeproj -scheme PrimoPasso \
  -destination 'platform=iOS Simulator,name=iPhone 17' test
```
Debug-only launch arguments: `-demoChapter N` (0–5) opens the story at a chapter with sample answers; `-openJourney` opens the tabs.

## Architecture
| Piece | File | Role |
|---|---|---|
| ContentRepository | `Services/ContentRepository.swift` | Loads `content-en.json` and validates every source, task, resource and dependency reference, plus prerequisite cycles |
| JourneyEngine | `Services/JourneyEngine.swift` | Deterministic route selection and next-action rules. No AI. |
| PhraseCardBuilder | `Services/PhraseCardBuilder.swift` | Authored situation card built from tri-state facts, with "why" reasons; also the rehearsal engine |
| ProgressStore | `Services/ProgressStore.swift` | Atomic Codable file store, schema v2 with v1 migration. A newer schema locks writes; unreadable files are moved aside with unique names |
| StateTransitions | `Services/StateTransitions.swift` | The only way task statuses change; keeps tasks, card facts and later steps consistent |
| ReminderService | `Services/ReminderService.swift` | Notification scheduling behind an injectable `NotificationScheduler`; deterministic IDs |
| WorryRouter | `Services/WorryRouter.swift` + `OnDeviceWorryClassifier.swift` | "What's worrying you?": the on-device Foundation Models picks one bundled topic ID; keyword fallback; never shows generated text |
| SpeechService | `Services/SpeechService.swift` | Reads the large card aloud with a built-in English voice (offline) |
| CounterScene | `Views/Components/CounterScene.swift` | Original Canvas illustration used for the opening scene and closing bookend |
| RomeTime | `Models/RomeTime.swift` | Europe/Rome calendar maths and an injectable clock |
| DemoSession | `App/DemoSession.swift` | The 3-minute story. Runs in memory with its own store and never touches personal state |

Editorial content (`Resources/content-en.json`) is kept separate from user state (`JourneyState`).

See `docs/` for stage notes, the AI-assistance log and the content-review checklist.

## Stage 4 highlights
- The story opens **at the counter**: tap "permesso", "codice fiscale" and "ricevuta" to decode them, then read why I built this.
- It closes at **the same counter**, with the student holding their card.
- Help has **"What's worrying you?"**: Apple's on-device model (when available) picks one of the app's own topics, with a keyword fallback. Everything stays on the phone.
- The large card can **speak** with a built-in voice.

See `docs/STAGES.md` and `docs/RESEARCH-WINNERS.md`.

## Design (Stage 5a)
- Built with the **swiftui-pro** (Paul Hudson) and **liquid-glass** agent skills as review guides.
- Glass only on floating controls; paper cards stay solid. Shared `Theme.Spacing` / `Theme.Radius`.
- App icon: a student on the first step of a staircase. Regenerate with `swift tools/make-icon.swift <out.png>`.
- Debug screenshot flags: `-demoChapter N`, `-openJourney`, `-tab N`.
