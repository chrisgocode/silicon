import { expect, test } from 'vitest'
import { DAY, ended, stars } from './pace-perks-support'

// @spec ECO-PACE-088
test('thirty stars without bought Insights take four to nine days each, and none is much longer or shorter than the last', () => {
  const t = Object.values(stars(ended('{}').state, 30).stars), days = t.slice(1).map((x, i) => (x - t[i]!) / DAY)
  expect(days).toHaveLength(29); expect(Math.min(...days)).toBeGreaterThanOrEqual(4); expect(Math.max(...days)).toBeLessThanOrEqual(9)
  days.slice(1).forEach((d, i) => { expect(d / days[i]!, `star ${i + 3}`).toBeGreaterThanOrEqual(3 / 4); expect(d / days[i]!, `star ${i + 3}`).toBeLessThanOrEqual(4 / 3) })
})
