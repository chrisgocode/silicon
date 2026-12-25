import { describe, expect, test } from 'vitest'
import { names } from './designs-support'
import { best2, best3, choices3Of, choicesOf, play2, play3 } from './pace-support'

const last = names.at(-1)!
describe('the pace of machines.2', () => {
  // @spec ECO-PACE-004
  test.each(choicesOf(3))('leaving out %s delays the last stage by at least a tenth', without => {
    const end = best2().reached[last]!, reached = play2(without).reached[last] ?? Infinity
    expect(end).toBeGreaterThan(0)
    expect(reached / end).toBeGreaterThanOrEqual(1.1)
  })
})
describe('the pace of machines.3', () => {
  // @spec ECO-PACE-009
  test.each(choices3Of(3))('leaving out %s delays the last stage by at least a tenth', without => {
    const end = best3().reached[last]!, reached = play3({ without }).reached[last] ?? Infinity
    expect(end).toBeGreaterThan(0)
    expect(reached / end).toBeGreaterThanOrEqual(1.1)
  })
})
