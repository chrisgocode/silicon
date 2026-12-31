import { expect, test } from 'vitest'
import { ended, stars, vast } from './pace-infinite-support'

const laws = vast.universes!.laws.map(l => l.item), whole = (more: Parameters<typeof stars>[2]) => stars(ended('regular'), 10, more).days.reduce((a, b) => a + b)
// @spec ECO-PACE-062
test('whichever law gets the hearts, ten stars take about as long', () => {
  const all = [whole({}), ...laws.map(l => whole({ hearts: [l] }))]
  expect(Math.max(...all) / Math.min(...all)).toBeLessThanOrEqual(1.1)
})
// @spec ECO-PACE-061
test('a full star and the universes of a star both matter by a tenth for the next one', () => {
  const full = stars(ended('regular'), 3).state, usual = stars(full, 4).days[0]!, slower = (by: bigint, heart = false) => {
    const s = structuredClone(full), u = s.universes!, law = u.laws.find(l => l.item === u.heart)!; s.speed = String(BigInt(s.speed) / by); if (heart) law.hearts--
    return stars(s, 4).days[0]! / usual - 1
  }
  expect(slower(BigInt(vast.universes!.gains.full), true)).toBeGreaterThanOrEqual(0.1); expect(slower(BigInt(vast.universes!.gains.later) ** 15n)).toBeGreaterThanOrEqual(0.1)
})
