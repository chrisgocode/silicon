import { expect, test } from 'vitest'
import { DAY, LAST, goals, play } from './pace-xp-support'

// @spec ECO-PACE-097
test('the regular player ends at most a day sooner with XP, reaches no stage later and needs six hours to Computer', () => {
  const now = play().steps, was = goals().steps, stages = Object.keys(was).filter(s => s.endsWith('.1'))
  expect(stages.length).toBeGreaterThan(10); for (const s of stages) expect(now[s]!, s).toBeLessThanOrEqual(was[s]!)
  expect((was[LAST]! - now[LAST]!) / DAY).toBeLessThanOrEqual(1); expect(now['computer.1']! / 3600).toBeGreaterThanOrEqual(6)
}, 1_200_000)
