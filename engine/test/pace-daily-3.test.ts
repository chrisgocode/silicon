import { expect, test } from 'vitest'
import { DAY, play, stars } from './pace-daily-support'

// @spec ECO-PACE-093
test('with every prize opened twenty stars come sooner, and none takes more than ten days', () => {
  const took = (from: ReturnType<typeof play>, more = {}) => Object.values(stars(from.state, 20, more).stars).map(at => (at - from.state.tick) / DAY)
  const daily = took(play()), none = took(play({ daily: 'none' }), { daily: 'none' })
  expect(daily).toHaveLength(20); expect(none).toHaveLength(20); daily.forEach((at, i) => expect(at, `star ${i + 1}`).toBeLessThanOrEqual(none[i]!))
  expect(daily[19]! / none[19]!).toBeLessThanOrEqual(0.8); expect(Math.max(...daily.slice(1).map((at, i) => at - daily[i]!))).toBeLessThanOrEqual(10)
}, 2_400_000)
