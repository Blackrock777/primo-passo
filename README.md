# Primo Passo

**You ask for a tax code. They ask for a residence permit. You have a receipt. What do you say?**

An offline SwiftUI app for international students in Turin. Rehearse the visit as Sam, prepare a situation card, or put one phone between two people and point to a document together.

![The Turin tram by day and night, three papers and the two opposing views of the document board](docs/screenshots/counter/preview.png)

*SwiftUI component render on macOS, with the tram at its final position. The upper board faces the person across the desk.*

## Try it in airplane mode

1. Choose **Try Sam’s story**. Tap the kit, receipt or card to see what the post office returned.
2. Open the folder. Leave the receipt at home. See which sentence disappears and which facts still hold.
3. Rehearse the conversation. Ask for the next step in writing and save the practice question.
4. Choose **Try face to face**. Lay the device flat and tap a picture from either side. The two views share a selection. Closing the story leaves your own records untouched.
5. For a real visit, choose **Point to a document** on the home screen or Today. Use **Something else** when no picture fits. Only an explicit save adds a question to Help. No photo, document number, microphone, login or connection is needed.

## Build and test

Open `PrimoPasso.xcodeproj` in Xcode 27 or later. The deployment target is iOS/iPadOS 26. The shared scheme and project are checked in. XcodeGen is only needed after changing the file list or project settings.

```sh
xcodegen generate
xcodebuild -project PrimoPasso.xcodeproj -scheme PrimoPasso \
  -destination 'platform=iOS Simulator,name=iPhone 17' test
python3 -B -I tools/test_source_review.py
python3 tools/package_challenge.py
```

The last command packages the local Xcode project, sources, tests, resources and AI log into `build/PrimoPasso.zip` for offline rehearsal. Review the archive before submitting. Use `-demoChapter N` (0–4), `-demoBranch receiptAway`, `-openJourney` or `-tab N` in Debug.

Read the [review, research and development plan](docs/COUNTER-REVIEW.md), [usability protocol](docs/USABILITY-TEST.md) and [AI assistance log](docs/AI-ASSISTANCE-LOG.md). The app provides preparation and questions. Check requirements with the responsible office. Sending an email or booking an appointment is separate and needs a connection.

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
| CounterExchange | `Models/CounterPaper.swift` | Ephemeral read-back and optional follow-up. No write path to situation facts. |
| AcrossTheDesk | `Views/Components/AcrossTheDesk.swift` | A pair of opposing SwiftUI views sharing one binding. Each can scroll independently. |
| TurinPostcard | `Views/Components/TurinPostcard.swift` | Original SwiftUI drawing with day and night palettes and Reduce Motion support. |
| RomeTime | `Models/RomeTime.swift` | Europe/Rome calendar maths and an injectable clock |
| DemoSession | `App/DemoSession.swift` | The 3-minute story. Runs in memory with its own store and never touches personal state |

Editorial content (`Resources/content-en.json`) is kept separate from user state (`JourneyState`).
