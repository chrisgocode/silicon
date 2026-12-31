# Ranking · Requirements

Requirements for the [ranking design](ranking-design.md). “The Worker” means the ranking code in the Worker, player object and D1.

## Entries

- [x] **RANK-ENTRY-001**: When a player object reports a newly confirmed solo position, the Worker shall store the player's Operations, stage and step in the ranking in the same D1 batch.
- [x] **RANK-ENTRY-002**: When a player's first position is confirmed, guest or linked, the Worker shall list the player without a request for it.
- [x] **RANK-ENTRY-003**: If a position is reported again or after a newer one, then the Worker shall leave the entry of the newer one unchanged.
- [x] **RANK-ENTRY-004**: If the ranking cannot be written, then the player object shall still confirm the save, and the repair scan shall write the entry later.
- [x] **RANK-ENTRY-005**: When the repair scan visits an active player with a confirmed upload and no entry, the player object shall create the entry.
- [x] **RANK-ENTRY-006**: If a machine claims more than three days from before its player was registered, then the Worker shall keep the entry out of the list until the player has been registered for as long as the claimed time.
- [x] **RANK-ENTRY-007**: When a profile continues from the signed save of another one, the Worker shall give the new entry the name, portrait, hiding and first contact of the old one, and take the old one out of the list until its profile confirms a further position.
- [x] **RANK-ENTRY-008**: When the deletion of an account is accepted, the Worker shall delete its entry in the same batch and shall write no further one.

## Order and places

- [x] **RANK-PLACE-001**: The Worker shall order entries by Operations of any length, highest first, and shall give each place once.
- [x] **RANK-PLACE-002**: When five minutes have passed since the last pass, the scheduled scan shall store the number of listed entries and at most 1,000 marks with their exact places.
- [x] **RANK-PLACE-003**: While no entry has changed since the last pass, the Worker shall return the exact place of every player.
- [x] **RANK-PLACE-004**: While the list has 100,000 entries, the Worker shall read at most 300 rows to answer a look at the page.
- [x] **RANK-PLACE-005**: While no pass has been stored, the Worker shall still return places and the number of players.

## Looking

- [x] **RANK-LOOK-001**: When a player looks at the ranking, the Worker shall return the first seven entries if the player is among the first six or has no place, and otherwise the first three, the two ahead of the player, the player and the one behind, or the three ahead of the last player.
- [x] **RANK-LOOK-002**: When a player asks for the first hundred, the Worker shall return the first 100 entries in order.
- [x] **RANK-LOOK-003**: The Worker shall return each entry with its place, name, portrait, stage, step, first digits and number of digits, shall mark the player's own, and shall return no profile ID, device name or private appearance.
- [x] **RANK-LOOK-004**: When a player looks at the ranking, the Worker shall say whether the player is shown, hidden, waiting until a date or without a confirmed upload.

## Names and hiding

- [x] **RANK-NAME-001**: The Worker shall give every entry a name of two words from its own lists and a number from 1 to 99, and shall accept no name from a request.
- [x] **RANK-NAME-002**: When a player asks for another name and names the present one, the Worker shall replace it with a different one.
- [x] **RANK-NAME-003**: If a request for another name does not name the present one, then the Worker shall leave the name unchanged and return it.
- [x] **RANK-NAME-004**: When a player hides, the Worker shall take the entry out of the list at once and keep its name, and when the player shows again shall list it with the newest confirmed score.
- [x] **RANK-NAME-005**: When a player sends a portrait, the Worker shall show it if it is one of the four and refuse the request otherwise.
- [x] **RANK-NAME-006**: If a player sends more than 30 changes in an hour, then the Worker shall return 429 with Retry-After.
