# Primo Passo

**You have a receipt. The office wants a permit. How do you check that you understood each other?**

An offline SwiftUI app for international students in Turin. Rehearse a first tax-code visit, check a request with the person across the desk and keep a private reminder of what to bring.

| Arrive in Turin | Catch the missing photocopy | Compare across one phone |
| --- | --- | --- |
| ![Turin tram ticket and three entry points](docs/screenshots/desk/home.png) | ![Sam and a buddy have different ideas about what to bring](docs/screenshots/desk/practice.png) | ![Two independently selectable boards, one facing the office and one facing the student](docs/screenshots/desk/together.png) |

*Native iPhone simulator captures. The upper half of the document board faces the person across the desk.*

## Try the story alone

1. Choose **Try Sam’s story**. Find the paper showing Sam applied. Move the receipt from the bag to the house. Check which sentence drops out.
2. Answer the clerk as Sam. Even without the receipt, Sam can explain having applied.
3. A practice buddy asks for a passport and a copy. Fix the mix-up, then read Sam’s next move. Saving for Sam affects only this practice session.

## At an actual desk

Choose **Check together** and lay the phone flat. Each person taps a document on their own side. Try picking the receipt and appointment letter. When both people choose the same paper, each picks **Original**, **Copy** or **Both**. Choosing another document clears both version answers.

- **Different answers** give you a question to ask. Use **Other** to ask for a written name. Use **One-sided board** to point without a second person.
- **Matching answers** let you ask for confirmation. Pick up the phone and choose **Review privately**. Save a question to Help or, if staff asked for it, save what to bring. Reopen **My journey → Today → Visit notes** to edit the note or link it to an appointment.
- A match records no facts by itself. The app cannot authenticate who tapped, certify eligibility, file a request or book an appointment. The personalized checklist covers a limited first-arrival route in Turin. Check requirements with the responsible office.

## Build and test

Open `PrimoPasso.xcodeproj` in Xcode 27 or later. The deployment target is iOS/iPadOS 26. The project and shared scheme are checked in. XcodeGen is only needed after changing the file list or settings in `project.yml`.

```sh
xcodebuild -project PrimoPasso.xcodeproj -scheme PrimoPasso \
  -destination 'platform=iOS Simulator,name=iPhone 17e,OS=latest' \
  -disableAutomaticPackageResolution -parallel-testing-enabled NO test
python3 -B -I tools/test_source_review.py
python3 -B tools/package_challenge.py
```

The last command packages the local Xcode project, sources, tests, resources and AI log into `build/PrimoPasso.zip` for offline rehearsal. No login, network service, remote dependency, camera, microphone, downloaded voice or Apple Intelligence model is needed for the story or document check. The Help classifier has a local keyword fallback. Contact details are selectable text. Contacting an office is separate.

Debug launch arguments include `-demoChapter N` (0–4), `-demoBranch receiptAway`, `-openJourney`, `-tab N`, `-temporaryJourney` and `-seedPersonal`. The last two use a temporary in-memory journey.

Read the [review, research and release plan](docs/DESK-REVIEW.md), [usability protocol](docs/USABILITY-TEST.md) and [AI assistance log](docs/AI-ASSISTANCE-LOG.md). The [Swift Student Challenge terms](https://developer.apple.com/swift-student-challenge/policy/) require individual work, significant personal contributions and full disclosure of AI assistance. This build is for evaluation and further development.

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
| DeskCheck | `Models/DeskCheck.swift` | Compares two independent answers and invalidates obsolete version choices. |
| AcrossTheDesk | `Views/Components/AcrossTheDesk.swift` | Two opposing views with separate scroll positions and no personal data. |
| DeskReview | `Views/Desk/DeskReview.swift` | The student explicitly saves a question or a confirmed packing note. |
| TurinPostcard | `Views/Components/TurinPostcard.swift` | Original SwiftUI drawing with day and night palettes and Reduce Motion support. |
| RomeTime | `Models/RomeTime.swift` | Europe/Rome calendar maths and an injectable clock |
| DemoSession | `App/DemoSession.swift` | The 3-minute story. Runs in memory with its own store and never touches personal state |

Editorial content (`Resources/content-en.json`) is kept separate from user state (`JourneyState`).
