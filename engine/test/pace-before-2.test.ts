import { describe, expect, test } from 'vitest'
import { way } from '../balance/networks'
import { fixed as networks } from './fixed-support'
import { choicesBefore, dawn, later, least } from './pace-networks-support'

// @spec ECO-PACE-026
test.each(choicesBefore(2, 4))('leaving out %s delays the last step of Supercomputer by at least a tenth, or as the design allows', without => {
  expect(later({ without })).toBeGreaterThanOrEqual(least(without))
})

const { branch, places } = networks.tree[1]!
describe(`${branch} first`, () => {
  const order = (last: string) => [...new Set([networks.planSkill!, ...places.map(p => (p.find(s => s.item === last) ?? p[0]!).item)])]
  // @spec ECO-PACE-026
  test('takes at most a quarter longer up to the last step of Supercomputer', () => {
    expect(later({ first: order('') })).toBeLessThanOrEqual(0.25)
  })
  // @spec ECO-PACE-020
  test.each(places.at(-1)!.map(s => s.item))('so does going straight for %s', item => {
    expect(later({ first: way(networks, item), prefer: [item] })).toBeLessThanOrEqual(0.25)
  })
  // @spec ECO-PACE-026
  test.each(places.flat().map(s => s.item))('leaving out %s delays the last step of Supercomputer by at least a tenth, or as the design allows', without => {
    // Leaving out the second skill of a place is compared with a player who takes that one.
    const usual = { first: order(without), prefer: [without] }
    expect(later({ ...usual, without }, dawn(usual))).toBeGreaterThanOrEqual(least(without))
  })
})
