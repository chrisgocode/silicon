# Networks · Phase 2 review

**Status: waits for approval.** This phase writes the exact rules, how saves move and the API shapes. No requirement, game, server or app behavior has changed.

| Design | Content |
|---|---|
| [Economy](intent/economy/economy-design.md#networks-rules) | Links, five stages, 20 designs, jobs, the Challenge, Breakthroughs, the Networking branch and how a save moves |
| [Client](intent/client/client-design.md#the-hub) | The Hub and its pages, five tabs, and the [skill board](intent/client/client-design.md#the-skill-tree) with room for six branches |
| [Content](intent/content/content-design.md#catalog-lifecycle) | Checks before the new rules can go live |
| [Machine](intent/machine/machine-design.md#divergence-and-archives) | Two phones that choose different jobs |
| [API contract](intent/access/openapi.yaml), draft 19 | Shapes for rules, saves and three new decisions |

[Pictures of the pages](ideas/networks-pages.html)

## The Networking branch

| | Skill | Effect | Cost |
|---|---|---|---:|
| 1 | More lanes | Links ×3, production +30% | 11 |
| 2 | Second job | Two jobs at once, Cycles +30% | 14 |
| 3 | Good reputation | Jobs pay twice as much | 18 |
| 4 | Automatic jobs | Starts the next job while you are away, and +30% income then | 22 |
| 5, choose one | Link bundles | Links ×4 | 26 |
| | Priority lanes | Jobs twice as fast, production +70% | 26 |

It costs 91 Insights. The era pays 103: 85 for steps and 18 for trying each of the nine kinds of jobs once.

## The skill board

Six branches in three rows. Each has its place from now to the last era, so none ever moves. The two skills of a choice now share one frame. Before Data Center II the new branch shows a lock and that name.

## What changed since phase 1

**The size of a job.** I had planned that a job counts all Operations. The trial showed that this fails: at the end of the era a machine makes a hundred times as much while you are away, so an eight-hour job was done after minutes. Now a job counts normal production, and Overclock twice. **Its time is a promise:** come back after eight hours and it is done, often sooner.

**The pay of a job** follows from what your machine earns alone, not from the rate you see while playing. That rate would be far too little.

**Designs can improve two sections at once.** With four sections, a design for only one matters by less than 10%.

## What the trial shows

I changed a copy of the engine and let the scripted player play the whole era. Every question is the mean of four slightly different calendars, because a single run can be off by a day.

| Question | Result |
|---|---|
| Does everything matter by 10%? | **Yes, all 20 designs, 7 upgrades, 2 projects and 6 skills.** The weakest is Shared grid, at 10% |
| How long is the era for a regular player? | 15.5 days |
| How many jobs? | 14 a day at first, about 35 once Automatic jobs is learned |
| Longest wait for something new | 35 hours, the limit is 36 |
| Without any jobs | More than 30% longer |
| Without a Breakthrough | 21% longer |
| Are the three Breakthroughs equal? | Within 3% of the first |
| Is the choice of skills real? | Yes. Without either it takes 23% longer. Priority lanes is 8% ahead |
| Only lab-time jobs, or only Cycle jobs? | 3 and 5% longer, so both are fine |
| Networking first instead of last? | 18% longer, the limit is 25% |
| Someone who plays four times a day for a minute | 36% longer |

**Still weak:** at the very end links make almost 90% of production, so the other three sections hardly count there. And jobs weigh a lot: a player who never does any needs much longer. Phase 5 tunes both with the real rules, and strengths may still move there.

## Your save

- Everything stays, also the research plan. Nothing is multiplied, because no old goal moves.
- If you have waited at Supercomputer, you pass what you have earned at once, with every reward.

| Waited until day | You start at | Rest of the era |
|---|---|---|
| 14 | Data Center I | 13 days |
| 30 | Data Center II | 12 days |
| 60 | Data Center IV | 9 days |
| 120 | Edge Network I | 6.5 days |

## Decisions

### 1. A job never takes longer than it says

**Recommended:** short, medium and long mean at most one, three and eight hours. The other way would be an estimate that is sometimes too short.

### 2. A running job cannot be cancelled

**Recommended:** it takes nothing from you and always ends. Cancelling would only invite trying out offers.

### 3. Automation saves every tap at once

**Recommended:** no Done key and no draft. Today the page asks for Done and even has a review for forgotten changes. With orders and jobs on one page that would only get worse.

### 4. The board with three rows

**Recommended.** Alternatively a fifth branch hangs below the four corners, and the board changes its shape again in the last era.

## Situations checked against the design

| Situation | Answer |
|---|---|
| A job runs while you reach a new stage | Its work and pay grow with your prices. Nothing is lost |
| Lab time, but no project is running | It is kept until one runs |
| All Breakthroughs are open when the app closes | The choice waits as long as you like |
| You swap a skill while two jobs run | Both finish |
| Two phones, both offline, start different jobs | They combine only if two jobs may run at once. Otherwise the save that is further along stays, as today |
| The machine rests because of heat | Jobs and the Challenge wait with it |
| You turn off automatic jobs | The running ones finish, and nothing new starts |
| You are not online on update day | You keep playing with the old rules. The Hub says After next sync |

## Checks

- A draft of the new list and a full save from the trial fit the contract. The four lists that exist still fit too.
- All 1,981 server and engine tests and all 405 app logic tests pass with the new contract.
- The trial engine is a throwaway copy outside the project. The project's engine is unchanged.

## Next

After approval, phase 3 turns the design into numbered requirements that can be tested.
