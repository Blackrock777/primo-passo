# Stage log

## Stage 1–2 (2026-12-08) — first vertical slice ✅ built + tested
Done: project, content pack + validator, JourneyEngine, phrase card, 6-chapter demo, Today/My Journey/Help, basic onboarding form, personal persistence, Sources/Settings/Why I built this, delete local data.
Validation: `xcodebuild test` → 28 tests in 6 suites passed (iPhone 17 simulator, iOS 27.2 SDK). Light and dark screenshots in `docs/screenshots/`.

Known limitations:
- No appointment editor or ReminderService/UserNotifications yet (stage 3)
- Help search is keyword-only; Foundation Models classifier not built (stage 4)
- Optional narration not implemented (visible text only)
- Not yet checked on device, in airplane mode, with VoiceOver or with the largest text sizes
- String Catalog exists, but extracted keys are filled only by an Xcode IDE build
- No app icon yet
