# Research plan · Review

**Status: approved and live on staging.** Two wishes of 31 December 2026: plan every project as soon as Faster labs is bought, and no price limit.

## What you get

1. **Faster labs opens the whole plan.** Every open project can go into it at once, for example Parallelism and Lithography at Processor. Before, that needed the stage Computer.
2. **No price limit.** The page shows the order of the projects and nothing else.
3. **Older plans keep running.** If your plan still has a limit, it is lifted when your save moves to the new rules.

## What changed inside

| Where | Change |
|---|---|
| Rules | A new list, `infinite.2`. It differs from `infinite.1` in one value: the first stage opens plans with several projects |
| Server | A save that moves to these rules keeps its plan without a price limit |
| App | The plan page without the limit. The new-rules notice says that a plan can hold several projects now, to whom it applies. No stage card names such plans any more |

The engine is the same as before.

## The pace

Six kinds of players, played with the real engine up to the end of Supercomputer. Everybody reaches Computer at the same time as before or up to 19 minutes earlier. Later steps move by minutes in both directions, never more than 1% later. From Computer on both lists play the same.

## What was checked

| Check | Result |
|---|---|
| Rules | 1,517 tests |
| Pace | 6 new tests. The other pace tests use lists that did not change |
| Server | 1,514 tests |
| The app with the real server code | 24 tests with two phones and random games, on `infinite.1` |
| The screens | All 99 on the Mac. One of them tapped too early after coming back from the Home Screen and lost its tap. It waits now and passed eight times in a row |
| The screens in Xcode Cloud | Build 30000038: 99 passed, 0 failed |
| Staging | A new save moved from `machines.4` to `infinite.2` and was deleted afterwards |
| Requirements | 1,758 active, none without a test or other evidence |

## Your save

Everything stays as it is. **The move is one-way,** as with every new list. Staging was backed up right before the switch. Build 30000039 is on TestFlight and as a private install.
