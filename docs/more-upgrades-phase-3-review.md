# More upgrades · Phase 3 review

**Status: approved on 23 December 2026.** This phase turns the approved design into numbered requirements. No game, server or app code has changed, and there are no new tests yet.

## What changed

There are **91 new requirements**. **1 existing one** now asks for more than today's code does, so it is open again. 6 others only got clearer wording.

| Module | New | Open again | Covers |
|---|---:|---:|---|
| [Economy](intent/economy/economy-specs.md) | 55 | 0 | Bonuses, prices, designs, Overclock, moving a save, pace |
| [Client](intent/client/client-specs.md) | 19 | 0 | The Designs section, doubling bars, Next, income while away |
| [Content](intent/content/content-specs.md) | 15 | 1 | Checks on a new list before it goes live, and what a later list may change |
| [Machine](intent/machine/machine-specs.md) | 2 | 0 | Two phones that buy designs while offline |
| **Total** | **91** | **1** | |

The present rules keep their requirements and tests. `ECO-VER-007` says that the new engine must give exactly the same results for them.

## The requirements that matter most

| Promise | Requirement |
|---|---|
| Every purchase and every finished project visibly adds something | `ECO-GAIN-011`, `ECO-GAIN-012` |
| Every single upgrade, design and project matters by at least 10% | `ECO-PACE-004` |
| At least ten different things to buy each day, never more than two days without a new one | `ECO-PACE-005` |
| No bonus makes another one weaker | `ECO-GAIN-004` |
| A stronger upgrade also helps those who already own it, a weaker one takes nothing away | `ECO-MOVE-005` |
| An update never makes a machine slower | `ECO-MOVE-009` |
| A list that would set players back cannot go live | `CAT-PUB-023` to `CAT-PUB-026` |
| New upgrades show up in the app under their own name | `CLI-UI-066` |
| The worked example from phase 2 comes out exactly | `ECO-GAIN-013` |

## Gaps I found and closed

Writing the requirements showed eight places where the design was silent or unclear. None changes a decision you made.

| Found | Now |
|---|---|
| Income while away would also have applied in a season | Seasons never use it |
| A save does not show that the list changed, so the engine could not tell when to raise bonuses | It checks at the start of every calculation. If nothing changed, nothing happens |
| The design did not say what happens to a strong Overclock when it is started again | It keeps the stronger value |
| "Multiply the remaining research time by the new factor" would have counted earlier discounts twice | Only the new discount counts |
| The design said that every price rises exactly with a stage. With discounts, parts are rounded | Parts never rise by more than the stage's factor |
| Supercomputer needs 1.2 × 10^37 Operations, but the app has no unit names beyond 10^33 | It has a unit for every step up to 10^66 |
| The card after the update did not mention that the next goal can be further away | It names the next stage and its new goal |
| After a later change to the list, the app would have listed every changed price | It names what is new and what became stronger |

## Consistency report

- **Coverage:** I compared the approved design with the requirements section by section. The rules that carry over from the present game are cited by number instead of being written twice.
- **Contradictions:** the ones I found are listed above and fixed.
- **Hidden assumptions:** I read every existing requirement that names the present rules, and checked that each has a counterpart for the new ones or carries over.
- **Links:** no duplicate or unknown requirement numbers.
- **Tests:** all 681 server and engine tests pass. I did not run the app tests again, because neither the app nor the contract changed. The project's own check reports 91 requirements without a test. That is expected until phase 5.

**Not proven yet:** the pace and the 10% rule for the new list. They hold in the estimate. The real engine decides in phase 6, and numbers may change slightly for that.

## Next

After approval, phase 4 looks for unusual situations that the requirements do not answer yet. Three are already on the list: a later list that lowers a limit below what someone owns, Next when the doubling is not affordable, and a design that opens while the app is closed.
