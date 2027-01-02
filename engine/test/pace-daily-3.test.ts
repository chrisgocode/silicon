import { expect, test } from 'vitest'
import { DAY, play, stars } from './pace-daily-support'

// @spec ECO-PACE-093
test('thirty stars with every prize opened take four to nine days each after the first', () => {
  const t = Object.values(stars(play().state, 30).stars), days = t.slice(1).map((x, i) => (x - t[i]!) / DAY)
  expect(days).toHaveLength(29); expect(Math.min(...days)).toBeGreaterThanOrEqual(4); expect(Math.max(...days)).toBeLessThanOrEqual(9)
}, 2_400_000)
