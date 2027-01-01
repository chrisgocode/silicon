# Perks · Phase 1 review

**Status: approved on 1 January 2027, with the remaining phases in one go and one review at the end.** Below is the proposal as it was. One thing became simpler: perks need no new rule version, so a save keeps its format. This phase changes the [high-level design](high-level-design.md#perks) only. No requirement, rule, server or app code has changed. The [drawing](ideas/perks.html) can be tapped, and the [study](ideas/perks-study.md) has the measurements.

## The idea

**Ten perks beside the tree, one for each part of the game. They have levels, start at 4 Insights and are bought with one tap.** The tree keeps the big decisions. Perks are for the small change in between.

| Perk | Each level | First price | Levels | Opens with |
|---|---|---:|---:|---|
| Operations | +20% | 4 | no end | Neural Network |
| Cycles | +10% | 4 | no end | Neural Network |
| Parts | +10% output | 5 | 10 | Neural Network |
| Overclock | +10% | 5 | 10 | Neural Network |
| Away | +10% | 5 | 15 | Neural Network |
| Research | Every project counts 2% more | 5 | 15 | Neural Network |
| Jobs | +10% pay | 5 | 15 | Neural Network |
| Companions | +10% | 10 | 10 | Artificial Intelligence |
| Outposts | Climb 10% faster | 20 | 10 | Lunar Grid |
| Universes | Laws +10% | 30 | 10 | Galactic Intelligence |

Each level costs about 35% more than the last. Strengths and prices are trial values.

## Three findings

1. **Perks from day 1 would slow the game down.** Neural Network would come a day and a half later, because the few early Insights are missing in the tree. So perks begin there, on day 11.
2. **Without a limit, buyers would harm themselves.** With 10,000 bought Insights the ending came later than with 1,000, because the last levels swallowed what the strong skills need. **So each stage opens two more levels of every perk.** After the ending there is no limit.
3. **Three first ideas were useless and are out.** A longer Overclock and free parts gave nothing, and faster projects made the game slower. Each of the ten now helps on its own.

## The pace

| Regular player | Ending today | With perks |
|---|---:|---:|
| Nothing bought | day 26 | **day 20** |
| 1,000 Insights bought on day 11 | day 24 | **day 17** |
| 10,000 Insights bought on day 11 | day 20 | **day 15** |

The first eleven days stay exactly as they are. Before the ending there are 86 small purchases more, and the longest wait for something to buy with Insights falls from 26 to 12 hours. Who always buys perks first ends half a day later, but still long before today.

## The page

- **Two keys at the top of Skills: Tree and Perks.** A number shows how many perks can be bought.
- **All ten fit on one page,** in the cards that you know from Build.
- **Each card shows now and next,** such as +61% › +77%, and the price.
- **Nothing is hidden.** A perk that is not open yet names its stage, and so does one whose next level is not.

## Decisions

1. **Perks begin with Neural Network?** Recommended: yes.
2. **Two more levels for each stage?** Recommended: yes.
3. **The ending six days sooner, on day 20 instead of 26?** Recommended: yes. If that is too much, smaller steps bring it back to about day 22.
4. **The remaining phases in one go, with one review at the end, as for the tree?** Recommended: yes. A wrong idea would be seen later.

## Not known yet

- **Stars after the ending** would take about 3 days instead of 6. Their amounts have to be set again, as for the tree, so that one takes 5 to 8 days.
- **Players with few or many visits** have not been played yet.
- **The smallest iPhone** has room for about eight of the ten cards at full size. They need a flatter form there.

## After the approval

Phase 2 settles the rules and the page in detail. Perks are a new rule version, so your save moves once more, and the move is one-way. The big tree, pull request 14, should be merged first.
