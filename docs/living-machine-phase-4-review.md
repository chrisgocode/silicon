# The living machine · Phase 4 review

**Status: approved on 27 December 2026, with both recommendations.** Phase 4 looked for requirements that could be built in two ways, clash when combined, or do not fit today's app. No code has changed.

There are **6 new requirements** and 13 reworded ones. The update now has 62 new requirements in total, and 4 existing ones are open again.

## Your decisions

### 1. A zoom waits for you, also after the app was closed

Until now the design dropped a zoom that you had not seen when the app was closed. But iOS closes apps in the background at any time. A new stage comes only every five to seven days near the end, so you would sometimes miss the best moment of the week.

**Recommended:** the app remembers on each device which picture you last saw, and zooms from there. A stage that you reached on another device still changes the picture without a zoom, as you approved.

### 2. The stage card moves below the picture

Today the card for a new stage appears at the very top. It would push the picture down just as it starts to zoom, and a long card would push it off the screen.

**Recommended:** the card stands directly below the picture and its message. You see the zoom first and then read what is new. The card after a rule update moves there too.

## Mistakes the audit prevented

| Found | Now |
|---|---|
| After this update the app would not have known which picture you saw last. It could have zoomed from Transistor through to your present stage | A save starts with its present stage and no zoom |
| The strip appeared when a third of the picture was left. On an iPad, part of a frozen picture would have stayed visible below it | The strip appears when it covers all that is left |
| Your save moved with its goal, so its thresholds can differ from the list. The pulses would have used the wrong ones | They use the thresholds of the progress line |
| A machine can have a stage but fewer Operations than the stage needs today. The spacing of the pulses would have had no valid value | They stand as far apart as they can |
| A part with a tiny share of production would have had an invisible line | A line is at least 3 points wide |
| On a phone where the app cannot tell how it was installed, players could have seen the measuring page | Then it is not offered |

## The three situations from phase 3

| Situation | Result |
|---|---|
| The rules change while the picture zooms | The zoom ends, and the picture shows the machine under the new rules |
| You turn the phone during a zoom | The zoom goes on at the new size |
| Overclock ends while the app is in the background | You come back to a picture without the glow. Nothing is replayed |

## Do saves from earlier rules look right?

I let two simulated players start with the older rules and move to the present ones at different moments.

| Question | Result |
|---|---|
| Can a picture look too empty after the move? | Yes, at first. One that moves at Workstation or later often starts with one filled place for each part, like a new arrival at that stage |
| How long does that last? | In the runs that went on for a day, the machine had reached the next stage or filled more places by then |
| Can a picture break or go backwards? | No. There is always at least one filled place, and parts are kept in every move |

I changed nothing here. Your own save is encrypted in the backups, and I did not open it.

## Checked and unaffected

Rules, prices, the server, the API contract, syncing, accounts and recovery. The picture reads the save and never writes to it. What the app remembers about pictures stays on the device.

## Checks

- No duplicate or unknown requirement numbers.
- I did not run the tests, because no code changed. 62 requirements have no test yet, which is expected until phase 5.
- I did this audit myself. No independent reader took part.

**Not proven yet:** smoothness, warmth and battery. Your iPhone decides that in phase 6.

## Next

After approval, phase 5 writes the tests, which must fail at first. Phase 6 then builds the update.
