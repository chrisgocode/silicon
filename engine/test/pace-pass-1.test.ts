import { expect, test } from 'vitest'
import { DAY, LAST, daily, play } from './pace-pass-support'

// @spec ECO-PACE-095
test('the regular player ends at most a day and a half sooner with seasons and reaches no stage later', () => {
  const now = play().steps, was = daily().steps, sooner = (was[LAST]! - now[LAST]!) / DAY, stages = Object.keys(was).filter(s => s.endsWith('.1'))
  expect(stages.length).toBeGreaterThan(10); for (const s of stages) expect(now[s]!, s).toBeLessThanOrEqual(was[s]!)
  expect(sooner).toBeGreaterThanOrEqual(0); expect(sooner).toBeLessThanOrEqual(1.5)
}, 1_200_000)
