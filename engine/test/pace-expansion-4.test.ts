import { expect, test } from 'vitest'
import { longer, wide } from './pace-expansion-support'

const spread = (all: number[]) => (1 + Math.max(...all)) / (1 + Math.min(...all)) - 1
// @spec ECO-PACE-048
test('whoever the player sends out first, the era takes about as long', () => {
  expect(spread(wide.companions!.kinds.map(k => longer({ leaders: [k.item] })))).toBeLessThanOrEqual(0.1)
})
// @spec ECO-PACE-049
test('leading matters by a tenth', () => { expect(longer({ leads: false })).toBeGreaterThanOrEqual(0.1) })
// @spec ECO-PACE-050
test('the third Breakthrough matters by a tenth, and none is much better than another', () => {
  // The regular player took the first of the list at the earlier Challenges.
  const from = 'matrioshkaBrain.1', all = ['lightBridges', 'stacked', 'errorFree'].map(item => longer({ third: item }, from))
  expect(spread([longer({ third: 'none' }, from), Math.max(...all)])).toBeGreaterThanOrEqual(0.1); expect(longer({ third: 'none' }, from)).toBeGreaterThan(Math.max(...all))
  expect(spread(all)).toBeLessThanOrEqual(0.1)
})
