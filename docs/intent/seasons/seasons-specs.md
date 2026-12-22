# Seasons · Requirements

Requirements for the [seasons design](seasons-design.md). “The season service” means the ranked-play code in the Worker, player object and D1. These requirements are deferred until the solo game loop works.

## Entering

- [D] **SEA-ENTER-001**: When a season opens, the season service shall freeze its catalog, dates, eligibility, score order and rewards.
- [D] **SEA-ENTER-002**: When an eligible linked player enters an open season, the season service shall create exactly one enrollment with a server time and random entrant ID.
- [D] **SEA-ENTER-003**: If a guest attempts to enter a ranked season, then the season service shall reject the entry and offer Apple linking.
- [D] **SEA-ENTER-004**: If a player attempts to enter before opening or at or after closing, then the season service shall reject the entry.
- [D] **SEA-ENTER-005**: When creating a ranked run, the season service shall start from the season catalog's initial machine without solo progress, purchases, boosts or elapsed time.
- [D] **SEA-ENTER-006**: When run creation is repaired after a failure, the season service shall use the original enrollment time.
- [D] **SEA-ENTER-007**: When a player requests seasons, the season service shall page each season's catalog, dates, status, eligibility, score order and rewards.

## Ranked play

- [D] **SEA-PLAY-001**: When a ranked action arrives before closing with the current run revision, the season service shall use the server's receipt time to settle and apply it once.
- [D] **SEA-PLAY-002**: If a ranked action arrives at or after closing, then the season service shall return seasonClosed regardless of when the device sent it.
- [D] **SEA-PLAY-003**: If a ranked action has a stale revision, then the season service shall apply nothing and return the current revision.
- [D] **SEA-PLAY-004**: When an accepted ranked action is repeated, the season service shall return its original outcome, including after closing.
- [D] **SEA-PLAY-005**: The season service shall never use solo state, purchased benefits or device time in a ranked score.
- [D] **SEA-PLAY-006**: While a player is disconnected from an open season, the season service shall continue passive production without queuing the player's actions.
- [D] **SEA-PLAY-007**: When a player requests a ranked run, the season service shall return its projected state, revision, calculation time, rank and rewards.

## Standings

- [D] **SEA-RANK-001**: When ordering a season's entries, the season service shall sort by highest total Operations, then earliest entry, then entrant ID.
- [D] **SEA-RANK-002**: When a score update has an older run revision, the season service shall leave the newer standing unchanged.
- [D] **SEA-RANK-003**: When a player pages through standings, the season service shall use one snapshot and show its time and live, provisional or final status.
- [D] **SEA-RANK-004**: The season service shall show pseudonyms rather than Apple names or email addresses in standings.

## Closing

- [D] **SEA-CLOSE-001**: When a season closes, the season service shall settle every remaining enrollment to the closing time and store one terminal score per enrollment.
- [D] **SEA-CLOSE-002**: While any enrollment lacks a verified terminal score or withdrawal, the season service shall keep results provisional and grant no ranked reward.
- [D] **SEA-CLOSE-003**: When every enrollment is accounted for, the season service shall freeze scores and ranks in one result generation.
- [D] **SEA-CLOSE-004**: When finalization or reward delivery is repeated, the season service shall keep final ranks unchanged and grant each badge once.
- [D] **SEA-CLOSE-005**: When final results freeze, the season service shall create a participant badge for every eligible finisher and a top-ten badge for ranks 1 through 10.
- [D] **SEA-CLOSE-006**: If a seasonal run cannot be proven after data loss, then the season service shall keep the season provisional and shall not use a device checkpoint.
- [D] **SEA-CLOSE-007**: When a season is cancelled, the season service shall show it as cancelled and grant no ranked reward.

## Deleted players

- [D] **SEA-DEL-001**: When an account is deleted before season results are final, the season service shall withdraw its entry and rank the remaining players without a gap.
- [D] **SEA-DEL-002**: When an account is deleted after season results are final, the season service shall remove its row and score and leave its rank empty.
- [D] **SEA-DEL-003**: When an account is deleted after season results are final, the season service shall leave every other player's rank and badges unchanged.
- [D] **SEA-DEL-004**: When account deletion and season finalization overlap, the season service shall commit either the withdrawal or the final results first and then apply the matching deletion rule.
- [D] **SEA-DEL-005**: When a season with a withdrawn entry becomes final, the season service shall delete that entry's entrant ID.
