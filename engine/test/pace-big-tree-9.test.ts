import { expect, test } from 'vitest'
import { fresh, LATE, tenth } from './pace-big-tree-support'

// @spec ECO-PACE-072
test.each(LATE)('without the new skills of %s the tenth full star comes at least half a day later', branch => {
  expect(tenth({ skip: fresh(branch) }) - tenth()).toBeGreaterThanOrEqual(0.5)
})
