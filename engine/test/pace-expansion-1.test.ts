import { expect, test } from 'vitest'
import { before, entries, longer, share } from './pace-expansion-support'

// @spec ECO-PACE-047
test.each(share(entries, 1, 3))('leaving out %s makes the Expansion era at least a tenth longer', (without, from) => {
  expect(longer({ without }, before(from))).toBeGreaterThanOrEqual(0.1)
})
