# Networks · Phase 5 review

**Status: approved on 30 December 2026, including the decision below.** Phase 5 wrote the tests for the Networks era before the era itself. They fail now, as they should. Phase 6 builds the update until they pass. Your save, the server and the released app have not changed.

**All 1,467 active requirements are covered:** 1,446 have a test, and 21 need a measurement on a real iPhone or a running server ([list](evidence.md)). 233 of them are new in this update.

## What was built

| Part | Tests that fail | What they check |
|---|---:|---|
| Rules of the game | 189 | Links, large numbers of parts, jobs, lab time, the Grand Challenge, Breakthroughs, the split branches, moving older saves, random games. 32 are pinned examples that the app must match too |
| Pace | 135 | A regular player never waits long for something new. Leaving out any single upgrade, design, project or skill costs at least 10%. No order of the skills is a trap |
| Server | 345 | Checking and replacing the list, jobs on two devices, moves between lists, older apps, random games on two devices |
| App | 88 | The Hub with its pages, the key beside Lab, the tree, the summary after an absence, two devices |
| Pictures | 6 | Each new place has whole pixels, a clean loop and a visible Overclock |
| iPhone simulator | 14 | Tapping through the Hub, VoiceOver, the largest text, a small iPhone |

**Every older test still passes, except two that I changed on purpose** (see "What I found").

## How far you can trust the tests

A failing test proves little until something correct has made it pass. So I built throwaway stand-ins, and none of them is in the game.

| Part | Trust | Why |
|---|---|---|
| Rules | **High** | A second, slow calculator that follows the written rules passes them. I put 117 mistakes in it. The tests caught 103 at first. Twelve of the others were real gaps and now have tests. The last two change no result |
| Server | **High** | A trial server that follows the written rules passes all of them. I put 87 mistakes in it. The tests caught 67 at first. Eight of the others were real gaps and now have tests. The last twelve change nothing that a player or the server can notice |
| Pace | **Medium to high** | With the slow calculator every pace test passes except one, Cluster (below). To save time this ran on one daily routine of the player instead of four. The real engine is much faster and will run all four in phase 6 |
| App | **Medium** | I connected the app to the slow calculator. That exposed several wrong test setups, now corrected. Eight tests already pass there. The others stop at the missing screen, so what comes after that point is unproven |
| Pictures and simulator | **Lowest** | The five places are not drawn for the app yet. The simulator tests build on the Mac, and the one I ran stops at the missing Hub tab. Expect a few corrections in phase 6 |

I will list every expected result that changes in phase 6, instead of changing it silently.

## What I found on the way

| Found | What happens |
|---|---|
| The design showed seven messages in an older, longer wording than the app | The design has the short ones that you see in the game |
| Leaving out the design Cluster (Server stage) costs a player only 9.6%, on all four daily routines. Your rule asks for at least 10% | Phase 6 makes Cluster stronger. The rule stays |
| In the lab room of today, Overclock changes only 1.6% of the part that Build shows. The new rule asks for 2% | Phase 6 makes it clearer |
| In the picture of Adder, the line for Compute is slightly too short for the new rule | Phase 6 redraws it |
| If two saves with different lists must be compared, the old test showed them in different lists | Both now appear in the newer list, so the numbers can be compared. Two older tests changed for this |

## One decision for phase 6

**May I adjust numbers in the list if the real engine shows that a choice is too weak, or that a stage or step comes too early or late?**

- **Recommended: yes, only strengths, prices, the numbers at which stages and steps open, what jobs pay, and how many Insights skills cost and steps pay.** The 10% rule, the limits on waiting, the five branches and what each thing does stay as approved. I report every changed number.
- Alternative: I stop and ask you about each one.

## Next

After approval, phase 6 goes in this order:

1. The rules in the shared engine, then the pace with the real engine. Server and Supercomputer become shorter, about three days each, as you approved.
2. The server. I back up the staging save first.
3. The app with the Hub and the five places, then a build for your iPhone with a list of what to try.
4. The new list goes live on staging. Your save moves to it and keeps everything.

It creates nothing new that costs money.
