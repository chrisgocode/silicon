# More upgrades · Phase 2 review

**Status: approved on 23 December 2026, with all four recommendations.** This phase writes the detailed design and the API shapes. No requirement, game, server or app code has changed.

| Design | Content |
|---|---|
| [Economy](intent/economy/economy-design.md#designs-rules) | Exact rules, prices and numbers, what a save keeps, and how it moves over |
| [Client](intent/client/client-design.md#the-machine-on-screen) | The Designs section, milestones, and buying up to the next doubling |
| [Content](intent/content/content-design.md#catalog-lifecycle) | Checks before new rules can go live, and what a later list may change |
| [Machine](intent/machine/machine-design.md#divergence-and-archives) | Two phones that buy the same or different things |
| [API contract](intent/access/openapi.yaml), draft 16 | New shapes for rules and saves beside the present ones |

## Built for a list that changes

You said that the list will be tweaked soon. So the engine knows 14 kinds of effect, such as "multiplies cores" or "lowers part prices", and the list combines them.

| Change | Needs |
|---|---|
| Another strength, price or opening | New rules from the server |
| A new upgrade or design with a known effect | New rules from the server. Its name comes with them, and the app describes the effect itself |
| A new kind of effect | A new app |

**Changing a number never hurts a save.** If an upgrade gets stronger, those who own it get the stronger version. If it gets weaker, they keep the old one.

## Numbers that changed since phase 1

The exact rules, and an imaginary player who also saves for the next doubling, led to simpler numbers:

- Prices of upgrades **double** with each level, instead of 2.2 times.
- Designs for one part multiply it by **3**, instead of 4.
- Mesh and Fabric need **all three parts**. When they needed only cores, everything that improves cores looked far more important than the rest.
- Power supplies cost as much as memory, a quarter less than now.
- Supercomputer needs **12 undecillion** Operations, instead of 30.

Every single choice still delays Supercomputer by at least 10%. The weakest are Coolers and Cluster at 11.9%. A regular player needs 6.6 days.

## Decisions

### 1. The next goal moves further away for a save that is already far

Production rises at once when a save moves over, but the goals rise too.

| Time played before the move | Production | Supercomputer without the move | With it |
|---|---|---|---|
| 9 hours | × 2.5 | 6.4 days | 6.9 days |
| 1 day | × 10 | 6.4 days | 7.0 days |
| 3 days | × 27 | 6.4 days | 7.8 days |
| 5 days | × 56 | 6.4 days | 8.9 days |

**Recommended: accept it.** Nothing owned or reached is lost, and today only your own test save is affected. The alternative, keeping the old goals for old saves, needs two sets of goals forever.

### 2. Being away can earn more than having the app open

Sleep mode, Night shift, Standby power and Cooling theory raise income while away. With all of them a closed app earns about nine times as much as an open one without Overclock.

**Recommended: accept it.** During a visit Overclock makes up for most of it, and a phone locks itself soon anyway. The screen shows both rates. The alternative is to drop these four and lose a whole kind of upgrade.

### 3. Buying up to the next doubling

**Recommended:** a fifth amount, **Next**, beside 1, 10, 100 and Max. It buys what is missing until the part doubles.

### 4. Names come from the server

**Recommended.** Otherwise every new upgrade needs an app update. They are in English, like the app.

## Situations checked against the design

| Situation | Answer |
|---|---|
| A design opens, but its effect is not usable yet | Every design helps at once. Scheduler also shortens the running project, and research never runs out, because Distributed computing has no last level |
| More levels owned than the new list allows | They stay. The stronger effect counts up to the new last level |
| Overclock is running when something improves it | It gets longer or stronger at once |
| Discounts add up | They multiply, so nothing becomes free |
| Buying a million parts at once | Costs the server no more work than buying ten |
| Both phones buy the same design offline | The app asks which save to keep, because it was paid for twice |
| A phone still on the very first rules | Moves through both changes in one step |

## Checks

- A draft catalog was read directly from the tables in the design. It fits the contract, and the numbers above come from it.
- All 681 server and engine tests and all 176 app tests pass with the new contract.

**Not proven yet:** the pace. It is still an estimate, and single results move by a few points when a goal changes, because visits come in fixed steps. The real engine decides before release, and numbers may change slightly for that.

## Next

After approval, phase 3 turns the design into numbered requirements that can be tested.
