import { expect, test } from 'vitest'
import { BEFORE, DAY, WHOLE, without } from './pace-xp-support'

// @spec ECO-PACE-098, ECO-PACE-099
test('the regular player needs no goal for a season, and the first week gives as much as a week after the ending', () => {
  const { end, xp, quiet, on } = without('regular'), week = on(end, 7), month = on(week, BEFORE - 7), next = on(month, BEFORE); expect(end.levels.find(l => l.level === 50)!.at / DAY).toBeLessThanOrEqual(BEFORE)
  expect(xp(month) - xp(end)).toBeGreaterThanOrEqual(WHOLE); expect(xp(next) - xp(month)).toBeGreaterThanOrEqual(WHOLE); expect(xp(quiet({ until: 'never', days: 7 }))).toBeGreaterThanOrEqual(xp(week) - xp(end))
}, 1_200_000)
