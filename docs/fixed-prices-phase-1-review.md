# Prices that no longer rise with a stage · Phase 1 review

**Status: approved by the user on 30 December 2026, with the remaining phases to be done in one go and one review at the end.** Six agents worked on this: one read Orbivore, one looked at nine other games, one measured the game of today, one designed and simulated the new numbers, one worked out the change in the code, and one tried to break the proposal.

## Were you right?

| Your suspicion | Finding |
|---|---|
| Orbivore does not do this | **Right.** No price there depends on the stage. It rises only when you buy. Eight other games that were checked do the same in normal play. A ninth, Widget Inc., had a rule like ours. Players disliked it and its developer removed it |
| It makes the game feel slower | **Right.** A stage promises 100 times the production and raises every price, and your Cycles, 80 times. What is left is 1.25 times, about as much as one hour of normal play. The first visits after Supercomputer even bring fewer levels than a usual visit |

The rule is not the only cause. Late Server and early Supercomputer also drag because their goals are far away and Supercomputer opens nothing new to buy.

## The proposal

1. **A price rises only when you buy.** Reaching a stage changes no price and takes nothing from your Cycles.
2. **Every stage really gives 10 times the production.** Everything you own earns ten times as much, at the prices you know. That is the shopping spree after a stage that is missing today.
3. **Things that open later have prices for their time.** They are fixed from the start and stay as they are.
4. **Goals, part needs and some strengths are set again**, so that the game keeps its length and every item still matters by at least 10%. About 23 things become stronger, none weaker.
5. **The design Fabric moves to Supercomputer**, which opens nothing to buy today.

### Why ten times?

| Real gain at a stage | Result |
|---|---|
| 3 times | Too weak: several items matter by only 3% |
| **10 times** | Works |
| 100 times, as written today | Upgrades hit their limit of 1,000 levels, and numbers grow to 130 digits |

## Measured with the real engine, first draft

| Regular player, day | Server | Supercomputer | Data Center | Neural Network | End |
|---|---:|---:|---:|---:|---:|
| Live now | 1.7 | 4.7 | 6.8 | 14.6 | 16.2 |
| Proposal | 1.6 | 4.2 | 6.3 | 13.8 | 15.3 |

- In the 24 hours after Supercomputer a player buys 508 levels by hand instead of 104.
- The weakest upgrade matters by 11.9% and the weakest skill by 10.6%.

**The draft had three flaws. They are part of the work, not of the result:**

| Flaw | Correction |
|---|---|
| Someone who plays twice a day would have finished half a day later than today | Lower goals between Computer and Server, and between Data Center and Quantum Computer. A trial with them ends 0.9 days earlier for that player too. A few single stages still come up to ten hours later there, which has to go as well |
| After the first quarter of an hour nothing new came until the next morning | Heat sink and Dual rail come within the first hour, and one more thing around minute 30 |
| Designs were listed in an order in which you cannot buy them | Sorted by price |

## Your save

- Nothing you own is taken away. Production, Cycles and Operations are at least as high after the move as before.
- A stage gives 10 instead of 100 in the new list, so the difference comes back as more parts.
- The next step is reached at once, and your balance buys far more than before, because every old price falls.
- Tested with 17 simulated saves from the first minutes to day 15: all of them finish sooner than without the move. In four of them single steps come up to three hours later, and the critic found one with five hours. The finished version has to remove that.

## What it takes

- A sixth set of rules in the engine, a new list networks.2, one more kind of move for saves, and new texts at a stage. The old rules stay for saves that have not moved.
- "Prices and your Cycles grew together" disappears. A stage says what it gives, and it is true.
- The key for buying the most stands there from the start, because the bursts need it.
- It costs nothing to run.

## Questions

1. **Is this the right rule: prices never move with a stage, and a stage really gives 10 times?** Recommended: yes.
2. **May I do the remaining phases in one go, with one review at the end?** Recommended: yes. The change is clear, and you would get it sooner. The risk is that a wrong assumption is noticed later. The save move is one-way, so I would again make a backup first.
