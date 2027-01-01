# The big skill tree · Phase 2 review

**Status: waiting for your approval.** This phase writes the exact rules, the screen and the API shapes. No requirement, game, server or app behavior has changed. Only the server's and the app tests' generated copies of the API description follow the new draft.

| Design | Content |
|---|---|
| [Economy](intent/economy/economy-design.md#big-tree-rules) | All 54 new skills with their numbers, how each works, crowns, Insights, stars and how a save moves |
| [Client](intent/client/client-design.md#the-big-tree) | The board, its states, the card, moving, VoiceOver, and [what each skill adds on other pages](intent/client/client-design.md#what-the-new-skills-add-elsewhere) |
| [Content](intent/content/content-design.md#catalog-lifecycle) | Checks before the new rules can go live |
| [Machine](intent/machine/machine-design.md#jobs-never-split-a-save) | Two devices that learn, order or get gifts at the same time |
| [API contract](intent/access/openapi.yaml), draft 26 | Shapes for rules, saves and one new decision |
| [Drawing](ideas/skill-map.html) | The tree, now with Bright sparks |

## What was settled

- **No skill gives nothing.** Each acts at the moment it is learned. Opening party pays one party at once, Care packages sends one, Quick learners lifts every companion by a level.
- **Third lab stands after Second lab, and Third job after Second job.** Each skill waits for what it builds on.
- **The crown asks for both ways of its branch, never for the dead ends.** Either side of an old choice will do.
- **Crowns cost 1,000, 1,250, 1,560, 1,950 Insights and so on.** Each level multiplies what is there.
- **Insights for passed steps are paid at the move.** A machine after the ending gets about 5,400, and 40 for each universe and 600 for each full star.
- **Your skills and choices stay.** The free swap of a choice stays too.
- **Two phones never fight over gifts.** A gift or an order by hand is worked out again when two saves are joined. The same skill learned on both is asked about, as today.

## One skill changed

**Afterglow is out, Bright sparks is in.** Afterglow should have kept half of Overclock while none runs. By the time it opens, Overclock runs nearly all day, so it brought nothing in the trial. Bright sparks costs the same, makes Overclock 0.2% stronger for each research level, and brings the ending 16 hours closer.

## The pace, measured again

| Regular player | The ending comes on day |
|---|---:|
| Today | 44 |
| With the tree, nothing bought | about 27 |
| 1,000 Insights bought on day 11 | about 24 |
| 4,000 Insights bought on day 11 | about 23 |

Players with few visits come from day 48 to about 30, those with many from 41 to about 25. Still rough: 32 of the 46 skills use stand-ins until their rules exist.

## Decisions

1. **Bright sparks in place of Afterglow?** Recommended: yes.
2. **Later stars need more Operations, so that one takes 5 to 8 days again?** Recommended: yes. Otherwise the new skills would fill a star in two days. The first star and everything before the ending stay as they are, and a universe that runs keeps its amount.
3. **The rest in one go, with one review at the end, as for the last eras?** Recommended: yes. That covers requirements, their check, tests and code. You would then test a finished version. The risk is that a wrong idea is seen later.

## Not known yet

- **The final strength of the crowns.** In the trial, most levels brought the next star 7 to 9% sooner, and the rule asks for 10%. They will be raised by measurement.
- **Whether each group of new skills matters by half a day.** That is the new bar and needs the real rules.
- **How smooth dragging is on a real iPhone.**
- **The 31 pictures.** They will be drawn with the app.
