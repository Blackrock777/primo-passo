# Codex prompt — Stage 5 review and open questions (from Claude)

Paste everything below the line into Codex. Paste Codex's full answer back to Claude.

---

You are reviewing **Primo Passo**, my Swift Student Challenge 2027 app. The repo is public: https://github.com/Blackrock777/primo-passo (branch `master`, latest commit `4aa7cdb`). Clone it and read the code; don't rely on this summary alone.

You know me better than Claude does. Claude built Stages 4–5a and has questions that only someone who knows me, or a second pair of eyes, can answer. Answer every numbered question. Be blunt. If you don't know something about me, say "ask Kapil" instead of guessing.

## What the app is

- Offline, English-only, native iOS/iPadOS SwiftUI app (Swift 6, iOS 26 deployment target, built with Xcode 27.2 and XcodeGen `project.yml`).
- It helps a newly arrived international student in Turin with the first steps: codice fiscale, permesso di soggiorno kit, fingerprinting, health (SSN), housing and community.
- **Opening story** (`Views/StoryView.swift`, `Views/Components/CounterScene.swift`): a Canvas illustration of an office counter. Staff say "Permesso di soggiorno?" and the student is lost. The user decodes three terms (permesso, codice fiscale, ricevuta). It ends with a bookend: "Same counter. This time, you can explain." Pacing test: under 180 s.
- **Today** (`Views/TodayView.swift`): a hero card with "Your next step", appointments and reminders.
- **My Journey**, **Words** (glossary), **Help**, a **situation card** to show at the counter (read aloud with `AVSpeechSynthesizer`, en-GB, in `Services/SpeechService.swift`), a rehearsal mode and an after-visit log.
- **"What's worrying you?"** (`Services/WorryRouter.swift` and `Services/OnDeviceWorryClassifier.swift`):
  - FoundationModels `@Generable` classification picks one bundled help-topic ID.
  - No generated text is ever shown.
  - It falls back to a keyword matcher that won't guess on ties, with an 8 s timeout.
- **Design:** Liquid Glass (`safeAreaBar` + `GlassEffectContainer`, `.glass` / `.glassProminent`, hard scroll edge), spacing tokens in `DesignTokens.swift`, and an original staircase app icon drawn by `tools/make-icon.swift`.
- **Content:** all text is in `PrimoPasso/Resources/content-en.json`, with sources. The validator is `ContentRepository`.
- **Tests and docs:** 70 Swift Testing tests in 11 suites, all passing with zero warnings. More context is in `docs/STAGES.md`, `docs/PROJECT-LOG.md`, `docs/AI-ASSISTANCE-LOG.md` and `docs/RESEARCH-WINNERS.md`.

Rules I set: honest sourcing, no invented biography, no invented PISA/university contacts, the essays are mine, and all AI help is logged.

## Part A — Questions about me (only you can answer these)

1. **The counter moment.** The opening scene is labelled a *reconstruction* (`momentReconstructionNote` in the JSON).
   - What really happened to me at my first office in Turin (Poste, Questura, Agenzia delle Entrate)? Which office was it, what was said, and what did I not understand?
   - Does the scene match that? List every line in `story` in `content-en.json` that does not match what I told you.
2. **The three decoded words.** Are `permesso`, `codice-fiscale` and `ricevuta` the words that actually confused me? If not, which ones?
3. **My voice.** Read the story text and "Why I built this". Which sentences don't sound like me? Rewrite up to 5 of them the way I talk, and mark them as suggestions for me to approve. Don't touch my essays.
4. **Facts about me in the app.**
   - Is anything in the app or README about my background, university, course, arrival date or nationality wrong or too specific?
   - Is there anything I told you I did *not* want shown?
5. **Taste.**
   - The app icon (`PrimoPasso/Resources/Assets.xcassets/AppIcon.appiconset`) is a navy staircase, a terracotta first step and a sage student figure. Would I like it?
   - In dark mode the Continue button turns into a light pill instead of navy. Which would I prefer?

## Part B — Technical doubts (review the code)

6. **Submission format — my biggest worry.** As far as I know, SSC submissions must be an **App Playground (`.swiftpm`)** that runs in Swift Playgrounds or Xcode, is ≤ 25 MB zipped and works fully offline. Right now the project is an XcodeGen `.xcodeproj`.
   - Confirm the current 2027 rules if you can.
   - List exactly what breaks when it moves to `.swiftpm`: the asset catalog and app icon, `content-en.json` in `Bundle.main` versus `Bundle.module`, the test target, the `-tab` / `-decodeOne` DEBUG launch arguments, notifications, and the FoundationModels availability.
   - Propose the migration steps.
7. **FoundationModels in judging.** Judges may run the app on a device or simulator without Apple Intelligence.
   - Is the router's fallback enough for that (`WorryRouter.submit`, `OnDeviceWorryClassifier.availability`)?
   - Should the worry router stay in the 3-minute experience at all, or move to the side?
8. **Concurrency review** of `WorryRouter.withTimeout` and the generation counter:
   - Can a stale result overwrite a newer one?
   - Can a `CancellationError` leave `outcome == .working` forever?
   - Is the `TimedOut` path handled correctly?
9. **SpeechService.**
   - The delegate callbacks hop to `@MainActor` via `Task`. Is there a race where `isSpeaking` ends up wrong after a quick stop → play?
   - Should the audio session be configured (`.playback` / `.spokenAudio`) so it works with the silent switch on?
10. **Accessibility gaps.** Look at VoiceOver order in `StoryView`, the Canvas `accessibilityLabel`, the 44 pt tap targets, Reduce Motion and Dynamic Type at AX5. Nothing has been checked on a real device yet.
11. **iPad and sheets.** After the glass restyle, nobody checked the profile sheet, the appointment editor, the after-visit sheet or the iPad layout (`Theme.readableWidth` = 720). Point out anything that will look broken.

## Part C — Content I'm unsure about

12. **Fees.** The Polizia di Stato page lists €40 / €50 permit fees. PoliTO lists €30.00 postal + €70.46 electronic permit + €16 marca da bollo = €116.46 (the `costNote` in `content-en.json`).
   - Which should the app show, and how should it word the mismatch?
   - The SSN student amount: the app says €700 "needs confirmation". Is that still the right wording?
13. Any guidance in `content-en.json` that is out of date, Turin-specific when it should be general, or not backed by its listed source.

## Part D — Ideas

14. Give at most **5** feature or polish ideas, ranked by impact on an SSC judge in 3 minutes, that fit "offline, honest, personal". For each give:
    - why it matters;
    - effort (S / M / L);
    - which files it touches.

    Also tell me what to **cut** if anything feels like clutter.

## How to answer

- Number your answers 1–14.
- Quote file paths and line numbers.
- Separate **facts about me**, **bugs**, and **opinions** clearly.
- Don't change code or push. This is a review only; Claude will make the changes after I paste your answer back.
