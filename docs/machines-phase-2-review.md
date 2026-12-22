# SILICON · Machines era, phase 2 review

**Status: approved on 22 December 2026.** This phase writes the detailed design and the API shapes. There are no new requirements, and no game, server or app code has changed.

Upgrades in three sections, and larger goals for Server and Supercomputer, came later: see the [phase 4 review](machines-phase-4-review.md).

## What changed

| Design | Content |
|---|---|
| [Economy](intent/economy/economy-design.md#machines-rules) | Exact rules and numbers: stages, four parts, research, the research plan, and how an existing save enters the era |
| [Client](intent/client/client-design.md#the-machine-on-screen) | The main screen, buying several levels, the research plan, and the card for a new stage |
| [Content](intent/content/content-design.md#releasing-new-rules) | Checks on the new rules, the release order, and what happens to saves |
| [Machine](intent/machine/machine-design.md#divergence-and-archives) | Two phones that play across a stage |
| [API contract](intent/access/openapi.yaml), draft 14 | New shapes for rules, saves and actions beside the present ones |

## The rules in short

**Reaching a stage.** Production is multiplied by the stage's number. Prices, saved Cycles and the research plan's highest price are multiplied by a smaller number: 8 at Register, 200 at Server and 80 at the others.

| Part | Price of the next level at the start | One level adds | Highest level |
|---|---|---|---|
| Core | 40 × level² | 8 Operations per second | 10,000 |
| Memory | 30 × level² | room for 12 | 10,000 |
| Power supply | 40 × level² | power for 8 | 10,000 |
| Cooler | 20,000 × new level² | 15 more minutes of paid time away | 24, or eight hours |

| Research | Opens at | One level adds | Levels | Time for level n |
|---|---|---|---|---|
| Parallelism | Logic Gate | +5% production | 10 | 3 min × n |
| Low-power design | Computer | +5% from every power supply | 20 | 10 min × n |
| Pipelining | Workstation | +5% production | 20 | 20 min × n |

**Example.** A save has 30 cores, 20 memory banks and 999,000 Operations. It makes 240 a second. After the update it makes 2,400 a second, because it had already reached Register. One second later it reaches Adder, receives 30 power supplies and makes 240,000 a second. Its next core took 150 seconds to earn before the update and takes 96 now.

## Decisions

| # | Question | Recommendation | Alternative |
|---|---|---|---|
| 1 | What does the plan do when the first project is too expensive right now? | **Wait and save for it.** The order on screen is the order that happens | Start a cheaper project further down. Research never pauses, but the order becomes hard to predict |
| 2 | Are parts shown before they open? | **No.** Power, Cooler and the amount control appear with their stage. The next stage is always named | Show them locked, as a preview |
| 3 | What happens to a phone that never connects? | **It keeps playing on today's rules** and moves the first time it connects. New installations get the new rules at once, also offline | Move saves on the phone itself. Two phones of one player could then disagree about when the move happened |
| 4 | When are the new rules released? | **Server first, then the app.** For the short time between, an old app plays on but asks for an update to sync | App first. New saves could not sync until the server follows |

## Good to know

- **Two phones.** If both are used offline while the machine reaches a new stage, prices can differ between them. The app then asks which save to keep. Nothing is lost. This adds one more reason for a question that the app can already ask today.
- **Automatic research switches off once** when a save moves, because prices change. The app says so. This is an existing rule.
- **Comparing an old save with a new one.** The old one looks far smaller, because it has not received the multipliers. The app says that it will be raised when it moves.
- **Seasons and purchases** are not affected.

## Checks

- The new rules, a new save and the new actions fit the API contract, and today's rules still fit too.
- All 404 server and engine tests and all 132 app tests pass with the new contract.
- The example was calculated separately with exact whole numbers.

**Questions I tried against the design:** several stages at once, a stage during research, Overclock or an absence, a plan whose highest price would fall behind at a stage, saving up just before a stage, buying more levels than are left, a rollback, a save from a backup, and an old phone returning after the move. Each has an answer in the designs.

**Not proven yet:** the pace comes from a model. A simulator that plays the real engine replaces it before release.

## Next

After approval, phase 3 turns the design into numbered requirements that can be tested.
