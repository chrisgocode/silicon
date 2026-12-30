import { test } from 'vitest'
import { randomGames } from './random-networks-support'

// @spec ECO-VER-037, ECO-VER-043, ECO-POST-021, ECO-POST-022, ECO-POST-023, ECO-POST-025
test('random games under rule 8 match the calculator, also when paused, part 3', () => randomGames(3, 8), 600_000)
