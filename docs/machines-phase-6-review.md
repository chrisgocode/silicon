# The Machines era · Phase 6 review

**Status: approved on 23 December 2026.** The rule that every single upgrade matters by at least 10% stays as it is. The era is built with the approved rule that every purchase counts. It is live on staging since 23 December 2026, and TestFlight has build 20261223.718.

## What was checked

| Check | Result |
|---|---|
| Engine and server | 681 of 681 tests pass |
| App | 176 of 176 pass, 90 runs in a row |
| Screens on a simulator, with Apple's accessibility audit | 7 of 7 pass, three times each |
| Real app against the real server code, first rules | 20 random games and all fixed scenarios pass |
| The same with the Machines rules, including the move in the middle of a game | 35 random games and all fixed scenarios pass |
| Requirements | 602 active: 594 built and tested or shown, 8 still to measure on an iPhone or before release ([Evidence](evidence.md)) |

## A weakness of the approved balance

**After about 44 hours every percentage upgrade is at its limit.** For the remaining five days until Supercomputer only cores, memory and power supplies are left to buy. The pace was checked in Phase 5, but not how much there is to choose from on each day. The [proposal for more upgrades](more-upgrades-proposal.md) fixes this.

## What appeared only now

| Finding | Repair |
|---|---|
| At the largest text size, closing a long card left the player far below the machine | Closing a card goes back to the top |
| Captions such as "Cycles to spend" were hidden from accessibility tools | A number and its caption are read as one sentence |
| The TestFlight script did not rebuild the engine, so the app would have contained the old one | It rebuilds the engine every time |

## Tests that changed after approval

| Test | Change | Reason |
|---|---|---|
| Cycles for a save with two clock levels | Expects `(700 + 105) * 300` | The first number was calculated wrongly |
| `stagesReachedWhileAwayShareOneCard` | 1,000 seconds away | The sum reaches the stages at another time |
| `theAppShipsBothCatalogsAsPublished` | Compares with the published file | The test copy is open to every build |
| `aSmallGainIsStillShown` | Uses a fresh save for its second half | It replaced a save with an unsent purchase, which the app rightly keeps |
| `syncingWithoutTheAppCheckFirstShowsWhatWouldGo` | Accepts 300 or 301 seconds | The test clock stands on a half second. The test failed about once in 40 runs |
| `timeSpentWhileAnotherDeviceMovesTheSaveNeedsNoReview` | New | It pins the wider `CLI-SYNC-021` |
| Stand-in server of the app tests | An upload with only waiting time joins a newer save | The real server does this |
| Screen tests | Wait one second after a tap, name the element in a finding, and look for the batch buttons above the rows | The audit measured the color of a pressed button, and the test searched in the wrong direction |
| Live tests | The local server has a released build, both phones refresh before they are compared, and a phone whose sign-in ended signs in again | The new rules need a released build. The rest is what a player does |

## Good to know

- Research plans save no time compared with repeating one project and switching at the right moment. They save attention.
- If the reply to a sign-in renewal is lost and the phone stays away for more than 10 minutes, the player has to sign in with Apple again. Nothing is lost. The approved access rules require this.
- The staging save was copied before the change to `/root/silicon-backups/2026-12-23-before-machines`.

## Shown after the review

- Your own save moved to the Machines rules when the new build opened on 23 December: from revision 88 under the first rules to revision 91. Saves are stored encrypted, so its contents were not compared from here.

## Not shown yet

- **Speed on an iPhone** and the other open rows in [Evidence](evidence.md).
