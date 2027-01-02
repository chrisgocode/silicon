import { expect, test } from 'vitest'
import { BEFORE, DAY, WHOLE, without } from './pace-xp-support'

// @spec ECO-PACE-098
test('the light player needs no goal for a season', () => {
  const { end, xp, on } = without('light'), month = on(end, BEFORE), next = on(month, BEFORE); expect(end.levels.find(l => l.level === 50)!.at / DAY).toBeLessThanOrEqual(BEFORE)
  expect(xp(month) - xp(end)).toBeGreaterThanOrEqual(WHOLE); expect(xp(next) - xp(month)).toBeGreaterThanOrEqual(WHOLE)
}, 1_200_000)
