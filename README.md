# Primo Passo — Your first steps in Italy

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
Debug screenshot helper: launch with `-demoChapter N` (0–5) to open the story at a chapter.

## Architecture
| Piece | File | Role |
|---|---|---|
| ContentRepository | `Services/ContentRepository.swift` | Loads `content-en.json` and validates every source, task, resource and dependency reference, plus prerequisite cycles |
| JourneyEngine | `Services/JourneyEngine.swift` | Deterministic route selection and next-action rules. No AI. |
| PhraseCardBuilder | `Services/PhraseCardBuilder.swift` | Authored situation card that branches only on confirmed facts |
| ProgressStore | `Services/ProgressStore.swift` | Atomic Codable file store with a schema version. Newer schemas are never overwritten; corrupt files are backed up |
| RomeTime | `Models/RomeTime.swift` | Europe/Rome calendar maths and an injectable clock |
| DemoSession | `App/DemoSession.swift` | The 3-minute story. Runs in memory with its own store and never touches personal state |

Editorial content (`Resources/content-en.json`) is kept separate from user state (`JourneyState`).

See `docs/` for stage notes, the AI-assistance log and the content-review checklist.
