# Companions in other games · Study

**Research for the [Awakening era](../high-level-design.md#the-awakening-era), 30 December 2026.** It was written before the design. Its proposals and its first names (Nova, Oracle, Swarm, Muse) are not the present version, the [phase 1 review](../awakening-phase-1-review.md) is.


## Recommendation

1. **Every companion you have found always works. A place only makes it stronger.** Nobody sits on a bench and does nothing.
2. **Find each one by the work it stands for,** behind a silhouette with a visible goal. Frost appears through cooling, Oracle through research.
3. **They learn by themselves from the work the machine already does.** A few levels bring something new. No feeding, no training button.
4. **Changing the team is rare and free.** No effect may reward a swap just before buying, leaving or Overclock.
5. **Few pairs, shown as a line between two faces with the gain on it.** No positions, no order.

## What I found

"Lesson" is my judgment. The other columns come from the source.

| Game | Mechanic | Lesson for us | Source |
|---|---|---|---|
| Melvor Idle | Skill pets drop by chance while you train that skill. All owned pets work at once | Keep the skill link and "all work". Drop the chance: one player called the rate "insane" | [Wiki](https://wiki.melvoridle.com/w/Pet) (a), [players](https://steamcommunity.com/app/1267910/discussions/0/598519309481842201) |
| Antimatter Dimensions | Inside Ra, four earlier characters return. Each feeds on a different resource, and level 8 of one opens the next. Set levels bring new abilities | Best model for us: no chance, own work, thresholds. Its weakness: they feed only inside a special mode | [Game text](https://github.com/IvarK/AntimatterDimensionsSourceCode/blob/master/src/core/secret-formula/h2p.js), [data](https://github.com/IvarK/AntimatterDimensionsSourceCode/blob/master/src/core/secret-formula/celestials/ra.js) |
| Cookie Clicker | Three spirit slots of different strength. Swaps refill in 1, 4 and 16 hours. The dragon has two auras, and a change costs a top building | Mixed effects confuse: one player found the spirits "kinda useless". Others swap for a moment and back | [Pantheon](https://cookieclicker.wiki.gg/wiki/Pantheon), [dragon](https://cookieclicker.wiki.gg/wiki/Krumblor), players [1](https://steamcommunity.com/app/1454400/discussions/0/2961669453615771338), [2](https://steamcommunity.com/app/1454400/discussions/0/3821911405394653655) |
| Kittens Game | One leader with one trait, such as cheaper science or better crafting | A discount in a free slot invites a swap before each purchase. **Atlas has this problem** | [Code](https://github.com/nuclear-unicorn/kittensgame/blob/master/js/village.js) |
| NGU Idle | Active beards level by themselves, and only they keep levels at a reset. Most extra slots come from the shop | Learning without taps is good. Learning only in a slot makes the rest fall behind | [Guide](https://sayolove.github.io/ngu-guide/en/mechanics/beards) |
| Clicker Heroes | Choose one of four random ancients. A new offer costs more each time | Choosing is good. Paying to escape a bad offer is not | [Developer blog](https://clickerheroes.com/blog/?p=926) |
| Idle Champions | Bonuses depend on who stands where | A puzzle for fans. Someone who had not played yet called it "solvable", and players point to guides | [Players](https://steamcommunity.com/app/627690/discussions/0/1692669912385345109) |
| AFK Arena | Heroes in the crystal take the level of your fifth strongest | Levels that follow the team end catch-up training. Leave its chance draws | [Guide](https://theriagames.com/guide/afk-arena-resonating-crystal-guide/) |
| Unnamed Space Idle | Saved sets for a complex ship | Saved sets can become a second problem: "very confusing", "unintuitive" | [Players](https://steamcommunity.com/app/2471100/discussions/0/521962560888548697) |
| Familiar Findings | Combine creatures. Unknown results show a silhouette, and a book keeps what you tried | A silhouette creates curiosity without text. Leave its random summon | [Review](https://ladiesgamers.com/familiar-findings-review/) |
| Realm Grinder | A faction grows stronger while away. One player closes the game for 60 seconds again and again. Another disputes that it is worth it | An away bonus can become a trick. Ours must not | [Players](https://steamcommunity.com/app/610080/discussions/0/6504942507062450677/) |

**From designers**

- Anthony Pecorella (Kongregate) listed choosing "a subset of heroes/properties to have active at a time" among the innovations of 2015. Positions add complexity, he wrote. He also asked "Why punish offline play?", because well-designed games without such limits "have great retention anyway". [Slides 72 to 93](https://www.slideshare.net/slideshow/idle-chatter-gdc-2016-59734260/59734260)
- Rimmy Spanjer (AdVenture Capitalist): showing when something opens made more players push towards it. Opening everything at once spoils it. [Interview](https://globalgamesforum.com/features/idle-game-design-lessons-from-developing-adventure-capitalist)
- The maker of Kittens Game calls the first sight of something "looming and big" "pure gold". [CHI PLAY 2019 paper](https://par.nsf.gov/servlets/purl/10174274)
- Mark Rosewater (Magic): use what people already know. "Oh, I get it. It flies." [Article](https://magic.wizards.com/en/news/making-magic/twenty-years-twenty-lessons-part-1-2016-05-30)

## Your six questions, in short

1. **Finding:** a visible outline and a reachable goal, then something that changes at once.
2. **Growth:** fun when a level brings a new ability. A chore when visits speed it up: a Trimps player describes "a frankly stressful level of micromanagement" [as the game got faster](https://bluelander.bearblog.dev/the-trimps-experiment/).
3. **Slots:** enjoyable as a lasting direction. Hated, I judge, when the best team differs for each action.
4. **Pairs:** cold and heat need no explanation. Echo with Swarm does.
5. **Character:** one color, one shape, one habit, and a line at a few fixed moments. Ra needs only "Te... re... sa..." and "I think I remember." ([text](https://github.com/IvarK/AntimatterDimensionsSourceCode/blob/master/src/core/secret-formula/celestials/quotes/ra.js)). Neko Atsume's English names fit a cat's [looks and personality](https://soranews24.com/2015/11/13/smartphone-smash-neko-atsume-heads-west-we-talk-to-the-localization-team-behind-it%E3%80%90interview%E3%80%91/).
6. **No punishment:** permanent finds, levels that never fall, learning that continues while away.

## Do

- Show the next one or two silhouettes with their goal and progress.
- Say each effect in one line with a number.
- Let a new companion start near the level of the others.
- Give every companion at least one pair. Atlas and Void have none in the vision.
- Let them speak in the existing machine log. The design already saves the word "I" for this era (high-level-design.md, "The machine speaks").

## Don't

- No mixed effects ("more of this, less of that").
- No swap cooldown, swap price, saved sets or positions.
- No learning only in a place.
- No hunger, mood, loyalty, copies or rarity.

## Three patterns I would shortlist

**A. Own work (recommended).** Each companion appears at a published amount of its own work and learns from the same work. Places strengthen. At one level the player chooses between two lasting abilities.
*Weaknesses:* Learning itself holds no decision, so places and the ability must carry it. Someone who rarely uses Overclock would wait for Pulse, so each goal needs a second way. Players who are ahead could find several on update day.

**B. One of three signals.** The player sees three silhouettes with their work and picks who wakes next. The others come back. The chosen one learns faster until the next choice.
*Weaknesses:* The third "one of three" beside jobs and Breakthroughs. The player chooses before knowing them, and a best order will be found.

**C. A chain.** Each companion wakes the next at a set level, and stages mark the big moments.
*Weaknesses:* The same for everyone, and least like finding. One slow link delays all later ones. It is the easiest to balance, so it is the safe fallback.

## What clashes with the brief

- **Limited places against "never nothing".** An unplaced companion would give nothing. Recommendation 1 solves this, but the 10% rule must then be measured on finding, placing and the ability separately. I have not simulated anything.
- **Frost.** Heat only limits time away (high-level-design.md, "Heat explains the limit"). Someone who visits often would gain nothing. Twelve hours alone was rejected as a purchase for this reason. Frost needs a second effect.
- **Pulse** has the same problem for anyone who rarely uses Overclock.
- **Nova + Frost** only saves heat, so it would do nothing during a visit.
- **Muse** and Oracle + Muse are built on chance in the vision (section 8). Muse needs a new task.

## Open questions

1. When may the team change? I suggest at each step and whenever a companion is found, with unused changes kept. This also stops swaps around a purchase.
2. How many places at the end? With all nine placed, the choice is gone.
3. Do players who are ahead meet all earned companions at once, or one per visit? The design says no reward is held back.

## Limits of this research

- (a) Read only as a search excerpt. The page refused access.
- Not opened: the Fandom wikis (Clicker Heroes, Idle Champions, Egg Inc.) and Reddit. I found no usable source on Egg Inc. or Your Chronicle and left them out.
- Player quotes are single voices, not surveys. I found no study of which training stays fun after three weeks. That answer is my judgment.
