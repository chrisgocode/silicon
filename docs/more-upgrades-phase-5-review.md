# More upgrades · Phase 5 review

**Status: approved on 23 December 2026. Strengths, prices and the numbers at which stages open may be adjusted if the real engine asks for it, and every change is reported.** Phase 5 wrote the tests for the update before the update itself. They fail now, as they should. Phase 6 builds the update until they pass. The game on your iPhone and the server have not changed.

**All 708 active requirements are covered:** 697 have a test, and 11 need a measurement on a real iPhone or a running server ([list](evidence.md)). 106 of them are new in this update.

## What was built

| Part | Tests that fail | What they check |
|---|---:|---|
| Rules of the game | 214 | All 14 kinds of effect, prices, designs, milestones, Overclock, moving your save, random games. 25 are pinned examples that the app must match too |
| Pace | 48 | A regular player reaches new stages on time and always has something new to buy. Leaving out any single choice delays Supercomputer by at least 10% |
| Server | 192 | Checking and replacing the list, moving saves, two devices. 36 are random games on two devices |
| App | 39 | The new section, "until it doubles", the income while away, names from the list, messages |
| iPhone simulator | 3 | VoiceOver, the largest text, the first designs below the parts |

**Every older test still passes, except two that I extended on purpose:** one lists the rule versions that the engine knows, the other compares the app with all pinned examples.

One app test confirms the small mistake from phase 4 in the game you have now: with all 24 coolers bought, the summary still advises you to buy coolers. Phase 6 fixes it.

## How far you can trust the tests

A failing test proves little until something correct has made it pass. So I built throwaway stand-ins, and none of them is in the game.

| Part | Trust | Why |
|---|---|---|
| Rules | **High** | A second, slow calculator that follows the written rules passes the tests. I put 62 mistakes in it. The tests caught 60, and the other two change no result |
| Server | **High** | A trial version passed the new tests and 72 random games. I put 55 mistakes in its checks and in the moving of saves. The tests caught 51 at first. Three of the others were real gaps and now have tests. The last one changes no result |
| Pace | **Medium** | The numbers come from my estimate. Nothing has played the list with the real engine yet |
| App | **Lowest** | The tests start, play and read the screen, and fail on what is missing. Nothing has made them pass yet, so expect a few corrections in phase 6 |
| Simulator | **Lowest** | They stop at the first missing part of the screen |

I will list every expected result that changes in phase 6, instead of changing it silently.

## What changed in the approved requirements

One sentence. `CAT-PUB-016` now also refuses a list in which "Overclock lasts longer" would add less than one second. Without it, a later list could sell something that gives you nothing.

## One decision for phase 6

**May I adjust numbers in the list if the real engine shows that a choice is too weak or a stage comes too early or late?** The weakest choices, Coolers and Cluster, are at 11.9% in the estimate, so the real engine may put some below 10%.

- **Recommended: yes, only strengths, prices and the numbers at which stages open.** The 10% rule, the 46 choices and what each one does stay as approved. I report every changed number.
- Alternative: I stop and ask you about each one.

## Next

After approval, phase 6 goes in this order:

1. The rules in the shared engine, then the pace with the real engine and the final numbers.
2. The server. I back up the staging save first.
3. The app, then a TestFlight build for your iPhone.
4. The new list goes live on staging. Your save moves to it and keeps everything.

It creates nothing new that costs money.
