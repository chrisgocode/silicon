import { test } from 'vitest'
import { randomGames } from './random-networks-support'

// @spec ECO-VER-019, ECO-TASK-005, ECO-TASK-008, ECO-TASK-011, ECO-TASK-014, ECO-TASK-015, ECO-TASK-016, ECO-TASK-019, ECO-HOURS-001, ECO-HOURS-002, ECO-NEXT-001, ECO-NEXT-009, ECO-CHAL-002, ECO-CHAL-005, ECO-CHAL-007, ECO-BREAK-005, ECO-ORDER-001, ECO-MOVE-029, ECO-MOVE-031, ECO-MOVE-032, ECO-MOVE-034, ECO-MOVE-035, ECO-CON-028, ECO-CON-029, ECO-CON-030, ECO-CON-006, ECO-CON-017
test('random games under rule 5 match the calculator, also when paused', () => randomGames(2), 600_000)
