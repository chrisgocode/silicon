# The full game · Proposal

**Status: order approved on 24 December 2026. The skill tree is live on staging since 26 December 2026.** The living machine is built and in [phase 6](living-machine-phase-6-review.md). The whole app will always be dark. Each update still goes through all six phases. The document sorts the ideas from [the vision document](ideas/full-game-vision.md) into what to take, what to change and what to leave out, and puts them in an order. All effects and durations are first drafts. The design phases set the real numbers.

## In short

1. **Next update: Insights and the skill tree**, for the game as it is today.
2. Then the machine on the screen becomes alive.
3. Then one new era per update, each with one big new idea.
4. The end is simulated universes, which never run out.

## The road to stage 30

Today's nine stages keep their names and places, so no save is set back. 21 new ones follow.

| Era | Stages | The big new idea | Goal for a regular player |
|---|---|---|---|
| **1 · Circuits** (live) | Transistor, Logic Gate, Register | Parts and designs | Minutes |
| **2 · Machines** (live) | Adder, Processor, Computer, Workstation, Server, Supercomputer | Power, heat, research plans | 1 week |
| **3 · Networks** | Data Center, Edge Network, Compute Grid, Quantum Computer, Neural Network | A fourth section, Network, and **workloads** | 2 weeks more |
| **4 · Awakening** | Artificial Intelligence, General Intelligence, Superintelligence, Autonomous Factory, Planetary Network, Planetary Computer | **AI companions** | About 12 days more |
| **5 · Expansion** | Orbital Computer, Lunar Grid, Dyson Swarm, Matrioshka Brain, Interstellar Network | **Outposts** that grow by themselves | About 12 days more |
| **6 · Infinite** | Galactic Intelligence, Black Hole Computer, Reality Simulator, Universe Engine, Digital Singularity | **Simulated universes** | No end |

From the Networks era on, every era has a **Grand Challenge**.

## The next update: Insights and the skill tree

**This was the first draft.** Measuring it changed the steps and several skills. The [phase 1 review](skill-tree-phase-1-review.md) has the present version.

**How you get Insights.** Each stage is split into three steps, for example Server I, II and III. Every step gives Insights, and later ones give more. A save that is already further receives all Insights it has earned at once.

**This also shortens the long wait before Supercomputer.** Today a regular player finds nothing new for the last 46.5 hours. Steps II and III fall into that time, and each one gives something to choose.

**How the tree works.** Skills are permanent. You cannot afford all of them at first, so two players can have different machines. Where you choose one of two, each new stage lets you swap your choice once, free. There is no reset of the game.

| Architecture | Efficiency | Intelligence | Automation |
|---|---|---|---|
| Dense layout: cores ×2 | Long burst: Overclock lasts twice as long | Faster labs: research takes 30% less time | Auto-Overclock |
| Wide memory: memory ×2 | Hot burst: Overclock 50% stronger | Shared notes: each finished research level adds 1% Operations | Buys parts by itself |
| Power planes: power ×2 | Night mode: +30% while away | Refinement: percentage upgrades count 10% more | Buys upgrades by itself |
| Better masks: parts 40% cheaper | Quick restart: Overclock is ready sooner | **Second lab: two projects at once** | Your own order, and a reserve it never spends |
| *Choose one:* Production ×2, **or** milestones ×2.5 instead of ×2 | *Choose one:* made for short visits, **or** made for long absences | *Choose one:* faster short projects, **or** stronger long ones | It also works while you are away |

Networking joins the tree with era 3 and Singularity with era 6, so the tree has the six branches of the vision.

**The 10% rule applies to every skill.** It is measured by leaving out the skill and not spending its Insights elsewhere.

## Later updates

### The living machine

The picture is the weakest part of the app compared with the vision. This update changes only the app, not the rules.

- Every part you buy can be seen. Cores and memory grow, and the pulses follow the real production.
- Overclock lights up the whole machine, and coolers show as blue channels.
- **At each new stage the picture zooms out**, and the old machine becomes a small piece of the new one. The first draft did this only at a new era.
- **Short messages from the machine**, from "Awaiting instructions" to "I have discovered evidence of a computational layer above my own".

### Era 3: Networks and workloads

**This was the first draft.** The [phase 1 review](networks-phase-1-review.md) has the present version, in which workloads are called jobs.

A workload is a job for your machine, such as predicting the weather. You choose one of three. It runs next to production, also while you are away, and pays Insights, Cycles or research time. **It cannot fail and takes nothing from your income.** A stronger machine finishes it sooner.

### Era 4: AI companions

**This was the first draft.** The [phase 1 review](awakening-phase-1-review.md) has the present version, without places and with four other names.

Nova, Frost, Echo, Atlas, Oracle, Pulse, Swarm, Muse and Void. You start with one place and get more later. They learn by training, and certain pairs strengthen each other. **Every one of them is found by playing**, never by chance and never for money.

### Era 5: Expansion

The [phase 1 review](expansion-phase-1-review.md) has the present version.

### Grand Challenges and Breakthroughs

Late in an era the machine works on one great task, such as The First Thought. What you do speeds it up. If you leave, it waits for you and loses nothing. The reward is a **Breakthrough: choose one of three** that change how your machine works, such as photonic processors or three-dimensional circuits.

### Era 6: simulated universes

**This was the first draft.** The [phase 1 review](infinite-phase-1-review.md) has the present version, with six laws instead of six kinds, without a share of the machine and without Consciousness.

- You start a universe and choose its kind: Genesis, Inferno, Hyperion, Eden, Terminus or Paradox. Each gives another reward.
- You set the speed of time and how much of your machine it may use.
- Its civilization develops, also while you are away, and pays **Consciousness**, which buys the last branch of the tree.
- A civilization that is far enough builds its own computer and its own universe. Each layer pays less than the one above. The app and the server calculate each universe as one summary, so more layers do not make the game slow.
- When a universe is complete, you can start another with different laws. This is the part that never ends.

## Changed on purpose

| Idea | What I propose instead | Why |
|---|---|---|
| The weakest of processing, memory, bandwidth and power limits production | Every part keeps adding. The app may say which purchase gives most for its price | You decided that no purchase may ever give nothing |
| Heat slows the machine from 70 °C | Heat keeps its present role: it limits how long the machine runs without you | A slower machine would punish you for buying |
| 25% income while away at first, for two hours | Stays at 100% for two to eight hours. Later eras extend it, up to 24 hours | A lower rate would set back every player |
| Rare discoveries by chance | Breakthroughs you choose | Nobody has to be lucky. Two devices also always agree |
| Five currencies | Operations, Cycles and Insights. Consciousness was dropped in the design of era 6. Breakthroughs are a choice, not a currency | Each new one arrives when the others are familiar |
| Loyalty of AI companions | Left out | It would punish a break from the game |
| TypeScript, PixiJS and Capacitor | The native app stays | It is built and works. The shared engine could also run on Android or Steam later |

## Already in the game

The gain shown before you buy, Overclock, research while away, a research plan, the report when you return, cloud saves, the needs of every next design, and a simulator that checks the balance.

## Order and size

| # | Update | Size compared with "more upgrades" |
|---|---|---|
| 1 | Insights, steps and the skill tree | About the same |
| 2 | The living machine and its messages | Smaller, app only |
| 3 | Networks, workloads and the first Grand Challenge | Larger |
| 4 | Awakening and AI companions | Larger |
| 5 | Expansion | About the same |
| 6 | Infinite and simulated universes | The largest |

Each update goes through the same six phases as before. None of them needs a new paid service. More players would still raise the cost of the server, as today.

## Decisions

1. **Which update comes first?** Recommended: the skill tree. It works with the game you have now and shortens the last wait. The living machine could go first if the look matters more to you.
2. **Should the skill tree work without a reset of the game?** Recommended: yes. Many idle games make you start over for permanent bonuses. The vision does not, and a restart would clash with "an update never sets a machine back".
3. **Should the app become dark with neon colors, as in the vision?** Recommended: decide this with pictures of both versions at the start of update 2.
