import { expect, test } from 'vitest'
import { choices5, longer, usualSeconds } from './pace-networks-support'

// @spec ECO-PACE-014, ECO-PACE-017
test.each(choices5(2, 3))('leaving out %s makes the Networks era at least a tenth longer', without => {
  expect(usualSeconds()).toBeLessThan(Infinity)
  expect(longer({ without })).toBeGreaterThanOrEqual(0.1)
})
