import { test } from 'vitest'
import { randomGames } from './random-networks-support'

// @spec ECO-PASS-003, ECO-PASS-004, ECO-PASS-005, ECO-PASS-006, ECO-PASS-007, ECO-PASS-008, ECO-PASS-009, ECO-PASS-010, ECO-PASS-011, ECO-PASS-012, ECO-PASS-013, ECO-PASS-015, ECO-PASS-017, ECO-PASS-018
test('random games with seasons match the calculator, also when paused', () => randomGames(3, 12, true), 600_000)
