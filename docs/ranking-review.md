# Ranking · Review

**Status: approved on 1 January 2027, with the place in the Hub written as “#1204”.** The [idea](ranking-phase-1-review.md) was approved on 31 December 2026 with one change: a single list of everyone, and everybody is on it by default. Requirements, tests and code were done in one go, as agreed.

## What you get

1. **A list of all players by Operations.** [Pictures](ideas/ranking.html). It shows the first three, your neighbors and your own row, and behind a key the first hundred.
2. **Everybody is on it without doing anything,** guests included. A player appears with the first save that the server has confirmed.
3. **A key in the last row of the Hub,** beside Universes, with your place, such as “#1204”.
4. **Names made by the game,** such as Quiet Relay 41. A key gives you another one. Nobody can type a name, so nothing has to be moderated.
5. **A switch, Show me in the ranking.** Off takes you out at once and keeps your name for later.
6. **No prizes,** as agreed.

## How it stays quick and cheap

| Step | Cost |
|---|---|
| A confirmed save writes the score in the same step as today's report | 2 more written rows, next to about 26 |
| Every five minutes one pass stores the number of players and up to 1,000 marks | Each entry read once |
| A look finds the nearest mark and counts from there | At most 300 read rows in a list of 100,000. A test holds it there |

With 100,000 players who look three times a day, this stays within what the Cloudflare plan includes. That is calculated from the prices, not from a bill.

## What keeps it fair

- The app sends no score. The server takes the Operations from the save that it recalculated itself.
- Someone who played without a connection first is listed at once if it was three days or less. A longer claimed time waits as long as it claims. A claimed year therefore gains nothing.
- A save that continues after a reinstall keeps its name and leaves no second entry.
- Deleting the account deletes the entry in the same step.

## Good to know

- **Who started first is mostly ahead.** That is the price of a single list. A comparison with players of the same age can be added later without changing the scores.
- **A place can be a few minutes old** while others move. The order of the rows is always exact.
- **One person can have several entries,** one for each device that plays as a guest.
- **Your stage is visible** in the ranking even if Profile hides it there. The page Your name says so.

## What was checked

| Check | Result |
|---|---|
| Server | 1,536 tests, 21 of them about the ranking |
| The app's logic | 627 tests, 11 of them about the ranking and 70 the same again with older rules |
| The screens | All 103 screen tests in Xcode Cloud, build 30000044, on a normal iPhone. [Pictures of the real pages](images/ranking.png) |
| Staging | Live since 1 January 2027 after a backup. All seven players with a confirmed save were listed within a few minutes, none has to wait. A trial guest got the page in 0.4 seconds and the first hundred in 0.1, and was deleted afterwards |
| Requirements | 1,802 active, none without a test or other evidence |

## Not checked yet

- **A small iPhone.** The test for it is written, but the Mac was not reachable long enough.
- **The app with the real server code.** Written as well, and waiting for the Mac. Staging gives the right answers, and the app was checked against the same written contract.
- **Speed with many players on the real database.** The numbers above come from tests and prices.

## Before the App Store

The privacy details and the privacy policy must name the ranking. If the store ever sells something that raises Operations, decide first whether its buyers take part.
