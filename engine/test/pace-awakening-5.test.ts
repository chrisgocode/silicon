import { describe, expect, test } from 'vitest'
import { awake, calendars, DAY, era, HOUR, longer } from './pace-awakening-support'

const second = 'autonomousFactory.1', { kinds } = awake.companions!
describe('what the regular player does with companions', () => {
  // @spec ECO-PACE-038, ECO-PACE-040
  test('lessons matter by a tenth, and without any companion the era takes at most 3.75 times as long', () => {
    expect(longer({ lessons: false })).toBeGreaterThanOrEqual(0.1)
    // The new Breakthrough makes companions stronger, so nobody without any would take it.
    expect(longer({ companions: false, second: 'errorFree' })).toBeLessThanOrEqual(2.75)
  })
  // @spec ECO-PACE-039
  test('whoever the player trains first, the era takes about as long', () => {
    const all = kinds.map(k => longer({ favorite: k.item }))
    expect((1 + Math.max(...all)) / (1 + Math.min(...all)) - 1).toBeLessThanOrEqual(0.1)
  })
  // @spec ECO-PACE-041
  test('the second Breakthrough matters by a tenth, and none is much better than another', () => {
    // The regular player took the first of the list at the first Challenge.
    const all = ['joinedMinds', 'stacked', 'errorFree'].map(item => longer({ second: item }, second))
    expect((1 + longer({ second: 'none' }, second)) / (1 + Math.max(...all)) - 1).toBeGreaterThanOrEqual(0.1)
    expect((1 + Math.max(...all)) / (1 + Math.min(...all)) - 1).toBeLessThanOrEqual(0.1)
  })
})
describe('the calendar of the era', () => {
  const had = (k: number) => { const { start, bought, companions, pairs, breakthroughs, steps, reached, seconds } = era(k); return { start, end: start + seconds, bought, first: [...Object.values(bought).map(t => Math.min(...t)), ...Object.values(companions), ...Object.values(pairs), ...Object.values(breakthroughs)], steps: [...Object.values(steps), ...Object.values(reached)] } }
  // @spec ECO-PACE-032
  test('it takes 10 to 14 days', () => {
    for (const k of calendars.keys()) { const days = era(k).seconds / DAY; expect(days).toBeGreaterThanOrEqual(10); expect(days).toBeLessThanOrEqual(14) }
  })
  // @spec ECO-PACE-033
  test('every day brings ten different purchases, and something new is never far', () => {
    for (const k of calendars.keys()) {
      const { start, end, bought, first, steps } = had(k), owned = new Set(Object.keys(bought).filter(id => ['core', 'memory', 'supply', 'link'].includes(id) || Math.min(...bought[id]!) < start + 60))
      const longest = (all: number[]) => { const t = [start, ...all.filter(x => x > start && x < end), end].sort((a, b) => a - b); return Math.max(...t.slice(1).map((x, i) => x - t[i]!)) / HOUR }
      const news = Object.entries(bought).filter(([id]) => !owned.has(id)).map(([, t]) => Math.min(...t)).concat(first.filter(t => !Object.values(bought).some(b => Math.min(...b) === t)))
      expect(longest(news)).toBeLessThanOrEqual(24)
      expect(longest([...news, ...steps])).toBeLessThanOrEqual(12)
      for (let day = start; day + DAY <= end; day += DAY) expect(Object.values(bought).filter(l => l.some(t => t >= day && t < day + DAY)).length).toBeGreaterThanOrEqual(10)
    }
  })
})
