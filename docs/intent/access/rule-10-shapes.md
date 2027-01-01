# API shapes for rule 10

What the [contract](openapi.yaml) gains for the [Big tree rules](../economy/economy-design.md#big-tree-rules). It stays a page of its own until the server supports rule 10, because the server checks every upload against the contract itself. Added there today, the new words would also pass in lists of older rules.

| Shape | New field | Content |
|---|---|---|
| NetworksCatalog | earlierInsights | A list with what each step paid under rule 9, in order. Required |
| SkillBranch | needs | For each place the list of places that it needs, counted from 1, at most two. The first list is empty. Required, in place of `after` |
| Skill | from | The step that opens it, such as `orbitalComputer.1`. Absent if it opens with its branch |
| Skill | levelBps | Above 10,000: it has levels without an end, and each costs this many basis points of the one before. Absent if it is learned once |
| SkillEffect | raises | The [new words](../economy/economy-design.md#new-words), and boosted and companions |
| SkillGrowth | with | coolers, running, challenges, tasks, mateLevels, posts, layers, universes |
| UniverseRules | insights | `each` for a finished universe and `full` for a full star. Required |
| NetworksState | paidInsights | `steps` and `universes`, what both have paid so far. Required |
| LearnedSkill | level | The level of a skill that has levels, and absent for every other one. `cost` holds everything that was paid |
| RunningOverclock | since | The tick from which it has run without a break. Required |
| RunningTask | chosen | True if the player started or queued it, otherwise absent |
| Action | placeOrder | A decision without further fields. What it bought stands in the effects |

A skill may cost more than 1,000,000 Insights in all, so `cost` and `quotedInsights` rise to the largest whole number that every other count has.

**Older rules take none of this.** The server refuses each new field and word in a list, save or decision of rule 9 or earlier, as illegalAction like today. That check comes with the contract change, in the same step.
