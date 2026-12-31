import { expect, test } from 'vitest'
import { ended, kinds, stars } from './pace-infinite-support'

// @spec ECO-PACE-060
test('thirty stars take a regular player four to eleven days each, and none is much longer or shorter than the last', () => {
  const { days } = stars(stars(ended('regular'), 1, kinds.regular).state, 30, kinds.regular)
  expect(days).toHaveLength(29); expect(Math.min(...days)).toBeGreaterThanOrEqual(4); expect(Math.max(...days)).toBeLessThanOrEqual(11)
  days.slice(1).forEach((d, i) => { expect(d / days[i]!, `star ${i + 3}`).toBeGreaterThanOrEqual(3 / 4); expect(d / days[i]!, `star ${i + 3}`).toBeLessThanOrEqual(4 / 3) })
})
