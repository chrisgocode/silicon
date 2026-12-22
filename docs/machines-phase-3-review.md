# SILICON · Machines era, phase 3 review

**Status: approved on 22 December 2026.** This phase turns the approved design into numbered requirements. No game, server or app code has changed, and there are no new tests yet.

Upgrades in three sections, and larger goals for Server and Supercomputer, came later: see the [phase 4 review](machines-phase-4-review.md).

## What changed

There are **96 new requirements**. **10 existing ones** now ask for more than today's code does, so they are open again. 11 others only got clearer wording.

| Module | New | Open again | Covers |
|---|---:|---:|---|
| [Economy](intent/economy/economy-specs.md) | 63 | 1 | Stages, parts, research, the research plan, moving an old save, pace |
| [Client](intent/client/client-specs.md) | 24 | 2 | Buttons, buying several levels, the plan, stage cards, the return summary |
| [Content](intent/content/content-specs.md) | 8 | 5 | Checks on new rules, and moving saves between rules |
| [Machine](intent/machine/machine-specs.md) | 1 | 2 | Two phones that reach a stage with different parts |
| **Total** | **96** | **10** | |

Today's rules keep all their requirements. A new one, `ECO-VER-002`, says that the new engine must give exactly the same results for them as the present engine.

## The requirements that matter most

| Promise | Requirement |
|---|---|
| An update never makes a machine slower | `ECO-ENTER-008` |
| Saved Cycles grow together with prices | `ECO-STAGE-003` |
| A new power limit never slows you down when it arrives | `ECO-STAGE-007` |
| The first project in the plan is really the next one | `ECO-PLAN-001` to `ECO-PLAN-003` |
| A purchase of several levels succeeds as a whole or not at all | `ECO-PART-007` |
| New stages come at the promised pace, measured with the real engine | `ECO-PACE-002` |
| Each new choice matters: without it, the last stage comes at least 10% later | `ECO-PACE-003` |
| The worked example from phase 2 comes out exactly | `ECO-PART-014` |

## Gaps I found and closed

Writing the requirements showed seven places where the design was silent or said two things. None changes a decision you made.

| Found | Now |
|---|---|
| The design named Computer as the stage that opens plans with several projects, but the rules file had no place for it | The rules file has a field for it |
| Overclock had requirements only under today's rules | It has its own for the new rules, and works as it does today |
| "Moving between new rules never changes Cycles" was wrong if later rules add a stage you have already passed | You reach that stage during the move, with its full effect |
| After the update, an old save could have shown two cards at once: the update and the stages reached | One card shows both |
| Every upgrade had to show its gain in production, which a cooler does not have | A cooler shows the extra time away |
| "Regular player" was defined only in a script | The design states it: 20 minutes at first, then seven visits of three minutes a day |
| One sentence said that Operations are raised when an old save moves | Only production and Cycles are raised |

## Consistency report

- **Coverage:** every rule in the approved design has a requirement, except small matters of appearance, such as coolers not being drawn in the circuit.
- **Contradictions:** the ones I found are listed above and fixed.
- **Hidden assumptions:** I read the existing economy, content, machine and main screen requirements again, looking for those that quietly assumed one set of rules. The ones about automatic research now say which rules they belong to.
- **Links:** no duplicate or unknown requirement numbers.
- **Tests:** all 404 server and engine tests and all 132 app tests still pass. The project's own check now reports 96 requirements without a test. That is expected until phase 5.

**Not proven yet:** the pace targets are met in the model, not yet in the real engine.

## Next

After approval, phase 4 looks for unusual situations that the requirements do not answer yet. Three are already on the list: what the progress bar shows after Supercomputer, what Max shows when you can afford nothing, and a later catalog that lowers a limit.
