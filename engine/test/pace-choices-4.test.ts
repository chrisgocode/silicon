import { describe, expect, test } from 'vitest'
import { names } from './designs-support'
import { best2, best4, choices4Of, choicesOf, play2, play4 } from './pace-support'

const last = names.at(-1)!
describe('the pace of machines.2', () => {
  // @spec ECO-PACE-004
  test.each(choicesOf(4))('leaving out %s delays the last stage by at least a tenth', without => {
    const end = best2().reached[last]!, reached = play2(without).reached[last] ?? Infinity
    expect(end).toBeGreaterThan(0)
    expect(reached / end).toBeGreaterThanOrEqual(1.1)
  })
})
describe('the pace of machines.4', () => {
  // @spec ECO-PACE-009
  test.each(choices4Of(4))('leaving out %s delays the last stage by at least a tenth', without => {
    const end = best4().reached[last]!, reached = play4({ without }).reached[last] ?? Infinity
    expect(end).toBeGreaterThan(0)
    expect(reached / end).toBeGreaterThanOrEqual(1.1)
  })
})
