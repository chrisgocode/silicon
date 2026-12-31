import { expect, test } from 'vitest'
import { before, entries, longer, share } from './pace-infinite-support'

// @spec ECO-PACE-057
test.each(share(entries, 3, 3))('leaving out %s makes the Infinite era at least a tenth longer', (without, from) => {
  expect(longer({ without }, before(from))).toBeGreaterThanOrEqual(0.1)
})
