# Giulia’s offline chat

## Try a conversation

Open **Ask Giulia** on Home. Ask “I lost my postal receipt” and then “Actually it’s at home”. Giulia changes the question to ask at the desk. Open **Guide sources** to see background, scope and research dates. Use **Save line in Help** to keep just the practice line on this device. Closing the chat discards the conversation. Inside Sam’s story, **Ask your own question** opens practice chat without a save action.

For an example that depends on language understanding, ask “I have nowhere to sleep next semester. How can I find a bedroom near campus?” Try “Who could help me with that?” The local vocabulary is smaller than the model’s. If it misses, try “housing”. You can always browse the Help tab directly.

## What runs where

1. The chat accepts a short English question. It checks the input length and asks the student to remove email-like text and sequences containing five or more digits. These are simple safeguards. They cannot detect all private information. Avoid real identifiers.
2. [Apple’s on-device model](https://developer.apple.com/videos/play/wwdc2025/286/) comes with supported operating systems. We check [availability](https://developer.apple.com/documentation/foundationmodels/detecting-available-apple-foundation-models) and English support. It may require Apple Intelligence to be enabled and device preparation to have completed before going offline. The app never asks for a model download or sends requests to a cloud service. There is no API key or third-party SDK.
3. [Guided generation](https://developer.apple.com/documentation/foundationmodels/generating-swift-data-structures-with-guided-generation) produces a Swift value with a subject and request. Each request starts a fresh session. The model sees the question and at most one previous subject label. It receives no prior transcript, university selection, dates, saved questions or notes. The user can change topics. Clearing the conversation drops the subject too.
4. The local matcher recognises explicit papers, changes of circumstance and short follow-ups. Its rules can correct a mistaken interpretation. They also work alone on an unsupported device, a refusal, a failed request or an eight-second timeout. The chat rejects stale results and does not keep launching new model calls while an earlier one winds down.
5. The answer renderer selects guide text, sources and an English question to practise. University-specific services depend on the locally selected institution. The original, scripted story remains available independently. Giulia cannot establish eligibility, decide what an office will accept or access a booking. The sources explain the topic. The practice questions are examples written for this app.

A sheet retains up to eight exchanges in memory. An explicit save from the personal chat copies only the displayed practice question into the existing local Help store. Practice chat uses a blank profile. No chat has an automatic write path to appointments, documents or progress.

## Testing

Run the project tests as described in the [README](../README.md). In a Debug build, launch with `-temporaryJourney -guideOnly` to exercise the app without the model or the real personal store. Try a topic change, cancel, clear, close, reopen and inspect Help. Repeat on physical hardware with Wi-Fi and cellular off. For comparison, try a compatible device with the English model already prepared and a device without it. Measure the first response separately from subsequent messages.

For a real model smoke test on a compatible Mac with Xcode 27, run these commands from the repository root in zsh.

```sh
mkdir -p build/check
xcrun swiftc -swift-version 6 -parse-as-library PrimoPasso/Models/*.swift PrimoPasso/Services/{GiuliaLanguage,GiuliaChat,GiuliaRules,OnDeviceWorryClassifier,WorryRouter,JourneyEngine,ContentRepository,Deadline,PhraseCardBuilder,ProgressStore,StateTransitions}.swift PrimoPasso/App/DemoSession.swift tools/check_giulia.swift -o build/check/liveGiulia
build/check/liveGiulia
```

The check uses fictional input and prints the raw classification and the app’s resolved plan. The last case also exercises the live conversation engine. A skip means the model was unavailable. These samples do not establish accuracy on unseen questions or across Apple model releases.

## Limits

The assistant covers the app’s Turin arrival topics in English. It can miss unusual wording, misunderstand a follow-up or match the wrong guide topic. It cannot answer arbitrary questions, translate live conversations or provide personalized legal advice. Check office instructions before acting. The existing guide still needs human source review.

Apple’s [Challenge terms](https://developer.apple.com/swift-student-challenge/policy/) permit on-device Apple Intelligence and require offline operation and disclosure of AI assistance. See the [assistance log](AI-ASSISTANCE-LOG.md) for what was built with Codex and what was tested with Apple’s model.

## Verification on 23 December 2026

- A real on-device run on macOS 27.2.1 returned the intended pair of fields directly for five of seven examples. The app corrected two. A tax-code request needed practice wording, and a receipt left in an apartment was misread as lost. All seven resolved as expected after local rules. A separate housing paraphrase went through the chat engine and used the on-device model. An earlier prompt produced a refusal for a social question, which the local guide handled.
- The full run on iPhone 17e and iPad mini A20 Pro simulators passed 176 Swift tests and 10 UI tests on each. After the final model prompt and vocabulary changes, all 176 Swift tests and four chat UI tests passed again on each. iPad ran from a fresh ZIP extraction. The chat UI tests explicitly disable inference to check the fallback, typed input, follow-ups, saved lines, practice separation, sources and large text.
- The 12 Python source-review tests passed. The unsigned iOS Release build from the extracted ZIP succeeded with automatic package resolution and updates disabled. All 85 archive files matched the workspace. A scan of 63 app Swift files found no use of URLSession, URLRequest, WKWebView, NWConnection, AsyncImage, Link, openURL or PrivateCloudComputeLanguageModel.
- These checks do not include a network trace, a physical iPhone in airplane mode, VoiceOver use or a human review of guide claims.
