import { expect, test } from 'vitest'
import { LAST, early, play } from './pace-perks-support'

const from = early('regular').state, journey = (add: number) => play({ state: { ...structuredClone(from), insights: from.insights + add } }).steps
const none = journey(0), some = journey(1000), many = journey(10_000)
// @spec ECO-PACE-086
test('bought Insights hold nobody up, and more of them never end later than fewer', () => {
  for (const [step, at] of Object.entries(none)) { expect(some[step]!, step).toBeLessThanOrEqual(at); expect(many[step]!, step).toBeLessThanOrEqual(at) }
  expect(many[LAST]!).toBeLessThanOrEqual(some[LAST]!)
})
