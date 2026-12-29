# Networks · Phase 2 review

**Status: approved on 29 December 2026, with all four recommendations.** This phase writes the exact rules, how saves move and the API shapes. No requirement, game, server or app behavior has changed.

| Design | Content |
|---|---|
| [Economy](intent/economy/economy-design.md#networks-rules) | Links, five stages, 20 designs, jobs, the Challenge, Breakthroughs, the Networking branch and how a save moves |
| [Client](intent/client/client-design.md#the-hub) | The Hub and its pages, five tabs, and the [skill board](intent/client/client-design.md#the-skill-tree) that grows as a tree |
| [Content](intent/content/content-design.md#catalog-lifecycle) | Checks before the new rules can go live |
| [Machine](intent/machine/machine-design.md#divergence-and-archives) | Two phones that choose different jobs |
| [API contract](intent/access/openapi.yaml), draft 19 | Shapes for rules, saves and three new decisions |

[Pictures of the pages](ideas/networks-pages.html)

## The skill tree

The first proposal, a board with three rows, was rejected: it hid which skill opens what. Now the skills grow out of the processor as a real tree.

- **Every line runs from a skill to one that it opens.** It never means anything else.
- **Every branch splits after its first skill.** One path has two more skills, the other leads to the choice of two. Both can be learned, in any order. Until now all five skills stood in a row.
- A tap on a skill further out lights the way to it, and the card says what a skill opens.
- Six directions: the four corners you know, Networking up, the last era down. Nothing ever moves.

| Branch | First | One path | The other path |
|---|---|---|---|
| Architecture | Dense layout | Wide memory, Power planes | Better masks, then the choice |
| Efficiency | Long burst | Hot burst, Energy recovery | Night mode, then the choice |
| Intelligence | Faster labs | Shared notes, Refinement | Second lab, then the choice |
| Automation | Automatic orders | Automatic Overclock, Faster rhythm | Self-tuning, then the choice |
| Networking | More lanes | Second job, Good reputation | Automatic jobs, then the choice |

Skills, effects and costs of the first four stay as they are. No save changes, because every skill already stood behind the one that opens it now.

## The Networking branch

| Opened by | Skill | Effect | Cost |
|---|---|---|---:|
| Data Center II | More lanes | Links ×3, production +30% | 11 |
| More lanes | Second job | Two jobs at once, Cycles +30% | 14 |
| Second job | Good reputation | Jobs pay twice as much | 18 |
| More lanes | Automatic jobs | Starts the next job while you are away, and +30% income then | 22 |
| Automatic jobs, choose one | Link bundles | Links ×4, production +50% | 26 |
| | Priority lanes | Jobs twice as fast, production +70% | 26 |

It costs 91 Insights. The era pays 103: 85 for steps and 18 for trying each of the nine kinds of jobs once.

## What changed since phase 1

**The size of a job.** I had planned that a job counts all Operations. The trial showed that this fails: at the end of the era a machine makes a hundred times as much while you are away, so an eight-hour job was done after minutes. Now a job counts normal production, and Overclock twice. **Its time is a promise:** come back after eight hours and it is done, often sooner.

**The pay of a job** follows from what your machine earns alone, not from the rate you see while playing. That rate would be far too little.

**Designs can improve two sections at once.** With four sections, a design for only one matters by less than 10%.

## What the trial shows

I changed a copy of the engine and let the scripted player play the whole era. Every question is the mean of four slightly different calendars, because a single run can be off by a day.

| Question | Result |
|---|---|
| Does everything matter by 10%? | **Yes, all 20 designs, 7 upgrades, 2 projects and 6 skills.** The weakest are Shared grid and Volunteer computing, at 11% |
| How long is the era for a regular player? | 15.3 days |
| How many jobs? | 14 a day at first, about 35 once Automatic jobs is learned |
| Longest wait for something new | 27 hours, the limit is 36 |
| Without any jobs | More than twice as long |
| Without a Breakthrough | 21% longer |
| Are the three Breakthroughs equal? | Within 4% of the first |
| Is the choice of skills real? | Yes. Without either it takes 33% longer, and the two are within 1% of each other |
| Only lab-time jobs, or only Cycle jobs? | 1 and 6% longer, so both are fine |
| Networking first instead of last? | 12 to 24% longer, depending on the path. The limit is 25% |
| The first four branches in another order? | Between 7% faster and 15% slower up to Supercomputer V |
| Someone who plays four times a day for a minute | 41% longer |

**Changed after measuring again:** the last step moved to 2 × 10^98 and Deep layers gives a little more. With the freer tree the last stage had become so short that this design fell below 10%.

**Still weak:** at the very end links make almost 90% of production, so the other three sections hardly count there. And jobs weigh too much: a player who never does any needs more than twice as long. The first trial ended too early to show that. Phase 5 tunes both with the real rules, and strengths may still move there.

## Your save

- Everything stays, also the research plan. Nothing is multiplied, because no old goal moves.
- If you have waited at Supercomputer, you pass what you have earned at once, with every reward.

| Waited until day | You start at | Rest of the era |
|---|---|---|
| 14 | Data Center I | 13 days |
| 30 | Data Center II | 11 days |
| 60 | Data Center IV | 9 days |
| 120 | Edge Network I | 6 days |

## Decisions

### 1. A job never takes longer than it says

**Recommended:** short, medium and long mean at most one, three and eight hours. The other way would be an estimate that is sometimes too short.

### 2. A running job cannot be cancelled

**Recommended:** it takes nothing from you and always ends. Cancelling would only invite trying out offers.

### 3. Automation saves every tap at once

**Recommended:** no Done key and no draft. Today the page asks for Done and even has a review for forgotten changes. With orders and jobs on one page that would only get worse.

### 4. Branches that really split

**Recommended.** Your next skill becomes a choice of direction, and the tree looks like one because it is one. The alternative keeps the row of four and only draws it better. Then each branch still forks only at its end.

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

**Later correction:** the trial had a mistake that let some lab-time jobs pay 80 times too much. The corrected numbers stand in the [phase 3 review](networks-phase-3-review.md).

## Next

After approval, phase 3 turns the design into numbered requirements that can be tested.
