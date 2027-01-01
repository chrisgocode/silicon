import { expect, test } from 'vitest'
import { ended, stars } from './pace-big-tree-support'

// @spec ECO-PACE-075
test('thirty stars without bought Insights take four to nine days each, and none is much longer or shorter than the last', () => {
  const { days } = stars(ended('{}').state, 30)
  expect(days).toHaveLength(29); expect(Math.min(...days)).toBeGreaterThanOrEqual(4); expect(Math.max(...days)).toBeLessThanOrEqual(9)
  days.slice(1).forEach((d, i) => { expect(d / days[i]!, `star ${i + 3}`).toBeGreaterThanOrEqual(3 / 4); expect(d / days[i]!, `star ${i + 3}`).toBeLessThanOrEqual(4 / 3) })
})
