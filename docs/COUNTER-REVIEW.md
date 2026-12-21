# Primo Passo | Counter review and release plan

21 December 2026 · Baseline [352ecac](https://github.com/Blackrock777/primo-passo/tree/352ecac067990059e24c9508428b9348eeaa5dfb)

**Verdict.** The original project has strong state management and a weak opening. In the first minute a judge could reasonably mistake it for a checklist with a story attached. The most useful idea was buried beneath profile questions. A student can truthfully say “I applied” even when the receipt is at home. Make that distinction visible, then give two people a practical way to clear up the confusion.

## Findings in the baseline

| Priority and location | What went wrong | Change or remaining risk |
|---|---|---|
| High · `Views/RootView.swift` 41–62, 108 | The notebook drawing and abstract promise could introduce a planner for any city. The useful staff tool required a trip through personal mode. | The first screen shows Turin and names the concrete dilemma. The picture board opens from home without a profile. |
| High · `Views/Story/StoryView.swift` 199–235 | The staff line already had its translation. The next screen asked people to invent facts about Sam. A user could advance without ever seeing the key distinction. | Explore three papers, then start with a defined case. Changing one detail revises the card, next dialogue choices and next move. Alternative cases remain available. |
| High · `App/DemoSession.swift` 68–69, 143–153 | The sample combined applying and carrying a receipt into one option. The missing-receipt dialogue was inaccessible on that path. | The receipt can stay home. Confirmed submission survives. A missing receipt is different from an unanswered question. |
| High · `Views/Components/Shared.swift` 48–83 | Enlarging or speaking an English paragraph still assumes staff can understand it. There was no simple way for staff to respond. | Two people can tap the same abstract pictures from opposite edges. The question stays in English. A mismatch still needs a human interpreter or a written name. |
| High · `Services/PhraseCardBuilder.swift` 125–138 | Reachability was documented as proving termination. A loop with an exit passed the check. | Track active nodes separately from visited nodes. Tests include a reachable loop with a valid exit. |
| High · `Resources/content-en.json` 397 and community resources | A single permit cost example could look universal. PISA had no confirmed contact. | Explain the contribution in the national table, avoid a universal total and surface a university-listed buddy contact. No association endorsement is implied. |
| Open · `Views/Story/StoryView.swift` 121, 152 | Users can skip the rehearsal. A three-minute estimate in code says nothing about first-use comprehension. | Preserve an exit and measure skips. If people bypass the conversation, simplify the choices and test again before adding more. |

The most valuable code to keep is the three-state fact model, the separate in-memory demo and the ability to trace a sentence to an answer. Removing those safeguards to let a model generate advice would make incorrect claims harder to catch.

## What the research changed

- [University of Turin](https://www.unito.it/internazionalita/arrivare-unito-dallestero/informazioni-pratiche-il-soggiorno/permesso-di-soggiorno) distinguishes a receipt from appointment details. [PoliTO](https://www.polito.it/en/education/international-students/practical-information/residence-permits-and-stay-requirements) describes the receipt and passport during the wait. The [national fee table](https://www.portaleimmigrazione.it/media/documentazione/Tabella_6_Costi.pdf) separates the costs. The board asks which paper is meant without inferring eligibility or possession.
- A [first-year student’s account](https://www.reddit.com/r/Italian/comments/1b3zha3/) describes leaving without the receipt. A [Turin researcher](https://www.reddit.com/r/ItalyExpat/comments/1cb49at/) describes confusion about an appointment location. These are individual accounts, useful for finding failure cases. They cannot establish frequency or legal requirements. The board now offers questions about copies, location and time.
- The [PoliTO Buddy Programme](https://www.polito.it/en/education/services-and-life-at-politecnico/welcome-inclusion-and-support/buddy-programme) is a real connection to an experienced student. The guide suggests practising a visit together. No private chat group, account or live directory is needed.
- Apple’s [2026 profiles](https://www.apple.com/newsroom/2026/05/ai-meets-accessibility-in-this-years-swift-student-challenge/) show how Steady Hands made a personal difficulty tangible through an interaction. In [2025](https://www.apple.com/newsroom/2025/05/meet-four-of-this-years-swift-student-challenge-winners/), Hanafuda Tactics taught a culturally specific system through its own cards. In Primo Passo, move the emphasis from reading definitions to handling paper and seeing the effect of one fact.
- [Lingo Lens on GitHub](https://github.com/abhyas01/Lingo-lens) connects words with objects. [LetMeTalk](https://apps.apple.com/us/app/letmetalk/id919990138) provides a picture-based communication precedent. The experiment here is a shared, opposite-facing view of one question with no camera or document upload. Bitbucket searches produced no close useful match. There is no evidence for a claim that nobody else has solved this. No code, images or voices were imported from these examples.

## Release plan

1. **Now through early January** — run the [first-use protocol](USABILITY-TEST.md) with 3–5 unfamiliar people. Capture the slowest run and misunderstandings, including whether anyone confuses a receipt with permission to stay. Test on a phone and iPad in airplane mode, without Apple Intelligence or a downloaded voice. Check VoiceOver order, very large type, motion reduction and both sides of the desk. A single user should be able to finish alone.
2. **January** — have a student and a university adviser check the wording and sources. Revisit each changed claim in [the review sheet](SOURCE-REVIEW.csv). The student author should make and explain original design and implementation decisions, record AI involvement and write the application responses personally.
3. **Early February** — freeze the demo, remove dead ends found in tests, build from a clean extracted archive and check the official terms again. Rehearse on an offline device without notification permission. Keep the optional email handoff out of the judged path.
4. **After the challenge** — only add a second city when a local reviewer can maintain the content. Separate local sources, eligibility and questions into a versioned pack. Today the task order and route logic are Turin-specific. A new JSON file alone would be insufficient. Reuse the board for another verified encounter such as checking originals at a university desk.

## Challenge constraints

[Apple’s 2027 overview](https://developer.apple.com/swift-student-challenge/), [eligibility](https://developer.apple.com/swift-student-challenge/eligibility/) and [terms](https://developer.apple.com/swift-student-challenge/policy/) list February 8–28, closing February 28 at 11:59 p.m. PST. The Xcode app is an accepted format. Plan for three minutes, local assets, offline judging, a ZIP up to 500 MB and Xcode 27 or later. No sign-in or judge tracking.

Apple requires English content. The new dialogue uses English. The existing guide still names Italian institutions and gives some local vocabulary in English explanations. Apple’s terms do not explicitly exempt glossary material. Review those terms and source titles before submission. The app and essays require individual work. AI assistance with specific tasks must be fully disclosed. A log alone cannot demonstrate personal authorship or technical understanding.

## Verification limits

The app compiled for generic iOS and the simulator test target compiled. A clean Release build from the unpacked source ZIP also passed. Builds used Xcode 27.3 with code signing off and a local compiler flag for Apple macros inside the restricted build environment. No project build settings were changed for this.

A temporary macOS Swift Testing harness ran 159 tests. It used the real models, services, sample content and AppModel with the resource bundle adapted, excluding the iOS app entry point, views and audio adapter. All 12 Python review tests passed. The preview is a SwiftUI component render. CoreSimulator was unavailable, so no iOS runtime behavior, audio, tap targets, physical pairing, accessibility or three-minute timings are certified by this review.
