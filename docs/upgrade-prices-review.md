# SILICON · Gentler prices, faster buying and automatic research as a skill · Review

**Status: live on staging since 29 December 2026 as machines.4, policy revision 5. The app is TestFlight build 30000021. The three questions of the proposal were answered with yes the same day. Waiting for approval.**

## What changed

1. **Levels multiply.** Each level of the ten upgrades that raise production multiplies the one before it, so level 200 helps as much as level 2.
2. **Gentler prices.** The next level of these ten costs 30% more instead of 100% more. Coolers, Capacitors, Voltage and Standby power stay as they were.
3. **Same length.** A level gives 2% where it gave 10%, and 1% where it gave 5%. The goals from Computer on are set again, and Supercomputer still takes 6.6 days.
4. **Every item still matters.** Leaving out any upgrade, design, project or skill delays Supercomputer by at least 10%. Four skills became a little stronger for that: Wide memory, Power planes, Better masks and Shared notes.
5. **Every quick tap buys.** The key no longer waits for the last purchase to be saved. In a test of 30 taps at 15 to 20 a second, the old app bought 14 and the new one 27. The three it missed came 33 milliseconds after the tap before, faster than a finger.

6. **Automatic research is a skill.** It comes with Faster labs, the first Intelligence skill, for 2 Insights. Until then every project is started by hand, and Lab names the skill with a key that leads to it.

The exact numbers are in the economy design under [Gentler prices](intent/economy/economy-design.md#gentler-prices).

## Checks

| Check | Result |
|---|---|
| Requirements, types, server and engine tests | All passed |
| App logic tests | 409 of 409 |
| Simulator tests in Xcode Cloud, build 30000020 | 67 of 67 |
| App against a real server on the Mac | All four sets of rules passed. Two tests with skills failed at first through mistakes in the tests |

Apps older than build 30000020 keep playing the old rules and ask for the update. A copy of staging from before the change is in `/root/silicon-backups/2026-12-29-before-gentler-prices`.

## Existing saves

They keep all their strength. Their levels rise to the number that gives this strength under the new rule: Clock speed at level 60 becomes level 99, and its next level costs less than before.

**Later saves run ahead.** They start with the strength of the old levels and find cheap new ones. The simulated player who moves in the first morning still needs 6.5 days, one who moves on the third day reaches Supercomputer after 2.6.

**A research plan that runs keeps running.** It can be changed as before. Once it is turned off, setting a new one needs Faster labs. A rebuild that drops the skill stops the plan, and the screen says so before.

## Automatic research as a skill

| Question | Answer |
|---|---|
| Why Faster labs? | It is the first skill of its branch, so a player can have it with the first two Insights, at Adder. Two other places were tried: with Second lab about twenty items fell below 10%, and with Automatic orders the Intelligence branch needed 50% longer |
| What is it worth? | A player who leaves it out reaches Supercomputer 67% later. That is the strongest skill of the game |
| Is a branch a trap? | No, for a player who learns Faster labs before the rest: Architecture +6%, Efficiency +5%, Intelligence +24%, Automation +16% |

**One measurement changed for this.** The rule is that completing one branch first costs at most 25%. A player who finishes Architecture, Efficiency or Automation without Faster labs first needs 33%, 26% or 48% longer. That is the price of having no automatic research, not of the branch, so the check now lets this player learn Faster labs first.

## Finding

The prices were too steep from the second day on, and the levels were too weak for them.

| | SILICON before | Other idle games |
|---|---|---|
| Price of the next upgrade level | +100% for most upgrades | +7% in AdVenture Capitalist, about +10% in Idle Idol, +15% in Eric Guan's example |
| What a level gives | +5% or +10% of the first value, added up. Level 81 of Clock speed makes cores about 1.1% better | Often added up too, but with a far flatter price, or +10% that compounds |
| Relief | Parts double at nine counts. The last is 5 million, which a regular player passes on the second day | AdVenture Capitalist also doubles, at 25 and 50 of a kind |

A steep price alone is not wrong. It becomes a wall when each level also gives less, and when nothing else speeds the machine up.

## Measured with the real engine

The regular player of the [economy design](intent/economy/economy-design.md#checking-the-pace), seven visits a day. Both games reach Supercomputer after 6.6 days.

| Day | Before: levels bought per visit | Visits without one | Now | Visits without one |
|---|---|---|---|---|
| 1 | 25.9 | 1 of 7 | 51.9 | 0 of 7 |
| 2 | 3.9 | 3 of 7 | 47.7 | 3 of 7 |
| 3 | 1.1 | 4 of 7 | 6.4 | 1 of 7 |
| 4 | 1.0 | 2 of 7 | 3.7 | 1 of 7 |
| 5 | 1.1 | 0 of 7 | 3.6 | 0 of 7 |
| 6 | 0.6 | 4 of 7 | 2.4 | 2 of 7 |
| 7 | 1.0 | 1 of 4 | 3.5 | 0 of 4 |

The simulated player buys what pays best. A person who spreads purchases evenly probably meets the wall earlier.

## What was tried

| Change | Result |
|---|---|
| Only a flatter price, at the same strength | The era shrinks from 6.6 to between 0.8 and 3.9 days. Upgrades are soon too weak to be worth buying, and the last days have almost none |
| Only a flatter price and weaker levels | Same length, but from the fourth day mostly 0 to 1 levels per visit |
| More doublings for parts | A little faster, still about one level or fewer per visit |
| Compounding levels at the old price and strength | Income runs away beyond the limits of the engine |
| **Compounding levels, price +30%, strength 2% or 1%** | **Same length, 2 to 6 levels per visit on the later days** |

## Decision that differs from the proposal

The proposal expected a new rule version. Instead a catalog can say for each upgrade that its levels multiply. Saves need no new format, and apps that do not know the field are kept away by the minimum build.

## Sources

- [The Math of Idle Games, Part I](https://www.gamedeveloper.com/design/the-math-of-idle-games-part-i): +7% and doublings at 25 and 50 in AdVenture Capitalist
- [Balancing Tips: How We Managed Math on Idle Idol](https://www.gamedeveloper.com/design/balancing-tips-how-we-managed-math-on-idle-idol): growth of about 10%, with passive multipliers
- [Idle Game Design Principles](https://ericguan.substack.com/p/idle-game-design-principles): +15% price for +10% compounding production

No usable source about the prices of Orbivore was found.
