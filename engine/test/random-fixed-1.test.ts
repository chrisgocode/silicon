import { test } from 'vitest'
import { randomGames } from './random-networks-support'

// @spec ECO-VER-030, ECO-COST-006, ECO-GOAL-008, ECO-STAGE-014, ECO-MOVE-037, ECO-MOVE-038, ECO-MOVE-039, ECO-MOVE-040, ECO-MOVE-041, ECO-MOVE-042
test('random games under rule 6 match the calculator, also when paused', () => randomGames(1, 6), 600_000)
