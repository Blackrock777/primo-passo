# Who came with Sam?

23 December 2026 · [Reviewed revision 5c3d6d0](https://github.com/Blackrock777/primo-passo/tree/5c3d6d00a7d936224e3149af6dadd9ddf94a615e)

The old cover could tell you where you were. It could hardly tell you who needed help. Turin occupied half a ticket and the student occupied a few pixels. The one Italian peer with a speaking role arrived near the end, identified only as “Buddy”. Changing the palette alone would leave that problem intact.

The new cover starts with two students looking at each other over a piece of paper. Giulia is a fictional local classmate. She stays available throughout Sam’s visit. In the personal guide the characters step aside. The student's own notes and questions take priority over the pictures.

## What informed the changes

- [Marcello Guida’s Echoes](https://marcelloguida.com/echoes/), a 2026 Swift Student Challenge winner, uses a familiar conversation to let people experience a social situation. Here an optional exchange gives the student a line to try during an awkward pause. The conversation is local and scripted. Tapping the portrait never contacts a person.
- In [Apple’s profile of Hanafuda Tactics](https://www.apple.com/newsroom/2025/05/meet-four-of-this-years-swift-student-challenge-winners/) Taiki Hamamoto discusses conveying Japanese culture through a playable everyday object. In Turin, moving one postal receipt changes the words Sam can use. The arcades, tram and Mole Antonelliana mark the journey from arriving to walking home.
- [Politecnico di Torino’s Buddy programme](https://www.polito.it/en/education/services-and-life-at-politecnico/welcome-inclusion-and-support/buddy-programme) is a real example of peer support for new students. Giulia is unaffiliated. She can help rehearse a question. Only the relevant office can confirm its requirements.
- [Hero](https://github.com/HeroTransitions/Hero) showed how matching an object across views preserves continuity. [Open SwiftUI Animations](https://github.com/amosgyamfi/open-swiftui-animations) offered examples of small, self-contained effects. Their public GitHub pages showed approximately 22,500 and 5,700 stars at review. I used native SwiftUI matched geometry for the receipt and a portrait zoom into the exchange. Reduce Motion disables these movements. No package or example code was imported.

## Findings by file

Line numbers refer to the reviewed revision. These are design and accessibility findings.

| File | Problem | Before → after |
| --- | --- | --- |
| [LaunchView.swift, 9–60](https://github.com/Blackrock777/primo-passo/blob/5c3d6d0/PrimoPasso/Views/LaunchView.swift#L9-L60) | Establish the people and task first. A landscape inside a card and another full-width card competed with the main action. | `TurinPostcard()` → an edge-to-edge meeting, one primary button, two quiet shortcuts and a split layout in wide windows. |
| [StoryView.swift, 54–92](https://github.com/Blackrock777/primo-passo/blob/5c3d6d0/PrimoPasso/Views/Story/StoryView.swift#L54-L92) | Keep help within reach of the decision. There was no way to ask a classmate while looking at a confusing paper. | Close and reset → add `AskGiulia(session:)` in the principal toolbar position. The sheet reads the current chapter, paper, receipt location or result. Dismissing it preserves the answer. |
| [ReceiptLocationPicker.swift, 10–35](https://github.com/Blackrock777/primo-passo/blob/5c3d6d0/PrimoPasso/Views/Story/ReceiptLocationPicker.swift#L10-L35) | Show what physically changes and expose selection to assistive technology. | Two symbol labels → one moving `PaperPrint`, stable text, a selection mark and the selected accessibility trait. |
| [Shared.swift, 368–382](https://github.com/Blackrock777/primo-passo/blob/5c3d6d0/PrimoPasso/Views/Components/Shared.swift#L368-L382) | Identify each speaker independently of color. No one should mistake a fictional example for a personal answer. | Generic role symbols → named portraits for practice, neutral roles for personal rehearsal. |
| [PracticeCheck.swift, 9–23](https://github.com/Blackrock777/primo-passo/blob/5c3d6d0/PrimoPasso/Views/Story/PracticeCheck.swift#L9-L23) | Attribute the request before asking for a response. The example had an anonymous speaker below the comparison. | Unattributed quotation → Giulia explicitly plays the clerk above a side-by-side comparison. |
| [AcrossTheDesk.swift, 12–20](https://github.com/Blackrock777/primo-passo/blob/5c3d6d0/PrimoPasso/Views/Components/AcrossTheDesk.swift#L12-L20) | Keep the two physical orientations easy to tell apart. The bottom hint could fall off a short screen. | Plain divider → distinct labelled office and student surfaces, smaller tile padding and a central tricolor divider. |

## What to check on a wide screen

![Wide iPad layout with the meeting at left and the actions at right](screenshots/desk/ipad.png)

A wide window opens as a two-page spread. In narrower spaces the picture sits above the first question. The text and controls scroll, so no task requires a particular orientation. At accessibility sizes the secondary actions stack and the practice sheet uses all available height on iPhone. The shared board keeps two separate scroll positions because each person reads from their own side.

## How to challenge the design

Watch the first minute without coaching. Does someone recognise Giulia as another student? Can they explain why the receipt being at home changes what they can say? Do they know they can ask for clarification even when there is a queue? Do they discover the shared board from the two small shortcuts?

A real risk is that people will assume **Ask Giulia** opens a live chat or provides authoritative advice. The sheet identifies a fictional classmate and points back to the office. Test that interpretation with people using the [usability protocol](USABILITY-TEST.md). The [first review](DESK-REVIEW.md) covers the guide’s scope, source review and two-sided comparison logic. The [artwork record](ARTWORK.md) and [assistance log](AI-ASSISTANCE-LOG.md) document AI contributions.

## Verification on 23 December 2026

- Xcode 27.3 and iOS 27.3 Simulator. All 168 Swift tests and six UI tests passed on iPhone 17e. The same tests passed on iPad mini A20 Pro using the extracted ZIP. The new tests exercise the selected paper, different receipt locations, changing the passport version, the largest text setting and returning from Giulia’s advice without changing Sam’s answer.
- Reviewed simulator captures at standard and accessibility sizes, in light and dark appearances and in landscape. Text on plain paper and cards has at least 5.8 to 1 contrast for the ink, secondary ink, blue, green and red text tokens in either appearance. That calculation excludes glass, imagery and overlays.
- All 12 Python source-review tests passed. All 75 files in the 10,900,388-byte archive matched the workspace. Its generic iOS Release build succeeded with signing disabled, package updates skipped and automatic package resolution disabled. The app bundle contained the asset catalog and the guide JSON. A source scan of 54 app Swift files found no use of URLSession, URLRequest, WKWebView, NWConnection, AsyncImage, Link or openURL.
- Physical airplane mode, VoiceOver use, assistive interaction across two people, the iOS 26 runtime and a timed first run remain unverified. A source scan cannot establish network behaviour on real hardware. Testing the app does not verify the guide’s administrative claims or establish eligibility for the Challenge.
