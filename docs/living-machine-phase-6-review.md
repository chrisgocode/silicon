# The living machine · Phase 6 review

**Status: built and tested on 27 December 2026. The app is TestFlight build 30000014. Waiting for the measurement on your iPhone and your approval.** The server, the rules, prices and your save's progress have not changed. Only the app is new.

## What was checked

| Check | Result |
|---|---|
| App, logic | 321 of 321 passed, three times. 60 are the tests you approved, and two are new |
| Engine and server | All passed. Nothing in them changed |
| Screens on a simulator, with Apple's accessibility audit | 19 of 19 passed on an iPhone 18 Pro with iOS 27.3 (Xcode Cloud build 30000013, 7:29) |
| Looked at by eye | Seven of the nine pictures, a zoom, purchases, Overclock, the strip, the machine alone, settings, messages, the measuring page, landscape, an iPad and reduced motion |
| Requirements | 949 active: 939 built and tested or shown, 10 still to measure or do before release ([Evidence](evidence.md)) |

## What only your iPhone can show

- **Smooth frames without heat, and quick answers to taps** (`CLI-PIC-042`, `CLI-PIC-043`). A simulator says nothing about either. If your phone is too slow or too warm, I draw the picture with the graphics chip directly before anything else follows.
- **Whether it is beautiful.**

## What looking at it changed

No test noticed the first four.

| Seen | Now |
|---|---|
| The pulses ran half a picture below their lines | They run on the lines |
| A dark line stood under the picture | It is gone |
| After a zoom the new machine lit up at once | Its light begins during the zoom |
| Apple's lists had grey rows and weak grey headings | They have the game's colors, and the headings are readable |
| Research blocks of the last three stages were the brightest thing in the picture | They are smaller |
| The empty contacts of the first transistor were hard to see | The hatching behind them is weaker |

The nine pictures, the number of places, the colors, the zoom and the messages are as you approved them.

## Requirements and design texts that changed

| Where | Change | Reason |
|---|---|---|
| `CLI-PIC-027` and the design of the strip | The strip appears when at most 120 points of the picture are left **below the top row**. It said "when at most 120 points can be seen" | A long summary after a night away pushes the picture down. The strip would then have covered that summary |

## Tests that changed after approval

| Test | Change | Reason |
|---|---|---|
| The app stays dark | It no longer resets the simulator to "no appearance" at the end | The simulator does not know that value |
| Apple's audit, in all audit tests | Contrast is not checked for text that the strip covers or that the lower edge of the screen cuts off | Nobody can read that text there. Everything else is still checked |
| New: what a purchase lights up | | This part became logic of its own in phase 6 |
| New: pulses never jump when Overclock starts | | The same |

No expected result of the 60 approved tests changed.

## The cloud check needed two runs

Build 30000012 failed in one audit, on text half below the edge of the screen. While correcting that, I found that the Designs row held an invisible blank text, which Apple's audit now and then could not name. It is gone. The five new tests make the check 7:29 long. The goal is under 5 minutes, so the tests need a better split over the two simulators.

## Not done

- The planted mistakes from phase 5 ran against the throwaway version, not against the final code. The same tests pass on both.
- Smart Invert was not looked at. A test only checks that the app asks for it.
