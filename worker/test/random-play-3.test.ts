import { describe, test } from 'vitest'
import { game, seeds, startsOf } from './support/random-play'

describe.each(startsOf(3))('random play on two devices, %s', rules => {
  // The same purchase is never charged twice, time is never invented, and nothing ends in a server error.
  // @spec MCH-RUN-011, MCH-MERGE-003, MCH-MERGE-009, MCH-MERGE-010, MCH-MERGE-011, MCH-MERGE-013, MCH-MERGE-014, MCH-TIME-001, MCH-TIME-011, MCH-MERGE-002, MCH-MERGE-006, MCH-CONF-003, MCH-MERGE-020, MCH-MERGE-026, MCH-MERGE-027, MCH-MERGE-029, MCH-UP-020
  test.each(seeds)('game %i', seed => game(rules, seed), 60_000)
})
