# More upgrades · Phase 6 review

**Status: approved on 24 December 2026.** The new list is live on staging since 24 December 2026, and TestFlight has build 20261224.349.

## What was checked

| Check | Result |
|---|---|
| Engine and server | 1,161 of 1,161 tests pass |
| App | All pass. 40 earlier runs in a row had no failure |
| Screens on a simulator, with Apple's accessibility audit | 10 of 10 pass |
| Real app against the real server code, with designs | 18 random games and all fixed scenarios pass, including moving a save from either older set of rules |
| The same with the two older sets of rules | Pass |
| Deliberate mistakes in the app | More than 30. The tests missed a few at first and got additions. The last few additions were not tried again with the mistake in place |
| Requirements | 708 active: 700 built and tested or shown, 8 still to measure or do before release ([Evidence](evidence.md)) |

## The one number that changed

| Number | Approved | Now | Reason |
|---|---|---|---|
| Operations needed for Supercomputer | 1.2 × 10^37 | **1.4 × 10^37** | Leaving out Coolers delayed Supercomputer by only 6.8%, and Cluster by 9.4%. Now every choice delays it by at least 11% |

No strength and no price changed.

## The pace with the real engine

| Player | Supercomputer after | Longest wait for something new |
|---|---:|---:|
| Light: 4 visits a day, one minute each | 8.0 days | 53 hours |
| Regular: 7 visits a day, three minutes each | 6.7 days | 46.5 hours |
| Keen: 11 visits a day, seven minutes each | 5.8 days | 35 hours |

**The longest wait is always the last one**, between the last new design and Supercomputer. The approved limit of two days is for the regular player, who stays just below it. The light player waits five hours more than that. All three still have at least 13 different things to buy on every day. This is the first thing to look at when the list is tweaked.

## Requirements and design texts that changed

| Where | Change | Reason |
|---|---|---|
| `CAT-PUB-016` | Also refuses a list in which a longer Overclock adds less than one second | Such an upgrade would give nothing |
| `CAT-PUB-018` | Also refuses an upgrade with more than 1,000 levels | Such a list could make the server slow |
| `CLI-UI-031` | The card about new rules names only the stages that the move itself reaches | It listed stages the player already had |
| Client design | Designs has its own bar across the whole width below the three sections | Four names do not fit side by side on a small iPhone |

## Tests that changed after approval

| Test | Change | Reason |
|---|---|---|
| `testThePlanIsReorderedWithButtons` | Expects three projects | Lithography opens at Processor |
| `testDesignsWorkAtTheLargestTextSize` | Uses Workstation instead of Server | Server is the last stage with designs, so the line about further designs is not there |
| Search in the screen tests | Also scrolls back up | It only looked downwards |
| `beforeCoolersOnlyTheLimitIsNamed` | Waits for the sync at opening | It failed now and then, also before this update |
| Live tests | Switch the rules in the order of the real server, and go back with a rollback | The server rightly refused the wrong order |
| Five new app tests, and additions to others | New | The deliberate mistakes showed the gaps |

## What was repaired on the way

| Finding | Repair |
|---|---|
| The limit of ten seconds for signing in with Apple could run longer or never end on a busy device. This was in the older version too | It counts from its start |
| With all 24 coolers bought, the summary still advised buying coolers | It no longer does |
| VoiceOver said "Show the 1 designs you built" | "Show the design you built" |

## Shown on staging

- **Your own save has moved.** It went from revision 96 with the Machines rules to revision 99 with the new ones on 24 December. Saves are stored encrypted, so its contents were not compared from here.
- The staging save was copied before the change to `/root/silicon-backups/2026-12-23-before-designs`.

## Not shown yet

- **Speed on an iPhone** and the other open rows in [Evidence](evidence.md).
- Right after opening, a few seconds of play may count as time away while the first sync runs. This was seen only in a test.
