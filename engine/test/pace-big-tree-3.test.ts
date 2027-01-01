import { expect, test } from 'vitest'
import { branches, ending, fresh, LATE } from './pace-big-tree-support'

const mine = branches.filter((_, i) => i % 2 === 0)
// @spec ECO-PACE-072
test.each(mine.filter(b => !LATE.includes(b)))('without the new skills of %s the ending comes at least half a day later', branch => {
  expect(ending({ skip: fresh(branch) }) - ending()).toBeGreaterThanOrEqual(0.5)
})
// @spec ECO-PACE-073
test.each(mine)('who fills %s first is no more than a tenth off', branch => {
  expect(Math.abs(ending({ first: fresh(branch) }) / ending() - 1)).toBeLessThanOrEqual(0.1)
})
