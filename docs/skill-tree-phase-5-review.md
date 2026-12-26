# Skill tree · Phase 5 review

**Status: approved on 26 December 2026. Strengths, prices, the numbers at which stages and steps open, and the Insights that skills cost and steps pay may be adjusted if the real engine asks for it, and every change is reported.** Phase 5 wrote the tests for the skill tree before the skill tree itself. They fail now, as they should. Phase 6 builds the update until they pass. Your save, the server and the released app have not changed.

**All 887 active requirements are covered:** 876 have a test, and 11 need a measurement on a real iPhone or a running server ([list](evidence.md)). 178 of them are new in this update.

## What was built

| Part | Tests that fail | What they check |
|---|---:|---|
| Rules of the game | 284 | Steps and Insights, all 24 skills, rearranging, the second lab, automatic orders and Overclock, goals that move with your save, random games. 31 are pinned examples that the app must match too |
| Pace | 84 | A regular player reaches new stages on time and nearly always finds something to buy. Leaving out any single upgrade or skill delays Supercomputer by at least 10% |
| Server | 259 | Checking and replacing the list, moving saves, two devices. 36 are random games on two devices |
| App | 54 | The tree, what a skill changes before you learn it, rearranging, the settings for orders, the summary after an absence, the short wait between two devices |
| iPhone simulator | 4 | VoiceOver, the largest text, the reading order, rearranging. Not run yet |

**Every older test still passes, except two that I extended on purpose:** one lists the rule versions that the engine knows, the other compares the app with all pinned examples.

## How far you can trust the tests

A failing test proves little until something correct has made it pass. So I built throwaway stand-ins, and none of them is in the game.

| Part | Trust | Why |
|---|---|---|
| Rules | **High** | A second, slow calculator that follows the written rules passes them. I put 69 mistakes in it. The tests caught 66 at first. Two of the others were real gaps and now have tests. The last one changes no result |
| Server | **High** | A trial version passed the new tests and 300 random games on two devices. I put 55 mistakes in its checks and in the moving of saves. The tests caught 50 at first. One of the others was a real gap and now has a test. The other four change no result |
| App | **Medium** | I connected the app to the slow calculator. That exposed several wrong test setups, now corrected. Two tests already pass there. The others stop at the missing screen, so what comes after that point is unproven |
| Pace | **Medium** | The numbers come from my estimate, and these tests have never run to the end. Nothing has played the list with the real engine yet |
| Simulator | **Lowest** | They have not run on a simulator. Expect a few corrections in phase 6 |

I will list every expected result that changes in phase 6, instead of changing it silently.

## What changed in the approved requirements

| Requirement | Change | Why |
|---|---|---|
| `ECO-MOVE-027`, new | If a later list adds a new stage, an older save first moves to the goal it was working toward. Then it heads for the next stage in the new list | The rules did not say, and the Networks era will add stages |
| `MCH-MERGE-015`, longer | If two versions of a save cannot be combined and you decided nothing in either, the server's version stays | Otherwise the app would ask you to choose between two saves without a reason |

## One decision for phase 6

**May I adjust numbers in the list if the real engine shows that a choice is too weak, or that a stage or step comes too early or late?** In the estimate, the weakest skill is at 11.2% and the weakest upgrade at 11.8%, so the real engine may put some below 10%.

- **Recommended: yes, only strengths, prices, the numbers at which stages and steps open, and how many Insights skills cost and steps pay.** The 10% rule, the four branches, the 24 skills and what each one does stay as approved. I report every changed number.
- Alternative: I stop and ask you about each one.

## Next

After approval, phase 6 goes in this order:

1. The rules in the shared engine, then the pace with the real engine and the final numbers.
2. The server. I back up the staging save first.
3. The app, then a TestFlight build for your iPhone.
4. The new list goes live on staging. Your save moves to it and keeps everything.

It creates nothing new that costs money.
