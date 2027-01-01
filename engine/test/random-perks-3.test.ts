import { test } from 'vitest'
import { randomGames } from './random-networks-support'

// @spec ECO-PERK-001, ECO-PERK-002, ECO-PERK-003, ECO-PERK-004, ECO-PERK-005, ECO-PERK-006, ECO-PERK-007, ECO-PERK-008
test('random games with perks match the calculator, also when paused', () => randomGames(3, 10, true), 600_000)
