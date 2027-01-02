import { expect, test } from 'vitest'
import { everySeason } from './pace-xp-support'

// @spec ECO-PACE-098
test('the regular player reaches the last level of every season before its last week', () => {
  const { seasons, tops, spare } = everySeason('regular', 0); expect(seasons.length).toBeGreaterThanOrEqual(2); expect(tops.length).toBeGreaterThanOrEqual(seasons.length)
  for (const s of seasons) expect(s.level).toBe(50); for (const days of spare) expect(days).toBeGreaterThanOrEqual(7)
}, 1_200_000)
