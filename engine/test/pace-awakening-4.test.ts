import { expect, test } from 'vitest'
import { awake, before, complete, longer } from './pace-awakening-support'

const { kinds, pairs } = awake.companions!
// @spec ECO-PACE-035
test.each(kinds.map(k => [k.name, k.item, k.from] as const))('without %s, whose lessons go to the others, the era is at least a tenth longer', (_, without, from) => {
  expect(longer({ without }, before(from))).toBeGreaterThanOrEqual(0.1)
})
// @spec ECO-PACE-036, ECO-PACE-037
test.each(pairs.map(p => [p.item, p] as const))('%s is worth a tenth with each result, and neither is much better', (without, pair) => {
  const from = complete(pair), other = longer({ prefer: [pair.results[1]!.item] }, from), none = longer({ without }, from)
  expect(none).toBeGreaterThanOrEqual(0.1)
  expect((1 + none) / (1 + other) - 1).toBeGreaterThanOrEqual(0.1)
  expect(Math.abs(other)).toBeLessThanOrEqual(0.1)
})
