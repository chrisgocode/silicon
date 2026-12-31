---
parent: high-level-design
prefix: RANK
---

# Ranking

## Context and design philosophy

One list orders all players by the Operations of the save that the server confirmed. It pays nothing and never changes a save. The app sends no score. [Pictures](../../ideas/ranking.html) and [research with measurements](../../ideas/ranking-study.md).

The list has to stay cheap at two moments. Confirming a save happens many times a day for each player, so it may add only a few written rows. Looking at the list must not count everybody ahead.

## Entries

An entry belongs to one player: score, stage, step, name, portrait, whether the player hides, when the server first saw them and until when the place waits. It is written in the D1 batch in which the player object reports a newly confirmed position ([Machine](../machine/machine-design.md)). Either both are stored or neither. A lost report is repeated by the repair scan, which also creates an entry that is missing. A machine without a confirmed upload has no entry.

**Score.** Operations have up to 4,096 digits. The key is text: the number of digits with five places, then the first fifteen digits. Text of this form sorts like the numbers. Two players whose first fifteen digits agree stand in the order of their profile IDs, highest first, so every place is given once.

**Stage.** The newest stage of the machine and the step within it, from the rules of that save.

**The wait.** The time that a machine claims from before the server first saw its player is its first moment, the anchor less its age, subtracted from the moment of registration. Up to three days are free, which covers a start without a connection. Beyond that the entry waits as long as the claimed time, counted from registration. The place then appears with the next confirmation.

**A save that moved.** A guest whose sign-in is gone continues from the signed save in a new profile ([Machine](../machine/machine-design.md#continuing-from-a-signed-save)). The new entry takes over name, portrait, hiding and the first contact of the old one. The old entry leaves the list until that profile confirms something again.

**Deletion.** The batch that accepts the deletion of an account also deletes the entry. The report of a position writes entries only for active players, so a late one brings nothing back.

## Names

A name is two words and a number from 1 to 99, such as Quiet Relay 41. The words are the game's own: 40 first words and 40 second ones, 158,400 names in all. The first name follows from the profile ID. A request for another one names the present one, so a repeated request changes nothing more. Two players can have the same name, because the app marks the player's own row by itself and nothing is addressed by name. A player can take 30 changes an hour.

The portrait is one of the four that Profile offers. The app sends the chosen one when it opens the page and the entry shows another.

## Finding a place

Every five minutes the scheduled scan reads the list once in order. It stores the number of entries and up to a thousand marks at even distances, each with its key and exact place, in one row.

A look reads the first seven entries. If the player is among them the place is known. Otherwise it takes the lowest mark that is ahead of the player, counts the entries between the two and adds them to the place of the mark. While the list has at most 300 entries there are no marks to use and it counts all of them. The number of all players is the one of the last pass, and never lower than the place that is shown.

Between two passes others can overtake a mark. A place can therefore be off by as many players as changed sides since the last pass, at most five minutes ago. The order of the rows themselves is always exact.

## What a look returns

- **The page:** seven rows. If the player is among the first six or has no place, the first seven. Otherwise the first three, then two ahead of the player, the player and one behind, or three ahead for the last one. It also returns the own entry with its state: shown, hidden, waiting with the date, or none before the first confirmed upload.
- **The first hundred:** the first 100 rows.
- **A change:** another name, the portrait or hiding. It answers with the own entry.

Each row has its place, name, portrait, stage, step and Operations as the first digits and their number. Rows carry no profile ID, so nobody can connect a name with an account.

## Cost

| With 100,000 players who open the page three times a day | Rows a month |
|---|---|
| Looks, at most 300 rows each | 2.7 billion read |
| Passes, each entry once and the count | 1.7 billion read |
| Entries, two rows for each confirmed upload | About 8% more than an upload writes today |

D1 includes 25 billion reads and 50 million writes a month.

## Decisions & Alternatives

| Decision | Chosen | Alternatives considered | Rationale |
|---|---|---|---|
| Who takes part | Everyone, with a switch to hide | Joining by choice, or only linked accounts | The owner decided it. A list without most players says little. Guests already have a confirmed save. |
| Groups | One list | Same start, leagues by week | The owner decided it. Both can be added from the same entries. |
| Finding a place | Marks every five minutes and a short count | Count all, store every place, a Durable Object with the list, Redis | [Measured](../../ideas/ranking-study.md#finding-a-place-among-many-players). It stays within the included amounts and adds no service. |
| Names | Made by the game | Typed names | Typed names need a filter, reports, blocking and somebody who answers. |
| Unseen time | Wait as long as the claimed time | Never list such a machine, or trust it | Someone who began without a connection is listed soon. A claimed year gains nothing. |
| Same machine twice | The older profile leaves until it plays again | Leave both, or join them by a machine ID | A reinstall is common and leaves no ghost. A copy that is really played is a player. |

## Open Questions & Future Decisions

Before the store sells anything that raises Operations, decide whether its buyers take part. Before a million entries, move the list to its own database or read it from a replica, because one pass would hold D1 for most of a second. Entries of players who never return stay. Decide on that when they are many.

## Relies on

- [Machine · Continuing from a signed save](../machine/machine-design.md#continuing-from-a-signed-save) (MCH-SEED-001) — Names the profile that a save came from. Pinned by `worker/test/ranking.test.ts › a save that continues in a new profile keeps its name and leaves no ghost`.
- [Machine](../machine/machine-design.md) (MCH-POS-001, MCH-TIME-014) — Confirms positions one at a time and bounds the time of the first upload. Pinned by `worker/test/ranking.test.ts › time from before the first contact waits`.
- [Access · Identity lifecycle](../access/access-design.md#identity-lifecycle) (ACC-DEL-003) — Accepts deletions in one batch. Pinned by `worker/test/ranking.test.ts › deleting the account removes the entry at once`.

## References

- [Requirements](ranking-specs.md)
- [API contract](../access/openapi.yaml)
- [Client · Ranking page](../client/client-design.md#the-ranking-page)
