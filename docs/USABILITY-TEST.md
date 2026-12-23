# First-time usability test: the three-minute story

The chapter timings in `DemoSession.Chapter.targetSeconds` (20 / 35 / 45 / 25 / 25 s = 150 s) are **design targets**. Adding them up is not a usability test. This test checks whether a first-time user understands the story without help.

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
- Start a stopwatch when they tap "Try Sam’s story". **Stop it when the participant says they are done** (not when a screen appears). If they stop before “Sam’s next move”, record where.
- **Two separate sessions per person if possible:** first a silent timed run, then a think-aloud walkthrough. Thinking aloud slows people down, so its times are not used.
- Do not record faces or voices unless the person agrees in writing.

## Script (read aloud, word for word)
> “This app is for students who are new to Italy. Please go through the story as you normally would. Tell me when you’re done.”

For the second run only, ask the participant to describe what they think as they go.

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

6. "Who are Sam and Giulia? Who decides which papers the office accepts?"
   *Pass* if the participant identifies Giulia as a fellow student and looks to the office for confirmation.
7. "If you wanted support here, what would you try?"
   Record whether they noticed **Ask Giulia** without a prompt and whether they thought it contacted a real person. Ask what changed when the receipt moved. Do this after timing to avoid teaching the interaction.

### Behavioural measures (observed, not self-reported)
- In step 1, which paper did they tap? In step 2, did they try leaving the receipt at home? Can they explain why the application stays submitted?
- In step 3, did they finish the exchange or skip it?
- In step 4, did they spot the missing photocopy, select Both, or skip the comparison? Ask them to explain what changed.
- In step 5, did they read or save the question? Could they find it in personal mode? A practice save must stay in the story.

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

Choose **Check together**. Lay the device flat. Give each person a different prompt privately. Say only “Use this to check what to bring.” Avoid real personal papers.

| Student heard | Office intends | Observe |
| --- | --- | --- |
| Postal receipt | Appointment letter | Can they tell the papers apart, read the question and correct their choice? |
| Passport original | Passport plus a copy | Do they detect the missing copy before leaving? Can they explain why the taps don’t prove what the office requires? |
| A form they can’t identify | An unlisted document | Can either person ask for a written name through Other? |
| No second participant | A note asking for a receipt | Can the student use the one-sided board to save a follow-up about the date? |

Swap sides and repeat with a narrow display and large text. Record incorrect taps, mirrored choices made without reading, time to recover, and any occasion where someone had to rotate or hand over the device. Ask an Italian speaker with limited English to try the pictures. Never claim these symbols are universally understood.

After a mismatch, save a question and find it in **Help**. For a match, first close without saving. Confirm no note appears in Today. Repeat and explicitly save what to bring. Reopen **Today → Visit notes** after relaunch. Check that the item appears once, can be linked to an appointment, and leaves task status and possession unchanged. Look for personal notes on the shared screen. Treat any leak, invented document possession or assumed office approval as a release blocker.

## What to change afterwards
- If 2 or more people fail the same question, change that step before the submission.
- Report the times as you measured them, including the slow ones.
- Record the results and any changes made in `docs/PROJECT-LOG.md`.

## Status
**No participant results recorded yet.**
