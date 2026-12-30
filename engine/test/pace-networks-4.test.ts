import { expect, test } from 'vitest'
import { fixed as networks } from './fixed-support'
import { longer, networker, networking } from './pace-networks-support'

const skills = networks.tree.at(-1)!.places.flatMap(p => p.map((s, i) => [s.item, i ? s.item : p[0]!.item === s.item && p.length > 1 ? s.item : undefined] as const))
// @spec ECO-PACE-018
test.each(skills)('for a player who learns Networking first, leaving out %s makes the era at least a tenth longer', (without, last) => {
  expect(longer({ first: networking('jobs', last), without }, networker(last))).toBeGreaterThanOrEqual(0.1)
})
// @spec ECO-PACE-019
test.each(['jobs', 'links'] as const)('learning Networking first, beginning with its path for %s, takes at most a quarter longer', path => {
  expect(longer({ first: networking(path) })).toBeLessThanOrEqual(0.25)
})
