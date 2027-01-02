# Perks · Review

**Status: approved on 1 January 2027, merged and live on staging.** TestFlight build 30000053 has it. The [idea](perks-phase-1-review.md) was approved on 1 January 2027. Rules, requirements, tests and code were done in one go, as agreed.

![From left: the key Perks above the tree, the page when it opens, after two purchases, and late in the game](images/perks.png)

## What you get

1. **A second page in Skills.** From Neural Network on there are two keys, Tree and Perks. A number shows how many perks you can buy now.
2. **Ten perks with levels,** one for each part of the game. One tap buys a level. The card shows what you have and what comes next, such as +44% › +73%.
3. **Something small to buy, almost always.** Prices start at 4 Insights and rise by about 35% for each level.
4. **Two more levels with each stage.** A card that is not open yet names the stage that opens it. After the ending there is no such limit, and Operations and Cycles never end.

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
| Universes | Laws +10% | 30 | 10 | Galactic Intelligence II |

## The pace

| Player | Ending on day, before | With perks |
|---|---:|---:|
| Regular, nothing bought | 26.0 | **19.6** |
| Regular, 1,000 Insights bought at Neural Network | 23.5 | **17.0** |
| Regular, 10,000 Insights bought at Neural Network | | **15.0** |
| With few visits | 28.9 | **22.3** |
| With many visits | 23.7 | **17.4** |

- **Nothing changes before Neural Network.** Every kind of player reaches every step there on the same second.
- **86 small purchases more** up to the ending. The longest wait for something to buy with Insights falls from 26 to 14 hours.
- **Each of the ten helps on its own,** and buying perks before every skill is no trap: the ending comes on day 19.9.
- **More bought Insights never end later than fewer.**
- **A star still takes about 6 days,** 5.3 to 6.7 for stars 2 to 45. The thirtieth is full on day 192, before it was day 203.

## What differs from the approved idea

| What | Why |
|---|---|
| Universes opens with the second step of Galactic Intelligence, not the first | The first universe starts there, and before it the perk would give nothing |
| Research needs one finished project | Without one it would give nothing. Everybody has one by then |

## Your save

Everything stays as it is, and the save keeps its format. Nothing is paid or taken away at the move.

## Mistakes found on the way

- **A swap after a crown was refused.** The app showed the wrong price for it once a crown or a perk had levels. Fixed for both.
- **The page Outposts showed times that were too long** after buying the perk Outposts. Fixed before anybody saw it.

## What was checked

| Check | Result |
|---|---|
| Rules | 1,741 tests. In 810 random games the engine and a separate calculator give the same answers |
| Older rules | The new engine returns the same bytes for every pinned example of all older lists |
| Pace | 33 tests with scripted players on the perks list |
| Server | 1,585 tests |
| The app's logic | 664 tests, 70 of them the same again with older rules |
| The screens | All tests in Xcode Cloud on iOS 27, build 30000052. The Perks page also on a small iPhone, 375 by 667 points |
| The app with the real server code | Two phones on a bad connection bought 175 to 186 perks in each of three games. Both phones and the server agree |
| Requirements | 1,970 active, none without a test or other evidence |
| Staging | Backed up, 42 of 42 objects. The new list is served byte for byte as in the repository. A trial player moved over from older rules, a new one started and played, and both were deleted |

After Apple's check only the amounts of the stars from the 33rd on were set again, and this page was written.

## Not checked yet

- **How it feels on a real iPhone.** That is your part.

## Even late stars, added on 2 January 2027

- **Stars 46 to 100 take about 6 days each,** like the ones before. Under perks.1 the stars from the 46th to the 52nd took 7 to 10.5 days. The list perks.2 lowers their amounts and changes nothing else.

## A bug that is fixed

- **The game would have stopped at about star 93,** after a year and a half. Saved lab time adds up for ever, and its counter reached the largest number that the engine allows. Since engine 1.11.1 the counter stays at that number and the game goes on. A simulated machine played on to star 130, and one with every amount at its limit ran on as well.
