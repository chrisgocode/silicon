import { expect, test } from 'vitest'
import { play, players } from './pace-daily-support'

// @spec ECO-PACE-092
test('the light player reaches no stage later with Daily', () => {
  const now = play(players.light).steps, was = play({ ...players.light, daily: 'none' }).steps, stages = Object.keys(was).filter(s => s.endsWith('.1'))
  expect(stages.length).toBeGreaterThan(10); for (const s of stages) expect(now[s]!, s).toBeLessThanOrEqual(was[s]!)
}, 1_200_000)
