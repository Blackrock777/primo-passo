# First-time usability test: the three-minute story

The chapter timings in `DemoSession.Chapter.targetSeconds` (20 / 35 / 45 / 35 / 15 s = 150 s) are **design targets**. Adding them up is not a usability test. This test checks whether a first-time user understands the story without help.

## The question
Can someone who has never seen the app:
1. **explain what happened** at the counter,
2. **choose a truthful response** for Sam, and
3. **identify Sam's next action**,

without coaching?

## Participants
- 3–5 people who have not seen Primo Passo. Ideally include at least one international student and one person who is not a developer.
- Each person runs it once. Do not demo it to them first.

## Setup
- Real iPhone, airplane mode on, and the app freshly installed (or "Reset demo" tapped).
- Note the device, text size and light/dark mode.
- Start a stopwatch when they tap "Try Sam’s story". **Stop it when the participant says they are done** (not when a screen appears). If they stop before "Back at the counter", record where.
- **Two separate sessions per person if possible:** first a silent timed run, then a think-aloud walkthrough. Thinking aloud slows people down, so its times are not used.
- Do not record faces or voices unless the person agrees in writing.

## Script (read aloud, word for word)
> "This app is for students who are new to Italy. Please go through the story as you normally would. Think aloud if you can. I can't help or answer questions until you finish."

Do not explain the words, point to buttons or answer questions. If someone is stuck for 30 seconds, note where, and say only: "What would you try next?"

**Record every assist:** the time, the screen, and exactly what you said. A task completed after an assist counts as *assisted*, not passed.

## Afterwards (ask in this order, write the exact answers)
1. "In your own words, what happened at the counter?"
   *Pass:* mentions being asked for a residence permit while requesting a tax code.
2. "What did Sam say, and why was that honest?"
   *Pass:* links the answer to what was confirmed, or says "not sure" led to a question.
3. "What should Sam do next?"
   *Pass:* names the next move shown (e.g. "start the permit kit", "keep the receipt with the passport").
4. "Was anything confusing, or did anything feel like a test you could fail?"
5. "What, if anything, has happened outside the app?"
   *Pass:* nothing was booked, submitted or approved. (Asked neutrally, so it doesn't suggest the answer.)

### Behavioural measures (observed, not self-reported)
- In step 1, which paper did they tap? In step 2, did they try leaving the receipt at home? Can they explain why the application stays submitted?
- In step 3, did they finish the exchange or skip it?
- In step 4, did they read or save the question for a real person?

## Record per participant
| # | Device / text size | Time (silent run) | Assists | Q1 | Q2 | Q3 | Q5 | Behaviour | Stuck points | Quotes |
|---|---|---|---|---|---|---|---|---|---|---|
| 1 | | | | | | | | | | |
| 2 | | | | | | | | | | |
| 3 | | | | | | | | | | |

## Acceptance rules (decided before testing)
- **Q1–Q3 and Q5:** passed *without assists* by at least 4 of 5 participants (or by all participants if there are fewer than 5).
- **Time:** the median silent run is at most 3 minutes. No participant is stuck for 30 seconds on the same step as another.
- **Below the bar:** change the step, then retest it with someone new.

## Accessibility evaluation (separate)
VoiceOver and the largest text sizes are evaluated in their own session, ideally with someone who uses them every day. Their times are not mixed with the results above. Record:
- whether each step can be completed;
- where focus lands after each answer;
- whether the "Card now says" announcement makes sense.

## Face-to-face test after the timed story

Put the device between two people. Give only the person opposite the student a paper prompt (kit, receipt, permit or a fourth document). Ask the student to find out which paper the other person means without handing over the device. Swap sides. Record misidentifications and taps, whether the student needed to rotate the device, and whether the two people understood the question. Repeat with a narrow display and large text. Check the single-sided alternative with VoiceOver.

Save one follow-up in personal mode. Confirm that it survives relaunch exactly once in Help, with no change to document possession, task status or staff instructions. Repeat in practice mode and confirm that nothing personal changed. Treat a mistaken claim of document possession or a leaked personal note as a release blocker.

## What to change afterwards
- If 2 or more people fail the same question, change that step before the submission.
- Report the times as you measured them, including the slow ones.
- Record the results and any changes made in `docs/PROJECT-LOG.md`.

## Status
**No participant results recorded yet.**
