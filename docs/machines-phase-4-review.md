# SILICON · Machines era, phase 4 review

**Status: approved on 22 December 2026, with all three recommendations.** Phase 4 looked for requirements that could be built in two ways, and for rules that clash when combined. You also asked for standard upgrades in three sections, as in Orbivore. That is new content, so this page first shows the additions to the approved design, then the audit of everything together. No game, server or app code has changed.

There are **28 new requirements** and 22 reworded ones. The era now has 124 new requirements in total.

## The three sections

Orbivore sorts its upgrades into Gravity, Nanobes and Forces. SILICON gets **Compute, Memory and Power**. They are also the three limits of the machine, so "Power is the limit" tells you which section to open.

| Section | To buy | Opens at | One level | Levels |
|---|---|---|---|---:|
| **Compute** | Core | Start | One more core | 10,000 |
| | **Clock speed** | Register | Every core +5% | 50 |
| | **Vector units** | Workstation | +5% Operations | 50 |
| **Memory** | Memory bank | Start | One more bank | 10,000 |
| | **Bandwidth** | Register | Every bank +5% | 50 |
| | **Cache** | Computer | +5% Cycles | 50 |
| **Power** | Power supply | Adder | One more supply | 10,000 |
| | **Voltage regulators** | Adder | Every supply +5% | 50 |
| | Cooler | Processor | 15 more minutes of paid time away | 24 |
| | **Capacitors** | Processor | Overclock lasts one more minute | 60 |

The six in bold are new. +5% always means 5% of the starting value, so 50 levels make 3.5 times. Sections appear at Register, when there is something to divide. The game opens on the section that limits production, and marks sections where you can afford something.

**Capacitors change how Overclock is used.** It grows from 10 seconds to as much as 61 minutes and keeps running while you are away, within the paid time. Starting it before you leave becomes worthwhile.

## What had to change in the approved numbers

More upgrades make the game faster. With the old goals, Supercomputer would come after about two days instead of seven. I kept your multipliers and made the last two goals bigger.

| | Approved before | Now |
|---|---|---|
| Server | 1 quintillion Operations | **10 quintillion** |
| Supercomputer | 1 sextillion | **100 sextillion** |
| Low-power design | +5% power for each level | **+10%** |

| Regular player reaches | Adder | Processor | Computer | Workstation | Server | Supercomputer |
|---|---|---|---|---|---|---|
| Before | 14 min | 1.6 h | 12.5 h | 1.4 days | 3.6 days | 7.0 days |
| Now | 14 min | 1.4 h | 10.9 h | 20 h | 2.5 days | 7.1 days |

Every upgrade matters. Supercomputer comes later by this much without it: clock speed 153%, vector units 81%, bandwidth 69%, capacitors 39%, cache 37%, voltage regulators 22%. Low-power design is the weakest choice, at 10%, exactly at the limit we set. These are estimates from a model, since replaced by the simulator in `engine/balance`.

## Your decisions

| # | Question | Recommendation | Alternative |
|---|---|---|---|
| 1 | Are these the right sections and upgrades? | **Yes: ten things to buy, each with a clear effect.** Orbivore has more than 30, spread over many more stages. Later eras can add more to the same sections | Add more now. Several would do nearly the same thing |
| 2 | Should the last two goals grow? | **Yes.** The numbers get bigger and the week stays | Keep the goals and shrink the multipliers of the late stages |
| 3 | Should upgrades buy themselves, as Orbivore offers from Planet on? | **Later, as the new idea of the next era.** A regular player needs about 520 taps in the first week, and choosing what to buy is most of the game now | Add it at Server, which has no new idea of its own |

## Gaps found and closed

### Game rules

| Question the requirements left open | Answer now |
|---|---|
| Overclock can now last longer than its two-minute cooldown. What if it is started again while it runs? | It ends at the later of the two ends. Time never adds up beyond one full Overclock |
| Do capacitors bought during Overclock lengthen it? | No, they count from the next start |
| A check refused any rules whose Overclock is longer than its cooldown | It looks at the length without upgrades |
| A later balance update makes an upgrade weaker | Levels you own keep what they gave when you bought them |
| A later balance update makes cores, memory, power or coolers weaker | Publishing refuses it. These are not stored one by one, so it would slow down every machine |
| A stage must give more power supplies than you may buy | It gives them all. A stage never slows you down |
| Automatic research is saving for a project, and a stage opens one that you placed earlier | The earlier one comes first |
| A project costs exactly your highest price | It may start |

### On screen

| Question the requirements left open | Answer now |
|---|---|
| What does the progress bar show after Supercomputer? | "Every stage is reached", without a bar |
| What does Max show when you can afford nothing? | The price of one level |
| What does something show at its last level? | That it is at its highest level, without a price |
| What if a purchase gains nothing because something else is the limit? | The row says so and names the limit |
| Can the open section change by itself? | No, only when you choose. Otherwise a tap could buy the wrong thing |
| Is there automatic research before Computer? | Yes, for one project, as today |
| You reach another stage while the card of the last one is open | It joins the open card |
| Your iPad receives stages that your phone reached | No card, because the phone already showed it |
| Your iPad receives a save that the phone moved to the new rules | The iPad explains the change once too, because its numbers jump |

## Checked and unaffected

Uploads, time rules, the review of two saves, accounts, recovery, seasons and the store. Upgrades are ordinary purchases for all of them. If two phones each buy a level of the same upgrade while offline, the price of the second is wrong and the app asks which save to keep, as it does for cores today.

## Checks

- The new rules, a save with upgrades and the new purchases fit the API contract, draft 15. Today's rules still fit too.
- All 404 server and engine tests and all 132 app tests pass with the new contract.
- 124 requirements have no test yet, which is expected until phase 5.
- I did this audit myself. No independent reader took part this time, unlike in the first phase 4.

**Not proven yet:** the pace comes from a model. The long stretch from Server to Supercomputer, about four and a half days, is the first thing to look at when the simulator plays the real engine.

## Next

After approval, phase 5 writes the tests, which must fail at first. Phase 6 then builds the era.
