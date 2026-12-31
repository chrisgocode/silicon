import { expect, test } from 'vitest'
import { branch, longer } from './pace-infinite-support'

const spread = (all: number[]) => (1 + Math.max(...all)) / (1 + Math.min(...all)) - 1
// @spec ECO-PACE-057
test('the other last skill matters as well', () => {
  const [one, other] = branch.slice(-2) as [string, string], prefer = [other]
  expect(longer({ prefer, without: other }, undefined, { prefer })).toBeGreaterThanOrEqual(0.1); expect(Math.abs(longer({ prefer }))).toBeLessThanOrEqual(0.25); expect(one).toBe('oneThought')
})
// @spec ECO-PACE-058
test('the fourth Breakthrough matters by a tenth, and none is much better than another', () => {
  // The regular player took the first of the list at the earlier Challenges.
  const from = 'universeEngine.1', all = ['perfectCopies', 'stacked', 'errorFree'].map(item => longer({ fourth: item }, from))
  expect(longer({ fourth: 'none' }, from)).toBeGreaterThanOrEqual(0.1); expect(longer({ fourth: 'none' }, from)).toBeGreaterThan(Math.max(...all))
  expect(spread(all)).toBeLessThanOrEqual(0.1)
})
