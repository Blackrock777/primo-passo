# Primo Passo

**Sam has a receipt. The clerk asks for a permit. Giulia, a local classmate, offers to help. What would you say?**

An offline SwiftUI app for international students in Turin. Rehearse a first tax-code visit, check a request with the person across the desk and keep a private reminder of what to bring.

| Arrive in Turin | Ask a classmate | Catch the missing photocopy |
| --- | --- | --- |
| ![Sam and Giulia in front of the Mole Antonelliana](docs/screenshots/desk/home.png) | ![Giulia helps Sam practise a line about waiting for a permit](docs/screenshots/desk/classmate.png) | ![Sam and Giulia compare passport versions](docs/screenshots/desk/practice.png) |

*Native iPhone Simulator captures. [See the iPad layout](docs/screenshots/desk/ipad.png). Sam and Giulia are fictional.*

## Chat with Giulia offline

Open **Ask Giulia** from Home or Help and type a question. Inside Sam’s story choose **Ask Giulia → Ask your own question**. Try “I lost my postal receipt”, then “Actually it’s at home”. Giulia changes the practice line. Check **Guide sources** or save the new line in Help. Story chat cannot save anything.

| Start a chat | Ask about a lost receipt | Correct one detail |
| --- | --- | --- |
| ![Offline questions for Giulia](docs/screenshots/chat/welcome.png) | ![A practice line to ask about a missing receipt](docs/screenshots/chat/receipt.png) | ![The follow-up recognises the receipt is at home](docs/screenshots/chat/home.png) |

Apple’s on-device Foundation Models framework interprets free text when available. It generates a topic and request type. The app supplies the actual wording, sources and questions. A bundled matcher and the same guide work without Apple Intelligence. Closing the chat discards its history. [How the offline chat works and how to test it](docs/OFFLINE-CHAT.md).

## Try the story alone

1. Choose **Try Sam’s story**, tap **Permit card** and open **Ask Giulia**. Try the suggested line. Back at the counter, find the paper showing Sam applied.
2. Open Sam’s folder. Move the receipt from the bag to the house. Ask Giulia again and compare what Sam can truthfully say.
3. Answer the clerk as Sam. Even without the receipt, Sam can explain having applied.
4. Giulia plays the clerk and asks for a passport and a copy. Fix the mix-up, then read Sam’s next move. Saving for Sam affects only this practice session.

## At an actual desk

| At the office | Two people, one phone | Your own next step |
| --- | --- | --- |
| ![Sam and Giulia at the tax office](docs/screenshots/desk/encounter.png) | ![Two independent boards, one facing the office and one facing the student](docs/screenshots/desk/together.png) | ![Today with Turin’s tram and the first personal step](docs/screenshots/desk/today.png) |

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

The last command packages the local Xcode project, sources, tests, resources, artwork credits and AI log into `build/PrimoPasso.zip` for offline rehearsal. No login, network service, remote dependency, camera, microphone, downloaded voice or Apple Intelligence model is needed for the story or document check. Both Giulia and the Help topic finder have local fallbacks. Contact details are selectable text. Contacting an office is separate.

Debug launch arguments include `-demoChapter N` (0–4), `-demoBranch receiptAway`, `-openJourney`, `-tab N`, `-temporaryJourney` and `-seedPersonal`. The last two use a temporary in-memory journey.

Read the [illustrated redesign notes](docs/DESIGN-REVIEW.md), [artwork credits and prompts](docs/ARTWORK.md), [review, research and release plan](docs/DESK-REVIEW.md), [usability protocol](docs/USABILITY-TEST.md) and [AI assistance log](docs/AI-ASSISTANCE-LOG.md). The [Swift Student Challenge terms](https://developer.apple.com/swift-student-challenge/policy/) require individual work, significant personal contributions and full disclosure of AI assistance. This build is for evaluation and further development.

## Architecture
| Piece | File | Role |
|---|---|---|
| ContentRepository | `Services/ContentRepository.swift` | Loads `content-en.json` and validates every source, task, resource and dependency reference, plus prerequisite cycles |
| JourneyEngine | `Services/JourneyEngine.swift` | Deterministic route selection and next-action rules. No AI. |
| PhraseCardBuilder | `Services/PhraseCardBuilder.swift` | Authored situation card built from tri-state facts, with "why" reasons; also the rehearsal engine |
| ProgressStore | `Services/ProgressStore.swift` | Atomic Codable file store, schema v2 with v1 migration. A newer schema locks writes; unreadable files are moved aside with unique names |
| StateTransitions | `Services/StateTransitions.swift` | The only way task statuses change; keeps tasks, card facts and later steps consistent |
| ReminderService | `Services/ReminderService.swift` | Notification scheduling behind an injectable `NotificationScheduler`; deterministic IDs |
| GiuliaLanguage | `Services/GiuliaLanguage.swift` | On-device guided generation for an English question and optional previous subject. |
| GiuliaChat | `Services/GiuliaChat.swift` | Bounded chat history, cancellation, model deadline and local fallback. |
| GiuliaReply | `Models/GiuliaReply.swift` | Renders an authored answer, supporting sources and a line to practise. |
| WorryRouter | `Services/WorryRouter.swift` + `OnDeviceWorryClassifier.swift` | Reuses the same model schema to find one bundled Help topic with keyword fallback. |
| SpeechService | `Services/SpeechService.swift` | Reads the large card aloud with a built-in English voice (offline) |
| CounterExchange | `Models/CounterPaper.swift` | Ephemeral read-back and optional follow-up. No write path to situation facts. |
| DeskCheck | `Models/DeskCheck.swift` | Compares two independent answers and invalidates obsolete version choices. |
| AcrossTheDesk | `Views/Components/AcrossTheDesk.swift` | Two opposing views with separate scroll positions and no personal data. |
| DeskReview | `Views/Desk/DeskReview.swift` | The student explicitly saves a question or a confirmed packing note. |
| StoryArt | `Views/Story/StoryArt.swift` | Shows panels and speaker portraits from local asset catalogs. |
| BuddyExchange | `App/BuddyExchange.swift` | Provides an optional question, reply and line to try from the demo’s current choices. |
| RomeTime | `Models/RomeTime.swift` | Europe/Rome calendar maths and an injectable clock |
| DemoSession | `App/DemoSession.swift` | The 3-minute story. Runs in memory with its own store and never touches personal state |

Editorial content (`Resources/content-en.json`) is kept separate from user state (`JourneyState`).
