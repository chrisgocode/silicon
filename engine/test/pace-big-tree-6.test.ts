import { expect, test } from 'vitest'
import { DAY, early, play } from './pace-big-tree-support'

const from = early('regular').state, journey = (add: number) => play({ state: { ...structuredClone(from), insights: from.insights + add }, until: 'star.30', days: 400 })
const none = journey(0)
// @spec ECO-PACE-076
test.each([1000, 10_000])('%d bought Insights hold nobody up, and every star still takes at least a day', add => {
  const more = journey(add), t = Object.values(more.stars)
  for (const [step, at] of Object.entries(none.steps)) expect(more.steps[step]!, step).toBeLessThanOrEqual(at)
  for (const [star, at] of Object.entries(none.stars)) expect(more.stars[star]!, `star ${star}`).toBeLessThanOrEqual(at)
  expect(t).toHaveLength(30); expect(Math.min(...t.slice(1).map((x, i) => x - t[i]!)) / DAY).toBeGreaterThanOrEqual(1)
})
