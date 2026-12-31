import { test } from 'vitest'
import { randomGames } from './random-networks-support'

// @spec ECO-VER-045, ECO-VER-051, ECO-VER-052, ECO-UNI-001, ECO-UNI-002, ECO-UNI-003, ECO-UNI-004, ECO-UNI-005, ECO-UNI-006, ECO-UNI-007, ECO-UNI-008, ECO-UNI-009, ECO-UNI-010, ECO-UNI-011, ECO-UNI-012, ECO-UNI-013, ECO-UNI-014, ECO-UNI-015, ECO-UNI-016, ECO-UNI-017, ECO-UNI-018, ECO-UNI-019, ECO-UNI-020, ECO-UNI-021, ECO-UNI-022, ECO-UNI-023, ECO-MOVE-050, ECO-MOVE-051
test('random games under rule 9 match the calculator, also when paused', () => randomGames(3, 9), 600_000)
