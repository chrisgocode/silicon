# Skill tree · Phase 2 review

**Status: approved on 24 December 2026, with all three recommendations.** This phase writes the detailed design and the API shapes. No requirement, game, server or app code has changed.

| Design | Content |
|---|---|
| [Economy](intent/economy/economy-design.md#skills-rules) | Steps, Insights, every skill with its cost, two labs, automation, and goals that move |
| [Client](intent/client/client-design.md#the-skill-tree) | The screen of the tree, rearranging skills, and what the return summary says |
| [Content](intent/content/content-design.md#catalog-lifecycle) | Checks before new rules can go live |
| [Machine](intent/machine/machine-design.md#divergence-and-archives) | Two phones that learn different skills |
| [API contract](intent/access/openapi.yaml), draft 18 | New shapes for rules, saves and three new decisions beside the present ones |

## The tree

| | Architecture | Efficiency | Intelligence | Automation, while away | Cost |
|---|---|---|---|---|---:|
| 1 | Dense layout: cores ×3 | Long burst: Overclock lasts 75% longer | Faster labs: research takes half the time | Automatic orders once an hour, and +25% while away | 2 |
| 2 | Wide memory: memory ×3 | Hot burst: Overclock 50% stronger | Shared notes: +1.5% Operations for each finished research level | Overclock starts by itself every two hours | 3 |
| 3 | Power planes: power ×3 | Night mode: +50% while away | Refinement: percentage upgrades count 10% more | Self-tuning: +2% production for each design built | 3 |
| 4 | Better masks: parts at half price | Energy recovery: Cycles ×2 | Second lab: two projects at once | Overclock starts by itself every hour | 4 |
| 5, choose one | Production ×2, **or** every doubling counts ×2.2 | Twice as much while away, **or** Overclock twice as strong | Research in half the time again, **or** finished projects count 25% more | Production +50%, **or** +5% for each skill learned | 4 |

The whole tree costs 64 Insights. You have earned 42 when you reach Supercomputer and 58 after its last step.

```text
╭──────────────────────────────────╮
│  Skills              7 Insights  │
│  Next: Server III, 4 Insights    │
│                                  │
│  Architecture 2/5 · Efficiency 1/5
│  Intelligence 1/5 · Automation 1/5
│                                  │
│  ● Dense layout         learned  │
│  │ Cores ×3                      │
│  ● Wide memory          learned  │
│  │ Memory ×3                     │
│  ○ Power planes      3 Insights  │
│  │ Power ×3, +4.1B a second      │
│  ○ Better masks  needs the above │
│  │ Parts at half price           │
│  ◇ Choose one                    │
│      Twin machine                │
│      Perfect scaling             │
│                                  │
│  Rearrange skills                │
╰──────────────────────────────────╯
```

## What the trial with the real engine shows

| Question | Result |
|---|---|
| Does every choice matter by 10%? | **Yes, all 20 skills and all 43 upgrades, designs and projects.** The weakest are Power planes and Energy recovery at 11.2% |
| Supercomputer for a regular player | 6.7 days, as today |
| Longest wait for something new | 25 hours, today 46.5 |
| Is any branch a bad start? | No. Whichever branch comes first, it takes 16 to 21% longer than the best mix |
| Does an existing save lose time? | No. It gets faster at each of the eight moments I tried |
| Is each "choose one" a real choice? | Yes. Either side beats having none by at least 10% |

Second lab and the second side of three choices are approximated. The real rules decide in phase 6.

## Numbers that changed since phase 1

- The new goals are lower than I first said: Computer 640 quadrillion, Workstation 42 sextillion and Server 160 octillion. Supercomputer is higher, at 140 duodecillion. **Your save moves with them, so its percentage stays the same.**
- Cluster, Rack power and Memory pool become ×4 instead of ×3. If you own them, you get the stronger version.
- Automatic orders alone were too weak at 7%, so they also bring 25% more income while away.
- Overclock lasts 75% longer instead of twice as long, and the skills of Intelligence and Automation are stronger. That made the four branches equally good starts.

## Decisions

### 1. What the machine orders by itself

**Recommended:** once an hour it buys open designs, then cheap upgrades, then parts in equal shares. You can switch off each of the three and set a reserve from 0 to 75%. The rule fits in one sentence, so you can predict it. A smarter rule that searches for the best purchase would gain only a few percent and would be hard to explain.

### 2. Learning takes one tap, rearranging one confirmation

**Recommended:** a tap learns a skill at once, and only "choose one" asks first. Rearranging shows the machine before and after, and nothing changes until you confirm. Every new stage brings one chance to rearrange, and unused chances do not add up.

### 3. Two devices

**Recommended: accept a rare question.** If you play on two devices while both are offline, the game asks more often which save to keep, because the same hour cannot be time away and time played at once, and automatic orders depend on it. A device that you only left alone never causes a question.

## Situations checked against the design

| Situation | Answer |
|---|---|
| Only one research project is left | Both labs work on it, one level each |
| You own no coolers yet, so the machine runs only two hours without you | Overclock starts by itself after one hour, not at the end, so it always helps |
| You rearrange while two projects run and give up Second lab | Both finish |
| Skills get better or cheaper in a later list | Your skills get better, and the difference in Insights is yours |
| Goals move again in a later update | Your save moves with them in the same way |
| An order while the research plan is saving for a project | The order does not wait. The reserve protects your Cycles |
| A phone still on the very first rules | Moves through all changes in one step |

## Checks

- A draft list was read directly from the tables in the design. It fits the contract and equals the numbers of the trial.
- All 1,161 server and engine tests and all app tests pass with the new contract.

## Next

After approval, phase 3 turns the design into numbered requirements that can be tested.
