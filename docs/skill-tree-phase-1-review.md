# Skill tree · Phase 1 review

**Status: approved on 24 December 2026, with all four recommendations.** This phase changes the [high-level design](high-level-design.md#eras-and-stages) only. No requirement, rule, server or app code has changed.

## What the update adds

**Steps.** Each stage from Adder on is divided into steps: three in the short stages, five in Server and Supercomputer. Every step pays **Insights**.

**Skills.** Insights buy permanent skills in four branches. A branch is learned from top to bottom, and its last skill is a choice between two.

| Architecture | Efficiency | Intelligence | Automation, while you are away |
|---|---|---|---|
| Dense layout: cores ×3 | Long burst: Overclock lasts twice as long | Faster labs: research takes 40% less time | Automatic orders: once an hour the machine buys what gives most, by your rules |
| Wide memory: memory ×3 | Hot burst: Overclock 50% stronger | Shared notes: +2% Operations for each finished research level | Overclock starts by itself every two hours |
| Power planes: power ×3 | Night mode: +50% while away | Refinement: percentage upgrades count 10% more | Self-tuning: +2% production for each design you have built |
| Better masks: parts 50% cheaper | Energy recovery: Cycles ×2 | Second lab: two projects at once | It starts Overclock every hour |
| Production ×2, **or** every doubling becomes ×2.2 | +75% while away, **or** Overclock twice as strong | Research takes half the time, **or** every project counts more | Production +50%, **or** a second effect chosen in phase 2 |

## What I measured

I played this tree with the real engine in a throwaway trial. Second lab, automation and both sides of each choice are only approximated.

| Question | Result |
|---|---|
| How long to Supercomputer for a regular player? | 6.6 days, today 6.7 |
| Longest wait for something new? | **24 hours, today 46.5** |
| Does each skill matter by 10%? | 19 of 20 do. Power planes is at 8.8% |
| Do today's 43 upgrades, designs and projects still matter by 10%? | 39 do. Cluster is at 7.6%, and Dual rail, Power grid and Rack power at 8.8% |
| Is every branch a good start? | A mix is fastest with 6.6 days. Starting with Architecture, Efficiency or Automation takes 7.4 to 7.7 days, Intelligence 9.0. The goal is at most 8.3 |

**The rule stays, so the numbers change:** the five weak ones become stronger, and Intelligence gets better. That happens in the next phases.

Three ideas from the proposal failed the measurement and were replaced:

| Idea | Problem | Now |
|---|---|---|
| Two hours more away | Made almost no difference | Cycles ×2 |
| Overclock is ready sooner | Gives nothing once Overclock lasts longer than its own two-minute wait | Moved out |
| Separate skills for buying parts, buying upgrades and setting an order | Too weak one by one | One skill, and the rules you set are part of it |

## Decisions

### 1. What happens to the goals

The tree makes a machine much faster. With today's goals Supercomputer would come after 1.5 to 2.5 days, and a week of game would be gone.

| Option | Effect | Judgment |
|---|---|---|
| **Move the later goals, and move every save with them** | The era still takes about a week. Your Operations, production, prices and Cycles all grow by the same factor as your next goal, so you stay at the same percentage | **Recommended** |
| Move the goals only | Someone five days into the game would reach Supercomputer two days later than without the update | Breaks "an update never sets a machine back" |
| Leave the goals | Everything is over in about two days | Most upgrades would hardly be used |

**Your own save gets faster in every case I tried.** A save that moves after two days reaches Supercomputer after 2.7 days instead of 6.7.

| Stage | Goal today | New goal |
|---|---|---|
| Computer | 8 quadrillion | 10 quintillion |
| Workstation | 150 quintillion | 520 sextillion |
| Server | 800 septillion | 1.4 nonillion |
| Supercomputer | 14 undecillion | 74 duodecillion |

### 2. Changing your mind about skills

**Recommended:** each new stage lets you take back all Insights once, free. Always free would mean changing skills before every absence, which is work and not a choice. Never would make a wrong choice permanent.

### 3. When automation works

**Recommended:** only while you are away, and only as long as the machine may run without you. If it also bought while the app is open, it would spend Cycles you are saving. You set what it may buy and how many Cycles it must leave.

### 4. A stricter goal for variety

**Recommended:** a regular player never waits longer than 36 hours for something new. Today's limit is 48.

## What is not certain

- **All numbers are estimates** until the real rules exist in phase 6. Strengths, prices and goals may change slightly.
- Two iPhones that are both offline can spend the same Insights on different skills. Phase 2 decides how the game brings them together.

## Next

After approval, phase 2 writes the exact rules, how a save moves, the changes to the server and the screen of the tree. The game on your iPhone does not change until phase 6.
