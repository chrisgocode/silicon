import { describe, expect, test } from 'vitest'
import { best2, best3, best4, play2, play3, play4, published } from './pace-support'
import { gentle } from './gentle-support'
import { names } from './skills-support'

const last = names.at(-1)!
describe.each(gentle.tree.slice(2, 4).map(b => [b.branch, b] as const))('%s first', (first, { places }) => {
  // Each place with one of its skills. Only the last ones have two.
  const games = new Map<string, number>(), day = (prefer?: string) => {
    const key = prefer ?? ''
    if (!games.has(key)) games.set(key, play4({ first, ...(prefer ? { prefer } : {}) }).reached[last] ?? Infinity)
    return games.get(key)!
  }
  // @spec ECO-PACE-011
  test('takes at most a quarter longer', () => {
    const { learned, reached } = play4({ first }), order = Object.entries(learned).sort(([, a], [, b]) => a - b).map(([item]) => item)
    const branch = [...new Set([gentle.planSkill, ...places.map(p => p[0]!.item)])]
    expect(order.slice(0, branch.length)).toEqual(branch)
    expect(order.length).toBeGreaterThan(branch.length)
    expect(reached[last]! / best4().reached[last]!).toBeLessThanOrEqual(1.25)
  })
  // @spec ECO-PACE-010
  test.each(places.flatMap(p => p.map(s => [s.item, p.indexOf(s) ? s.item : undefined] as const)))('leaving out %s delays the last stage by at least a tenth', (without, prefer) => {
    // Its Insights stay unspent and the places below it stay open, or leaving it out would cost more than this one skill.
    const game = play4({ first, without, ...(prefer ? { prefer } : {}) }), order = Object.keys(game.learned)
    expect(order).not.toContain(without)
    // One that only shortens its interval goes with it.
    const kinds = (item: string) => places.flat().find(s => s.item === item)!.effects.map(e => e.raises).filter(r => r === 'orders' || r === 'autoOverclock'), depth = places.findIndex(p => p.some(s => s.item === without))
    for (const [i, [skill]] of places.entries()) if (i !== depth) expect(order.includes(skill!.item), skill!.item).toBe(!(i > depth && kinds(skill!.item).some(k => kinds(without).includes(k))))
    expect((game.reached[last] ?? Infinity) / day(prefer)).toBeGreaterThanOrEqual(1.1)
  })
})

describe.each([
  ['machines.2', best2, (at: number) => play2(undefined, { move: { at, to: published('machines.4') } })],
  ['machines.3', best3, (at: number) => play3({ move: { at, to: published('machines.4') } })]
] as const)('moving from %s to machines.4', (_from, best, move) => {
  // The move happens in the middle of each eighth of the era.
  // @spec ECO-PACE-012
  test.each([1, 2, 3, 4, 5, 6, 7, 8])('at moment %i of 8 it makes the next stage no later', i => {
    const stay = best().reached, at = Math.floor(stay[last]! * (i - 0.5) / 8), next = names.find(n => stay[n]! > at)!, moved = move(at)
    expect(moved.reached[next]).toBeLessThanOrEqual(stay[next]!)
    expect(Object.keys(moved.learned).length).toBeGreaterThan(0) // It really moved.
  })
})

describe('a player who learns Automation first', () => {
  // @spec ECO-PACE-013
  test('finds something to buy on at least nine of ten visits after the first day', () => {
    const { visits, learned } = play4({ first: 'automation' }), later = visits.filter(v => v.at > 86_400)
    expect(Object.keys(learned)).toContain('orders')
    expect(later.length).toBeGreaterThan(10)
    expect(later.filter(v => v.affordable).length / later.length).toBeGreaterThanOrEqual(0.9)
  })
})
