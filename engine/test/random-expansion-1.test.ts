import { test } from 'vitest'
import { randomGames } from './random-networks-support'

// @spec ECO-VER-037, ECO-POST-001, ECO-POST-005, ECO-POST-006, ECO-POST-007, ECO-POST-008, ECO-POST-009, ECO-POST-010, ECO-POST-011, ECO-MOVE-047, ECO-MOVE-048
test('random games under rule 8 match the calculator, also when paused', () => randomGames(1, 8), 600_000)
