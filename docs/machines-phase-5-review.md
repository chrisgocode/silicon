# SILICON · Machines era, phase 5 review

**Status: approved on 22 December 2026. Low-power design may be adjusted if the real game shows that it is too weak.** Phase 5 wrote the tests for the new era before the game itself. They fail now, as they should. Phase 6 builds the era until they pass. The game on your iPhone and the server have not changed.

**All 594 active requirements are covered:** 583 have a test, and 11 need a measurement on a real iPhone or a running server ([list](evidence.md)). 124 of them belong to this era.

## What was built

| Part | New tests that fail | What they check |
|---|---:|---|
| Rules of the game | 133 | Stages, prices, upgrades, power, coolers, Overclock, research plans, moving your save. 24 of them are pinned examples that the server and the app must also match |
| Pace | 13 | A regular player reaches a new stage in the first two hours, on the first day and before the fifth day. Every upgrade is worth buying |
| Server | 85 | Publishing the new rules, moving saves, two devices. 24 of them are random games on two devices |
| App | 36 | Stages, the three sections, buying 1, 10, 100 or Max, research, cards, messages |
| iPhone simulator | 4 | VoiceOver, the largest text, ordering the plan with buttons, using the game while a card is open |

All older tests still pass. The app also has one new test that passes already: it checks that a message does **not** appear, which is true today.

## How far you can trust the tests

A failing test proves little until something correct has made it pass. So I built throwaway stand-ins, and none of them is in the project's game code.

| Part | Trust | Why |
|---|---|---|
| Rules | **High** | A second, slow calculator that follows the written rules passes the tests. I put 44 mistakes in it, and the tests caught all of them |
| Server | **High** | A trial version passed the new tests and 120 random games. I put 26 mistakes in it. The tests caught 24 at first. The other two were real gaps and now have tests. One older test failed with the trial because of a mistake in the trial, which phase 6 must not repeat |
| Pace | **Medium** | 11 of 13 pass with the estimates from phase 4. The other two need the real engine. If the estimates are off, the game's numbers need tuning |
| App | **Lowest** | The tests start, play and read the screen, and fail on what is missing. Nothing has made them pass yet, so expect a few corrections in phase 6 |
| Simulator | **Lowest** | They stop at the first missing card |

I will list every expected result that changes in phase 6, instead of changing it silently.

## What changed in the approved design

Writing the tests showed four things:

| Found | Change |
|---|---|
| A later update could drop an upgrade or stage that players already own | The server refuses to make such rules active: new requirement `CAT-PUB-013` |
| Two requirements covered a case that can never happen: removing extra time changes how many power supplies a stage gave | `CLI-SYNC-030` is deleted, and `MCH-TIME-004` has its earlier, simpler wording again |
| It was unclear what a price question answers for a save that has not moved to the new rules yet | It is refused. Only playing on moves a save |
| Everything you buy has a last level, but the app always expected a price | The price can now be missing, and the screen says "highest level" |

## One decision for phase 6

**May I adjust low-power design if the real game shows that it is too weak?** Each upgrade must matter: without it, Supercomputer must come at least 10% later. Low-power design reaches 10.4% in the estimate, so the real engine may put it just below.

- **Recommended: yes, only its own price or strength, and I report the change.** The rest of the approved numbers stay.
- Alternative: I stop and ask you first.

## Next

After approval, phase 6 goes in this order:

1. The rules in the shared engine, then the pace test with the real engine.
2. The server, then the staging server and the new rules there.
3. The app, then a TestFlight build for your iPhone. Your save moves to the new rules and keeps everything.

It creates nothing new that costs money. I back up the staging save before the rules change there.
