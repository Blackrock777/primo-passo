# Primo Passo design review and plan

23 December 2026 · [Reviewed revision bf99b58](https://github.com/Blackrock777/primo-passo/tree/bf99b585d7c4f787314f0d2ef63a74e30fc62409)

This document records the first pass. See the [subsequent illustrated redesign](DESIGN-REVIEW.md) for the current interface, art credits and verification.

## Verdict

The previous app could get 159 tests right and still send a student home with the wrong paper. One tap updated both halves of the phone. A clerk could point to a passport while a student walked away thinking a photocopy would do. Both screens looked identical. The app could never discover the difference.

The project already has enough features. Its strongest idea is a very short conversation in Turin. A student knows they applied for a permit. The card has yet to arrive. Can they explain that, find out what the other person wants and check what they heard before walking away?

**The biggest remaining challenge risk is authorship.** The [assistance log](AI-ASSISTANCE-LOG.md) shows extensive AI implementation across the project. This PR adds further AI-assisted work. Apple expects significant personal contributions and the ability to explain the code. A good-looking build and a disclosure log alone cannot establish that. The student needs to make substantive technical and design contributions they can demonstrate and write their own application responses.

## What changed

Line numbers refer to the reviewed revision. The short fragments show the change in approach.

| Priority | File and lines | Finding | Change |
| --- | --- | --- | --- |
| High | [AcrossTheDesk.swift, 6–16 and 47–56](https://github.com/Blackrock777/primo-passo/blob/bf99b58/PrimoPasso/Views/Components/AcrossTheDesk.swift#L6-L56) | A single shared answer made disagreement invisible. | `exchange.select(.paper($0))` → `check.select($0, for: side)`. Compare paper first, version second. Changing a paper invalidates both version choices. |
| High | [CounterBoard.swift, 53–86](https://github.com/Blackrock777/primo-passo/blob/bf99b58/PrimoPasso/Views/Main/CounterBoard.swift#L53-L86) | Staff could never answer the original-or-copy question. After a successful conversation the student had to type it again. | Keep `saveQuestion` for uncertainty. An exact match also enables `saveDeskNote(for:)` on the student's screen. The note can be edited, completed or linked to an existing visit. No automatic date or document claim. |
| High | [PrimoPassoApp.swift, 430–457](https://github.com/Blackrock777/primo-passo/blob/bf99b58/PrimoPasso/App/PrimoPassoApp.swift#L430-L457) | The debug screenshot flag could overwrite a personal journey. | `AppModel()` → `AppModel(personalStore: InMemoryStateStore())` for temporary or seeded UI runs. Skip launch reminder reconciliation in that mode. |
| Medium | [StoryView.swift, 389–478](https://github.com/Blackrock777/primo-passo/blob/bf99b58/PrimoPasso/Views/Story/StoryView.swift#L389-L478) | The last two pages repeated the answer. A solo reviewer could miss the desk interaction entirely. | `NextMoveChapter` → `PracticeCheck`, then one closing ticket. A simulated buddy asks for an original and a copy. Sam heard only one. Rehearsal and practice remain disposable. |
| Medium | [HelpViews.swift, 5–50](https://github.com/Blackrock777/primo-passo/blob/bf99b58/PrimoPasso/Views/Main/HelpViews.swift#L5-L50) | Three text entry points competed. Saved questions sat below the full topic list. | `query`, `noteDraft`, `worry` → one field. Find a topic or save the question locally. Newest questions come first. |
| Medium | [Shared.swift, 426–444 and 487–518](https://github.com/Blackrock777/primo-passo/blob/bf99b58/PrimoPasso/Views/Components/Shared.swift#L426-L444) | Email could exit the app. Calling a label style's body directly produced a SwiftUI environment warning on Today. | `openURL` → selectable contact text. `AnyLabelStyle` → an optional decorative symbol next to a real title. |

## Why this problem

- A [UNICORE survey, page 5](https://www.unistrapg.it/sites/default/files/docs/inclusione/docs/unicore-5.0.pdf#page=5) describes language barriers at administrative offices among a specific group of students. A [student's account of a missed document request](https://www.reddit.com/r/permessodisoggiorno/comments/1xe9106/need_urgent_help_with_my_permesso/) illustrates the cost of noticing the problem after leaving. Neither establishes how often this happens in Turin.
- The [University of Turin](https://www.en.unito.it/living-turin/when-you-arrive/residence-permit-and-stay-requirements) distinguishes a postal receipt from the appointment information and notes that the receipt can contain credentials. The app draws examples locally and never requests a scan, number or camera permission.
- [PoliTO's tax-code desk](https://www.polito.it/en/education/international-students/practical-information/fiscal-code) lists an ID document and a photocopy. That informed the passport practice round. The [Italian Revenue Agency](https://agenziaentrate.gov.it/portale/web/english/nse/individuals/tax-identification-number-for-foreign-citizens) describes multiple routes. Neither the app nor the practice dialogue decides what an office will accept. A [PoliTO buddy](https://www.polito.it/en/education/services-and-life-at-politecnico/welcome-inclusion-and-support/buddy-programme) is a plausible practice partner. No affiliation is implied.
- [AHRQ's check-back technique](https://www.ahrq.gov/teamstepps-program/curriculum/communication/tools/checkback.html) gave us a useful pattern from another field. The listener repeats what they understood and the speaker can correct it. Whether our version helps at Italian counters still needs testing.
- [Apple Translate](https://support.apple.com/en-euro/guide/iphone/n4pjjxr31uel/ios) already offers face-to-face conversation. [Cboard on GitHub](https://github.com/cboard-org/cboard) already offers rich symbol communication. Searches of public Bitbucket results turned up no closer relevant implementation. There is no basis to claim worldwide novelty. The narrower contribution here is comparing two interpretations, showing a discrepancy and turning an explicit answer into an editable follow-up. No external code or artwork was imported.
- Apple's [2026 profiles](https://www.apple.com/newsroom/2026/05/ai-meets-accessibility-in-this-years-swift-student-challenge/) describe pitch coach changing after students requested feedback in the moment, and Asuo using accessible controls in a stressful situation. [Hanafuda Tactics in 2025](https://www.apple.com/newsroom/2025/05/meet-four-of-this-years-swift-student-challenge-winners/) uses a country's everyday objects to teach through interaction. Here the tram marks story progress, the visit ticket compares documents and the learner can correct the mix-up immediately.

## Release priorities

1. **Now.** Test the solo story and two-sided check with 3–5 people using the [protocol](USABILITY-TEST.md). Include an Italian speaker and a newly arrived student. Watch what they point to before explaining anything. A student may simply copy the other tap. The phone cannot tell who actually tapped. Try a busy counter, a seated buddy and the one-sided alternative. If people read a match as official approval, change that first.
2. **January.** Personally implement and document the most consequential change informed by those tests. Have a qualified university adviser review the relevant guide claims and check official sources again. The [review sheet](SOURCE-REVIEW.csv) still has 242 entries awaiting human review, including dialogue. Source comparison by AI has a separate status.
3. **Before February 8.** Repeat on physical hardware with airplane mode on, Wi-Fi off, VoiceOver, Reduce Motion and no optional model or extra voice. Time first use without coaching. Rebuild the extracted ZIP. Recheck English wording including institutional names, licensing, individual eligibility and full AI disclosure. No real student data belongs in the archive.
4. **After validation.** Test one new encounter at a university enrolment desk, with a reviewer responsible for its content. A city's services, eligibility and route order need independent review. The board can reuse its comparison rules. Expanding a checklist to every Italian city without a local maintainer would multiply the cost of keeping it accurate.

The [2027 overview](https://developer.apple.com/swift-student-challenge/) gives February 8–28. The [requirements](https://developer.apple.com/swift-student-challenge/eligibility/) and [terms](https://developer.apple.com/swift-student-challenge/policy/) allow a native Xcode app, specify offline judging, a three-minute experience, English content and a ZIP up to 500 MB. Use Xcode 27 or later for this project. The deadline is February 28 at 11:59 p.m. PST. The student must disclose all AI use and write their own essays.

## Verification on December 23

- Xcode 27.3, Swift 6.4.4, iOS 27.3 Simulator. The reviewed revision passed 159 Swift tests on iPhone 17e. The updated build passed 165 Swift tests and four XCUITests on iPhone 17e, then the same suite from the extracted ZIP on iPad mini (A20 Pro).
- The tests exercised a solo conversation, a paper disagreement, a copy disagreement, correction and private saving, reopening the exact visit note, the one-sided board, a follow-up in Help, accessibility text and landscape. An earlier iPad run exposed a visit link with a repeated accessibility label. Grouping its children fixed it. Removing manual label-style rendering also cleared a SwiftUI environment warning.
- All 12 Python source-review tests passed. The review inventory remains unapproved by humans.
- The extracted ZIP built in Release for generic iOS with signing disabled, package updates skipped and automatic package resolution disabled. All 61 archived files matched the workspace bytes. The local bundle contained its artwork and JSON. A static scan of the 48 app Swift files found no use of URLSession, URLRequest, WKWebView, NWConnection, AsyncImage, Link or openURL. This is a source check, not a network trace.
- Physical airplane mode, audio, VoiceOver use, on-device model availability, iOS 26 runtime behavior, timed first use and actual two-person understanding remain unverified. Simulator taps do not measure human completion time. No submission was made.
