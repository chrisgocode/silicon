import { describe, expect, test } from 'vitest'
import { fixed as networks } from './fixed-support'
import { longer } from './pace-networks-support'
import type { NetworksState } from '../src/index'

describe('jobs and Breakthroughs', () => {
  // @spec ECO-PACE-021
  test('a player without jobs needs at least a tenth longer, and at most twice as long', () => {
    const more = longer({ jobs: 'none' })
    expect(more).toBeGreaterThanOrEqual(0.1)
    expect(more).toBeLessThanOrEqual(1)
  })
  // @spec ECO-PACE-021
  test('a player without a Breakthrough needs at least a tenth longer', () => expect(longer({ breakthrough: 'none' })).toBeGreaterThanOrEqual(0.1))
  // @spec ECO-PACE-022
  test.each(['cycles', 'labTime'] as const)('a player who prefers jobs that pay %s needs at most 15% longer', jobs => expect(longer({ jobs })).toBeLessThanOrEqual(0.15))
  // @spec ECO-PACE-023
  test('no Breakthrough is more than a tenth better than another', () => {
    const each = networks.breakthroughs.map(b => 1 + longer({ breakthrough: b.item }))
    expect(each).toHaveLength(3)
    expect(Math.max(...each) / Math.min(...each)).toBeLessThanOrEqual(1.1)
  })
})

describe('the other skill of a choice, from the start of the era', () => {
  const choices = networks.tree.slice(0, 4).map(b => b.places.at(-1)!), others = choices.map(p => p[1]!.item)
  // The player sends the state as it is, so the names inside keep the order of canonical JSON.
  const swapped = (items: string[]) => (state: NetworksState) => ({ prefer: items, state: { ...state, skills: state.skills.map(mine => {
    const place = choices.find(p => p.some(s => s.item === mine.item)), other = place?.find(s => items.includes(s.item))
    return other ? { bonuses: other.effects.map(e => e.bonus), cost: other.cost, item: other.item } : mine
  }) } })
  // @spec ECO-PACE-027
  test.each([...others.map(item => [item, [item]] as const), ['all of them', others] as const])('%s changes the time by at most a tenth', (_, items) => {
    expect(Math.abs(longer(swapped([...items])))).toBeLessThanOrEqual(0.1)
  })
})
