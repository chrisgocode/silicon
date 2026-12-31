import { expect, test } from 'vitest'
import { EVE, branch, longer } from './pace-infinite-support'

// @spec ECO-PACE-057
test.each(branch.slice(0, 5))('leaving out the skill %s makes the Infinite era at least a tenth longer', without => { expect(longer({ without })).toBeGreaterThanOrEqual(0.1) })
// @spec ECO-PACE-057
test('so do universes, and what their laws give', () => {
  expect(longer({ gifts: false })).toBeGreaterThanOrEqual(0.1)
  // Without them nobody gets to the end.
  expect(longer({ universes: false }, EVE)).toBeGreaterThanOrEqual(0.1)
})
