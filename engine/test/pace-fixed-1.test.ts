import { expect, test } from 'vitest'
import { behind, game, kinds } from './pace-fixed-support'

// @spec ECO-PACE-028
test.each(Object.entries(kinds).filter((_, i) => i % 2 === 1 - 1))('%s reaches no step later than when prices rose with each stage', (_, who) => {
  const old = game('networks.1', who).steps
  expect(Object.keys(old).length).toBeGreaterThan(40)
  expect(behind(old, game('networks.2', who).steps)).toEqual([])
})
