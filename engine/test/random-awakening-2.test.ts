import { test } from 'vitest'
import { randomGames } from './random-networks-support'

// @spec ECO-VER-031, ECO-MATE-001, ECO-MATE-002, ECO-MATE-003, ECO-MATE-005, ECO-MATE-006, ECO-MATE-008, ECO-LESSON-001, ECO-LESSON-002, ECO-LESSON-004, ECO-QUEUE-003, ECO-QUEUE-007, ECO-QUEUE-010, ECO-PAIR-001, ECO-PAIR-004, ECO-ORDER-003, ECO-MOVE-044, ECO-MOVE-045
test('random games under rule 7 match the calculator, also when paused', () => randomGames(2, 7), 600_000)
