import { test } from 'vitest'
import { randomGames } from './random-networks-support'

// @spec ECO-XP-003, ECO-XP-004, ECO-XP-005, ECO-XP-006, ECO-XP-007, ECO-XP-008, ECO-XP-009, ECO-XP-010, ECO-XP-012, ECO-XP-014, ECO-XP-015
test('random games with XP match the calculator, also when paused', () => randomGames(1, 13, true), 600_000)
