# SILICON · Big skill tree study

Research and measurements behind [the big tree](../high-level-design.md#the-big-tree), 1 January 2027. The [drawing](skill-map.html) can be dragged, zoomed and tapped. Its strengths and prices are trial values and not final. The first version had 118 skills. [Four audits](#what-the-audits-found) led to the present one with 90.

## What Orbivore does

Read from version 1.1.3 on this machine. Only numbers and behavior were studied. Nothing of its pictures, texts or code is used.

| | Orbivore |
|---|---|
| Size | 79 skills in 8 directions around the core. Each direction splits into two paths |
| Price | 1 to 2,000 Echoes for 71 skills, 7,593 together. The last skill of each direction costs 45,000 to 225,000, and those eight cost 1,015,000 together |
| Strength | Small at first (+30%), then ×2 and ×3. About half of the skills change what happens in play, the others raise a number |
| Beyond the tree | Perks with levels, two of them without an end, and six grand projects of five steps for 45,000 to 225,000 each |
| Movement | Drag, pinch up to 1.5 times, and keys for −, + and the whole tree. Names vanish when it is small |
| Buying | A second tap confirms |

**It does not sell the currency of its tree.** Skills cost Echoes, which come from play. What it sells are Singularities, 200 for $9.99 up to 2,600 for $99.99, and they buy weapons, the “Anomalies”. Money reaches the tree only through a store boost that multiplies Echoes by 1.5 or 2. Selling Insights therefore goes a step further than Orbivore, because one currency does both jobs.

## What is missing in our tree today

The balance simulator played the whole game under infinite.3, with seven visits a day.

- **No skill can be learned between day 9.9 and day 35.3.** The steps of those weeks pay 1 Insight each, which is enough for the pairs and outposts only.
- **Nothing is left after day 40.4.** All steps and jobs together pay 397 Insights. The tree, the pairs and the outposts cost 359.
- So a player who bought Insights today could hardly spend them.

## How strong a new skill may be

The trial added 74 skills to infinite.3, moved no goal and played with the real engine. It let the steps from Neural Network on pay 5,400 Insights more.

| Production of a typical new skill | Regular player reaches the ending on day | With every skill at once |
|---|---:|---:|
| Today, without them | 43.6 | |
| +100% to +200% | 15.6 | 12.7 |
| +20% to +40% | 25.7 | 18.5 |
| +10% to +25% | 31.7 | 23.3 |

**Small numbers do a lot here.** More production buys more parts, which produce more again. Doublings as in Orbivore would shrink the last 32 days to 4.

The list of 90 therefore gives most skills a small bonus or a behavior of its own, and keeps the large ones for the far ends.

| Player | Ending today | Ending with 90 skills |
|---|---:|---:|
| Four visits of a minute a day | 47.5 | 30.1 |
| Seven visits of three minutes | 43.6 | 26.9 |
| Eleven visits of seven minutes | 41.3 | 24.6 |

| The regular player buys, on day 11 | Ending on day |
|---|---:|
| Nothing | 26.9 |
| 1,000 Insights | 24.0 |
| 4,000 Insights, more than the 46 need before the ending | 22.8 |

**These numbers are rough.** 32 of the 46 new skills need rules that the engine does not have yet. The trial used the nearest bonus it knows, and it bought the cheapest skill first without following the lines.

A player who buys nothing learns 39 of the 46 before the ending and never waits longer than 1.7 days for a skill from day 10 on. Today that wait is 25.4 days.

**One skill alone** brings little when many others are there. 26 of the 46 brought the ending less than 3 hours closer. One of them, Afterglow, brought nothing, because Overclock hardly ever ends by then. Bright sparks replaced it and brings 16 hours. The first proposal asked each skill for 3 hours, and that bar does not hold. The 10% rule cannot hold either: ten such skills would already cut the time by more than half.

**After the ending** one more skill of production ×2 brought the first three stars 15% sooner, and ×1.5 brought them 8% sooner. ×1.75 should pass the 10% rule. It was not measured on its own.

**Stars would come too fast.** With these skills the second and third star took 2.3 and 1.6 days. The infinite era promises 5 to 8. Its ladder of amounts has to be set again.

The trial could not measure new Insights from universes and stars, crowns with many levels or more than three stars. [The finished rules](#what-the-finished-rules-show) did.

## What the finished rules show

Everything above is the trial. These numbers come from the real rules tree.1, played by the simulator.

| | |
|---|---|
| The ending, for a regular player who buys nothing | Day 26 to 27 on five calendars, 44 before |
| Skills for it | 46 new ones cost 16,240 Insights, and about 37 are learned by the ending |
| Each later star | 5.6 to 6.6 days up to the thirtieth, 4.3 to 8.4 up to the sixtieth. Light and keen players 5.5 to 6.6 up to the fifteenth |
| One level of a crown | The next star comes 10 to 18% sooner |
| The branches | Without one of Architecture, Efficiency, Automation, Networking, Companions or Outposts the ending comes at least half a day later. Without Intelligence the tenth star comes eight days later, without Singularity eleven |
| The order of learning | At most 5% between the best and the worst branch to begin with |

| Bought on day 11 | Ending on day | Thirty stars full on day |
|---|---:|---:|
| Nothing | 26.6 | 203 |
| 1,000 Insights | 23.9 | 196 |
| 10,000 Insights | 20.3 | 153 |

**The first prices were too low.** With them the player had every new skill before the ending, reached it on day 24 and had nothing to save for. The far skills cost twice as much now.

## What players and rules say about selling such a currency

- **Apple** forbids bought currency that expires, and demands that it be sold through its own purchase system ([guideline 3.1.1](https://developer.apple.com/app-store/review/guidelines/)).
- **The consumer authorities of the EU** want the price in real money beside the price in currency, no packs that force more than is needed, no pressure, and plain words about withdrawal. The paper is not binding, but it says how they read existing law ([summary](https://www.reedsmith.com/articles/qas-on-the-eu-consumer-protection-authorities-joint-guidance-paper/)).
- **Rankings are where players get angry.** In idle games with a list they call paid speed “[literal pay 2 win for leaderboard positions](https://steamcommunity.com/app/4671380/reviews/?browsefilter=toprated)”. Where nothing is compared, others [do not mind](https://steamcommunity.com/app/1476970/discussions/0/5590709039476764769/).
- **Speed is what players of idle games pay for**, according to [industry guides](https://is.com/?p=58444). They are written by companies that earn from it.

These are single voices and guides, not measurements of our players.

## What players say about large trees

Comments under small games on itch.io, so hints rather than proof. Players ask for [zoom](https://itch.io/post/14794733) and for the view to [stay where they left it](https://itch.io/post/15090655). One game opens [wider the further the player is](https://itch.io/post/15097418), and its author worried about people getting lost. Small text becomes [hard to read](https://itch.io/post/15248363), and a player there asked for a zoom step in the middle.

## What the audits found

The first version was hard to read on a phone. Four audits looked at it, each at one side.

| Side | What was wrong | What changed |
|---|---|---|
| Look | Half of the squares had less than 3 points between them, 14 overlapped. 118 skills shared 59 pictures, and in the whole view the pictures vanished | Four shapes for four kinds of skill, 90 different pictures that stay visible, and a state never shown by color alone |
| Room | Only 344 of 498 points of height were used | A circuit of straight and diagonal lines. Centers stand at least 37 points apart, and no lines cross |
| Skills | 35 of the 74 new skills only raised Production or Cycles | 46 new ones, 32 of them with a behavior of their own |
| Use | Half of what could be bought was out of view, the keys covered four skills, and after learning the key vanished | The whole tree is there when it opens, no key lies on it, and after learning comes **Next** |

On a phone 360 points wide the tree is shown at nine tenths of its size. On the smallest one, 375 by 667, it is about seven tenths.

## The 46 new skills and the 8 crowns

A dot marks a dead end: it is not needed for the crown. The last column tells which ones need a new rule.

| Branch | Skill | Gives | Insights | Opens with | New rule |
|---|---|---|---:|---|---|
| Architecture | Full crates | Buy one part, get one free | 50 | Neural Network I | yes |
| Architecture | Head start | Every upgrade gets one free level | 300 | Orbital Computer I | yes |
| Architecture | Tall stacks · | Production +75% | 800 | Orbital Computer I |  |
| Architecture | Opening party | A doubled part pays two hours of Cycles | 40 | Neural Network I | yes |
| Architecture | Round numbers | Every doubling of a part counts 2% more | 300 | Orbital Computer I |  |
| Architecture | Perfect chip | Production +75% for each level | 1,000 | the ending | yes |
| Efficiency | Slow burn | Overclock gets up to 30% stronger | 50 | Neural Network I | yes |
| Efficiency | Bright sparks | Overclock +0.2% per research level | 240 | Orbital Computer I |  |
| Efficiency | Triple time · | Overclock ×3 for jobs and universes | 800 | Orbital Computer I | yes |
| Efficiency | First hour | The first hour away pays half more | 30 | Neural Network I | yes |
| Efficiency | Cold air | Each cooler adds 2% while away | 300 | Orbital Computer I |  |
| Efficiency | Free energy | Overclock ×3 for each level | 1,000 | the ending | yes |
| Intelligence | Great answers | Operations +10% per Grand Challenge | 40 | Neural Network I | yes |
| Intelligence | New physics | Operations ×2 | 600 | Orbital Computer I |  |
| Intelligence | Two steps further · | Every project gets two more levels | 900 | Orbital Computer I | yes |
| Intelligence | Busy minds | Each running project adds 5% Operations | 30 | Neural Network I |  |
| Intelligence | Third lab | Three projects at once, all 25% faster | 400 | Orbital Computer I |  |
| Intelligence | Deep thought | Operations ×3 for each level | 1,000 | the ending | yes |
| Automation | Warm welcome | Overclock +15%, starts when you return | 40 | Neural Network I | yes |
| Automation | Smart spending | Orders bring 50% more parts | 300 | Orbital Computer I | yes |
| Automation | Perpetual motion · | Cycles +75% | 800 | Orbital Computer I |  |
| Automation | Shopping list | One key buys for you. Cycles +10% | 30 | Neural Network I | yes |
| Automation | Quick errands | Orders every half hour. While away +15% | 240 | Orbital Computer I |  |
| Automation | Self-made | While away ×3 for each level | 1,000 | the ending | yes |
| Networking | Stamp card | Every fifth job pays double | 30 | Neural Network I | yes |
| Networking | Third job | Three jobs at once | 400 | Orbital Computer I |  |
| Networking | Hand-picked · | Jobs that you choose pay double | 240 | Orbital Computer I | yes |
| Networking | Regulars | Every 50 jobs done add 1% speed | 40 | Neural Network I | yes |
| Networking | Express jobs | Jobs are done 50% faster | 800 | Orbital Computer I |  |
| Networking | Everywhere | Jobs pay ×3 for each level | 1,000 | the ending | yes |
| Companions | Good company | Companions +15% | 30 | Artificial Intelligence I |  |
| Companions | Shared lunch | Each job also trains who is furthest behind | 50 | Artificial Intelligence III | yes |
| Companions | Duet | Chorus does two jobs at once | 80 | Superintelligence I | yes |
| Companions | Both ways | Each pair also does its other thing, half | 60 | General Intelligence I | yes |
| Companions | Quick learners | Companions learn faster, level up now | 100 | Autonomous Factory III | yes |
| Companions | Family · | Companions +25% | 600 | Planetary Computer I |  |
| Companions | Your pick | Pick who goes. Jobs teach 50% more | 70 | Superintelligence III | yes |
| Companions | Old friends · | Every 4 companion levels add 1% speed | 240 | Planetary Network I | yes |
| Companions | Best friends | Companions +25% for each level | 1,000 | the ending | yes |
| Outposts | Better rockets | Every outpost climbs one stage at once | 90 | Lunar Grid I | yes |
| Outposts | Tailwind | Outposts climb a quarter faster | 240 | Lunar Grid III | yes |
| Outposts | Sunny side | Outposts climb ×3 during Overclock | 360 | Dyson Swarm I | yes |
| Outposts | Care packages | Outpost stages send 2 hours of Cycles | 240 | Lunar Grid II | yes |
| Outposts | Home team | Companions at home lead too, at a fifth | 520 | Interstellar Network I | yes |
| Outposts | Growth rings · | Every full layer adds 5% speed | 1,000 | Galactic Intelligence I | yes |
| Outposts | Star charts | Each outpost adds 10% Operations | 360 | Matrioshka Brain I | yes |
| Outposts | Free trade · | Cycles and job pay +45% | 900 | Interstellar Network III |  |
| Outposts | New home | Cycles ×3 for each level | 1,000 | the ending | yes |
| Singularity | Early dawn | Every universe starts one fifth done | 400 | Galactic Intelligence II | yes |
| Singularity | Young worlds | A growing universe already gives its laws | 600 | Black Hole Computer I | yes |
| Singularity | Three worlds · | Three universes at once | 1,200 | Universe Engine III | yes |
| Singularity | Full sky | Every complete universe adds 5% speed | 400 | Galactic Intelligence II | yes |
| Singularity | Third law | Universes also raise your weakest law | 900 | Reality Simulator I | yes |
| Singularity | All worlds | All six laws +25% for each level | 1,000 | the ending | yes |
