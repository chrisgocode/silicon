import { expect, test } from 'vitest'
import { entries, longer, share } from './pace-awakening-support'

// @spec ECO-PACE-034
test.each(share(entries, 1, 3))('leaving out %s makes the Awakening era at least a tenth longer', (without, from) => {
  expect(longer({ without }, from)).toBeGreaterThanOrEqual(0.1)
})
