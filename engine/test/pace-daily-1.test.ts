import { expect, test } from 'vitest'
import { DAY, LAST, play, weeks } from './pace-daily-support'

// @spec ECO-PACE-091, ECO-PACE-094
test('the regular player ends at most three days sooner with Daily, and finishes thirty goals in each full week', () => {
  const without = play({ daily: 'none' }).steps[LAST]! / DAY
  for (const monday of [0, 3]) {
    const g = play({ monday }), sooner = without - g.steps[LAST]! / DAY; expect(sooner).toBeGreaterThanOrEqual(0); expect(sooner).toBeLessThanOrEqual(3)
    const full = weeks(g, monday); expect(full.length).toBeGreaterThan(0); expect(Math.min(...full)).toBeGreaterThanOrEqual(30)
  }
}, 1_200_000)
