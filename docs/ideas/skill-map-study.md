# SILICON · Big skill tree study

Research and measurements behind [the big tree](../high-level-design.md#the-big-tree), 1 January 2027. The [drawing](skill-map.html) can be dragged, zoomed and tapped. Its strengths and prices are those of the trial and are not final.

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

The final trial keeps +10% to +30% for most and makes the last skill of each path three times as strong, and expensive.

| Player | Ending today | Ending with the big tree |
|---|---:|---:|
| Four visits of a minute a day | 47.5 | 35.3 |
| Seven visits of three minutes | 43.6 | 31.6 |
| Eleven visits of seven minutes | 41.3 | 29.0 |

| The regular player buys, on day 11 | Ending on day |
|---|---:|
| Nothing | 31.6 |
| 1,000 Insights | 26.8 |
| 4,000 Insights | 22.8 |
| Everything as soon as it opens | 19.9 |

A player who buys nothing learns 45 of the 74 before the ending and never waits longer than 1.9 days for a skill from day 10 on. Today that wait is 25.4 days.

**One skill alone** brought the ending between 0.4 and 17 hours closer. Strong current, which only strengthens Power, was the weakest and needs more strength. The 10% rule cannot hold for 74 skills in 20 days: ten of them would already cut the time by more than half.

**After the ending** one more skill of production ×2 brought the first three stars 15% sooner, and ×1.5 brought them 8% sooner. ×1.75 should pass the 10% rule. It was not measured on its own.

Not measured: new Insights from universes and stars, crowns with levels, more than three stars, and what the faster growth does to the room for numbers. All of it needs a new rule version first.

## What players and rules say about selling such a currency

- **Apple** forbids bought currency that expires, and demands that it be sold through its own purchase system ([guideline 3.1.1](https://developer.apple.com/app-store/review/guidelines/)).
- **The consumer authorities of the EU** want the price in real money beside the price in currency, no packs that force more than is needed, no pressure, and plain words about withdrawal. The paper is not binding, but it says how they read existing law ([summary](https://www.reedsmith.com/articles/qas-on-the-eu-consumer-protection-authorities-joint-guidance-paper/)).
- **Rankings are where players get angry.** In idle games with a list they call paid speed “[literal pay 2 win for leaderboard positions](https://steamcommunity.com/app/4671380/reviews/?browsefilter=toprated)”. Where nothing is compared, others [do not mind](https://steamcommunity.com/app/1476970/discussions/0/5590709039476764769/).
- **Speed is what players of idle games pay for**, according to [industry guides](https://is.com/?p=58444). They are written by companies that earn from it.

These are single voices and guides, not measurements of our players.

## What players say about large trees

Comments under small games on itch.io, so hints rather than proof. Players ask for [zoom](https://itch.io/post/14794733) and for the view to [stay where they left it](https://itch.io/post/15090655). One game opens [wider the further the player is](https://itch.io/post/15097418), and its author worried about people getting lost. Small text becomes [hard to read](https://itch.io/post/15248363), and a player there asked for a zoom step in the middle.

## The trial skills

New skills only. In each branch they stand in the order of their paths.

| Branch | Skill | Gives | Insights | Opens with |
|---|---|---|---:|---|
| Architecture | Fine lines | Cores +40% | 30 | Neural Network |
| Architecture | Deep shelves | Memory +40% | 50 | Neural Network |
| Architecture | Strong current | Power +60% | 120 | Orbital Computer |
| Architecture | Tall stacks | Production +45% | 400 | Orbital Computer |
| Architecture | Full crates | Production +10% | 30 | Neural Network |
| Architecture | Spare parts | Cycles +10% | 50 | Neural Network |
| Architecture | Chip city | Cycles +15% | 120 | Orbital Computer |
| Architecture | Neat rows | Production +45% | 400 | Orbital Computer |
| Architecture | Perfect chip | Production +75% for each level | 1,000 | the ending |
| Efficiency | Warm nights | While away +15% | 30 | Neural Network |
| Efficiency | Waste nothing | Cycles +10% | 50 | Neural Network |
| Efficiency | Moonlight | While away +20% | 120 | Orbital Computer |
| Efficiency | Cold stars | Cycles +45% | 400 | Orbital Computer |
| Efficiency | White heat | Overclock +15% | 30 | Neural Network |
| Efficiency | Second wind | Overclock time +10% | 50 | Neural Network |
| Efficiency | Blue flame | Overclock +20% | 120 | Orbital Computer |
| Efficiency | Long fuse | Overclock time +30% | 400 | Orbital Computer |
| Efficiency | Free energy | Production +75% for each level | 1,000 | the ending |
| Intelligence | Open questions | Operations +15% | 30 | Neural Network |
| Intelligence | Big library | Cycles +10% | 50 | Neural Network |
| Intelligence | New physics | Operations +20% | 120 | Orbital Computer |
| Intelligence | Old masters | Production +45% | 400 | Orbital Computer |
| Intelligence | Late lab | Research speed +50% | 30 | Neural Network |
| Intelligence | Good teachers | Production +10% | 50 | Neural Network |
| Intelligence | Fast answers | Research speed +50% | 120 | Orbital Computer |
| Intelligence | Theory of all | Production +45% | 400 | Orbital Computer |
| Intelligence | Deep thought | Production +75% for each level | 1,000 | the ending |
| Automation | Own rhythm | Production +10% | 30 | Neural Network |
| Automation | Clean handover | Cycles +10% | 50 | Neural Network |
| Automation | Silent work | While away +20% | 120 | Orbital Computer |
| Automation | Perpetual motion | Production +45% | 400 | Orbital Computer |
| Automation | Quick repairs | Production +10% | 30 | Neural Network |
| Automation | Smart spending | Cycles +10% | 50 | Neural Network |
| Automation | Swarm mind | Production +15% | 120 | Orbital Computer |
| Automation | No supervisor | Cycles +45% | 400 | Orbital Computer |
| Automation | Self-made | Production +75% for each level | 1,000 | the ending |
| Networking | Wide streets | Links +60% | 30 | Neural Network |
| Networking | Regulars | Job pay +15% | 50 | Neural Network |
| Networking | World cable | Links +80% | 120 | Orbital Computer |
| Networking | Famous name | Job pay +60% | 400 | Orbital Computer |
| Networking | Short ways | Production +10% | 30 | Neural Network |
| Networking | Express jobs | Job speed +15% | 50 | Neural Network |
| Networking | One net | Production +15% | 120 | Orbital Computer |
| Networking | Instant jobs | Job speed +60% | 400 | Orbital Computer |
| Networking | Everywhere | Production +75% for each level | 1,000 | the ending |
| Companions | Good company | Companions +10% | 30 | Artificial Intelligence |
| Companions | Shared lunch | Companions +10% | 40 | Artificial Intelligence |
| Companions | Team spirit | Production +10% | 50 | Artificial Intelligence |
| Companions | Hobby | Their own jobs +15% | 40 | Artificial Intelligence |
| Companions | Solo show | Their own jobs +20% | 50 | Artificial Intelligence |
| Companions | Old friends | Companions +15% | 70 | Artificial Intelligence |
| Companions | Inside jokes | Production +15% | 90 | Artificial Intelligence |
| Companions | One heart | Companions +20% | 120 | Artificial Intelligence |
| Companions | Family | Production +60% | 300 | Artificial Intelligence |
| Companions | Bright ideas | Cycles +10% | 70 | Artificial Intelligence |
| Companions | Night talks | While away +20% | 90 | Artificial Intelligence |
| Companions | Trust | Cycles +15% | 120 | Artificial Intelligence |
| Companions | Home | Cycles +60% | 300 | Artificial Intelligence |
| Companions | Best friends | Production +75% for each level | 1,000 | the ending |
| Outposts | Supply line | Outposts +5% | 90 | Lunar Grid |
| Outposts | Better rockets | Outposts +5% | 110 | Lunar Grid |
| Outposts | Warm base | Production +15% | 140 | Lunar Grid |
| Outposts | Radio | Cycles +15% | 110 | Lunar Grid |
| Outposts | Star charts | Operations +20% | 140 | Lunar Grid |
| Outposts | Greenhouse | Production +15% | 180 | Lunar Grid |
| Outposts | Second home | Outposts +10% | 220 | Lunar Grid |
| Outposts | Free trade | Cycles +20% | 260 | Lunar Grid |
| Outposts | New Earth | Production +60% | 600 | Lunar Grid |
| Outposts | Beacons | Production +15% | 180 | Lunar Grid |
| Outposts | Deep probes | Operations +20% | 220 | Lunar Grid |
| Outposts | Ring gate | Cycles +20% | 260 | Lunar Grid |
| Outposts | Far shore | Production +60% | 600 | Lunar Grid |
| Outposts | New home | Production +75% for each level | 1,000 | the ending |
| Singularity | Inner worlds | Production +20% | 200 | Galactic Intelligence |
| Singularity | Fast dust | Operations +30% | 300 | Galactic Intelligence |
| Singularity | Full sky | Production +25% | 500 | Galactic Intelligence |
| Singularity | First light | Cycles +90% | 900 | Galactic Intelligence |
| Singularity | Kind laws | Cycles +20% | 200 | Galactic Intelligence |
| Singularity | More time | While away +30% | 300 | Galactic Intelligence |
| Singularity | Twin stars | Production +25% | 500 | Galactic Intelligence |
| Singularity | Last question | Operations +90% | 900 | Galactic Intelligence |
| Singularity | All worlds | Production +75% for each level | 1,000 | the ending |
