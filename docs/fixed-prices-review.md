# Prices that no longer rise with a stage · Review

**Status: built, tested and live on staging since 30 December 2026. TestFlight and the direct install are both build 30000029. This is the one review at the end that you asked for.** [What was wrong, and why ten times](fixed-prices-phase-1-review.md) was approved before.

## What you get

1. **A price rises only when you buy.** Reaching a stage changes no price and leaves your Cycles alone.
2. **A stage gives a real 10 times.** Before, 100 times production met 80 times higher prices, which left 1.25 times.
3. **The stage card says "Prices stay the same."**
4. **All five amounts, up to Max, are on Build from the first purchase on.** The bursts after a stage need them.

## What it does to the pace

Regular player, days until each point, played with the real engine:

| | Before | Now |
|---|---:|---:|
| Computer | 0.4 | **0.2** |
| Server | 1.7 | **1.1** |
| Supercomputer | 4.7 | **4.0** |
| Data Center | 6.8 | **6.0** |
| Quantum Computer | 12.5 | **10.6** |
| End of the era | 16.2 | **14.3** |

- **The day after Supercomputer was the emptiest one.** It has 823 purchases now instead of 250. After every stage from Computer on there are at least 790.
- **The first hour is fuller.** Someone who stays reaches Computer after 28 minutes instead of 69.
- **The 10% rule holds for everything.** The weakest things are Load balancing and Masks at about 11%.
- Eleven kinds of players were tried: short visits, two visits a day, people who only buy what is cheapest, and others. All of them finish 1.3 to 2.2 days sooner.

## Your save

- Nothing you own is taken away. Production, Cycles and Operations are at least as high after the move.
- **You reach your next step at once**, and you own many times more parts. A stage counts 10 instead of 100 in the new list, so the difference comes back as parts, and 20 times on top.
- Your research plan, running projects, jobs and Challenge go on.
- Twelve saves of the present list and eight of the one before it were moved. None of the twelve reaches a later step later than without the move, and none of the eight its next stage.
- **Your own two saves have not been opened with the Hub version yet.** They come from the lists before it and move straight to fixed prices, in one go.
- The move is one-way. Every save was backed up first, and nobody has played since the backup.

## What was checked

| Check | Result |
|---|---|
| Engine, pace and server | 2,844 tests in one run, with 450 random games against the separate slow calculator and every daily routine. All passed but four about pictures, which are corrected below and pass now |
| App, logic | 537 of 537 passed, twice in a row. The sync tests also passed nine times on a single slowed-down core |
| Screens | 82 of 82 passed in Xcode Cloud. That was repeated after the last correction. The very first run failed on two tests that still expected the old list |
| Real app against the real server code | Two phones moved a networks.1 save to fixed prices and stayed in step. Random play got through 11 stages |
| Requirements | 1,482 active: 1,462 have a test, 20 need other evidence. 19 are still open, all from earlier work ([Evidence](evidence.md)) |

## Two mistakes the last run found

- **A phone could stop syncing for good.** One phone sent a purchase just after another device had moved the save to newer rules. What was bought after that was still written the old way, and every later sync failed on it. Nothing was lost. It came with the Hub version. A failing test had shown it before, and I had wrongly put that down to a busy computer. It is corrected and has three tests of its own. Builds up to 30000027 still have it.
- **Four backgrounds missed the drawing rules (CLI-PIC-068).** The loops now start one frame later, and in the lab room the inside edges of the rack glow under Overclock. My runs for the Hub had left this test out.

## What changed from the approved proposal

| What | Why |
|---|---|
| Moved saves get 20 times more parts on top | Without it some steps would come up to eight hours later |
| Something new every 20 minutes at most in the first hour. I had first written 15 | The longest wait is 18.8 minutes. It was 21.9 before. 15 would have taken another round on all numbers |
| Load balancing ends at 960 levels instead of 1,000 | Above that its numbers would no longer be exact. Nobody comes near it |
| The last step of Supercomputer needs 3.5 × 10^55 instead of 3.1 × 10^55 | Load balancing was at 9.4% and is above 10% now |
| Wide memory, Power planes, Twin machine, Good reputation and the three Breakthroughs are stronger | They would have mattered by less than 10%, or one side of a choice would have been better |

All goals and prices are in the [economy design](intent/economy/economy-design.md#fixed-prices). Nothing became weaker.

## Known

- **Two unusual players reach one early step later than before:** three hours for someone with few visits who buys one of everything in turn, and 40 minutes for the same with two visits a day. Both finish the game more than a day sooner.
- A stage opens a burst of buying. If it feels like too much at once, the goals of the next steps are the place to turn, not the prices.
- **Older builds have to be updated.** A save that has moved asks builds below 30000026 for the new version. A trial player on staging showed this.

## Not shown yet

- Your own two saves moving. They are encrypted, so I did not open them. Trial and test saves from the same two lists moved well.
- Speed and feel on a real iPhone.
- The 20 requirements that need other evidence, as listed in [Evidence](evidence.md).
