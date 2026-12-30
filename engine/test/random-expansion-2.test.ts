import { test } from 'vitest'
import { randomGames } from './random-networks-support'

// @spec ECO-VER-037, ECO-POST-012, ECO-POST-013, ECO-POST-014, ECO-POST-015, ECO-POST-019, ECO-POST-020, ECO-POST-024
test('random games under rule 8 match the calculator, also when paused, part 2', () => randomGames(2, 8), 600_000)
