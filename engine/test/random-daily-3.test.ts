import { test } from 'vitest'
import { randomGames } from './random-networks-support'

// @spec ECO-DAY-003, ECO-DAY-004, ECO-DAY-005, ECO-DAY-006, ECO-DAY-007, ECO-DAY-008, ECO-DAY-009, ECO-DAY-010, ECO-DAY-011, ECO-DAY-012, ECO-DAY-013, ECO-DAY-014, ECO-DAY-015, ECO-DAY-016, ECO-DAY-017, ECO-DAY-018, ECO-DAY-020, ECO-DAY-022, ECO-DAY-023
test('random games with goals and prizes match the calculator, also when paused', () => randomGames(3, 11, true), 600_000)
