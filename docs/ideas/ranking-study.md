# SILICON · Ranking study

Research and measurements behind [the ranking](../high-level-design.md#the-ranking-shows-what-the-server-has-confirmed), 31 December 2026. The [pictures](ranking.html) use sample names and numbers. **What was decided afterwards:** one list with everybody on it by default, guests included, and no comparison by start. The tables stay as the reason why such a comparison can be added later.

## The question

A ranked leaderboard by the Operations of a player: is it fair, can it be faked, and what does it cost with many players?

## What the server already knows

Every synced save is replayed by the server with its own engine, decision by decision, and its time is bounded by the server's clock ([Machine](../intent/machine/machine-design.md)). After each confirmation the player object reports the new position to D1. The Operations are in that confirmed state. So the ranking needs no message from the app that carries a score, and no new trust in it.

## Who is ahead, and why

The balance simulator played whole campaigns under infinite.3. The table shows the zeros of the Operations, so 100 means 10^100.

| Day | Light, 4 visits of 1 min | Regular, 7 of 3 min | Keen, 11 of 7 min | How many days later the regular one could start and still draw level with the light one |
|---|---|---|---|---|
| 7 | 65 | 70 | 69 | 1.1 |
| 14 | 101 | 113 | 114 | 1.6 |
| 20 | 133 | 144 | 149 | 2.2 |
| 30 | 198 | 214 | not measured | 2.7 |

A fourth scripted player fell further behind: 189 on day 30, or 3.7 days. Operations gain about seven zeros a day. **A list of everyone therefore sorts players mostly by the day they began.** Nobody who joins a month later ever sees the top move closer. Compared with players of the same age, the same number shows how well somebody plays.

These are scripted players on one calendar, not real ones. Real players will differ more from each other.

## Can it be faked?

| Attempt | Result |
|---|---|
| Send a false score | Impossible. The app sends none |
| Edit the save or the balance | The replay refuses it |
| Set the clock forward | The server counts only its own time |
| Pretend to be present day and night | Slower. A scripted player who was never away needed 20 days to Data Center, a keen one 5, because skills reward time away |
| Buy perfectly with a program | Possible, and nothing in the rules stops it. How much it gains is not measured |
| Reinstall long after the first download, then claim the time in between | Possible today for solo play. Closed for the ranking: at most three days before the server first saw the player |
| Many entries for one person | Possible, because guests are listed too. Each entry needs a save that was really played, and nothing can be won |

What remains is worth a place, not a prize. Players of other idle games describe boards [full of cheaters for years](https://steamcommunity.com/app/346900/discussions/0/598523446215869516). The usual cause is a board that believes the app.

## What others found

- **Small groups work.** Duolingo's former head of product reports [17% more learning time](https://www.lennysnewsletter.com/p/how-duolingo-reignited-user-growth) after weekly boards of similar users came in, and three times as many very active ones. He names two reasons that apply here: strangers of a similar level beat friends who have stopped, and the board asked for no extra tasks. It is one company's own account, not a controlled study that we can check.
- **The evidence on low places is mixed.** One [experiment](https://doi.org/10.1108/INTR-12-2021-0897) found that low places kept people working properly while high ones made them complacent. It also cites earlier work in which low places discouraged. So show the next reachable player, not only the distance to the top.

## Finding a place among many players

Measured with SQLite, the database inside D1, on the development machine. D1 itself will be slower by its network time.

| Players | Count everyone ahead | Nearest mark, then count | One pass that sets the marks |
|---|---|---|---|
| 1,000 | 0.04 ms | 0.002 ms | 2 ms |
| 10,000 | 0.35 ms | 0.002 ms | 8 ms |
| 100,000 | 3.7 ms | 0.006 ms | 78 ms |
| 1,000,000 | 48 ms | 0.04 ms | 0.8 s |

D1 [works on one query at a time](https://developers.cloudflare.com/d1/platform/limits/) and [charges for rows](https://developers.cloudflare.com/d1/platform/pricing/): $0.001 for a million read and $1 for a million written, after 25 billion and 50 million a month.

| Way, with 100,000 players who look three times a day | Rows a month | Beyond what is included |
|---|---|---|
| Count everyone ahead at each look | 450 billion read | about $425 |
| Store a place for everyone every five minutes | 864 million written | about $814 |
| **Marks every five minutes** | about 2 billion read | $0 |

These are calculations from the prices, not bills. The rest of the game shares the included amounts.

**Writing the score** adds two rows to each confirmed upload, which writes about 26 without it. A test holds it there.

## Other ways that were considered

| Way | Why not |
|---|---|
| **Game Center** | Free, with friends and names. But its scores are [64-bit whole numbers](https://developer.apple.com/help/app-store-connect/reference/leaderboards/), which end near 9 × 10^18, a total that most scripted players pass on the first day and all of them by the second. A shortened score would have to stand in. It can still be added later for friends |
| **One Durable Object that holds the whole list** | Quick, but [about 1,000 requests a second](https://developers.cloudflare.com/durable-objects/platform/limits/) is its limit, and it would be a second copy of the scores to keep right |
| **A Redis service** | Finds places very quickly. One more supplier, bill and point of failure for something that D1 does well enough |
| **Leagues with a new board each week** | The strongest candidate for later. It needs enough active players to fill groups and a fair weekly score |
| **Boards by the month of the start** | One month is 200 zeros wide, so the first of the month always wins |
| **Names that players type** | Apple then asks for a [filter, reports, blocking and quick answers](https://developer.apple.com/app-store/review/guidelines/#user-generated-content). That is daily work for one person |

## Where it ends

The design should hold to several hundred thousand players. Before a million the pass over the list takes most of a second, and D1 waits meanwhile. Then the list moves to a database of its own, or the pass to a read replica. Neither changes the app.
