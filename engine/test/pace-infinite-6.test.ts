import { expect, test } from 'vitest'
import { DAY, HOUR, LAST, calendars, era, play } from './pace-infinite-support'

const had = (k: number) => { const g = era(k); return { ...g, end: g.start + g.seconds, first: [...Object.values(g.bought).map(t => Math.min(...t)), ...Object.values(g.breakthroughs)], over: [...Object.values(g.steps), ...Object.values(g.reached), ...g.universes.flatMap(u => u.done ?? [])] } }
const longest = (all: number[], start: number, end: number) => { const t = [start, ...all.filter(x => x > start && x < end), end].sort((a, b) => a - b); return Math.max(...t.slice(1).map((x, i) => x - t[i]!)) / HOUR }
// @spec ECO-PACE-055
test('it takes eight to eleven days', () => {
  for (const k of calendars.keys()) { const days = era(k).seconds / DAY; expect(days).toBeGreaterThanOrEqual(8); expect(days).toBeLessThanOrEqual(11) }
})
// @spec ECO-PACE-056
test('every day brings ten different purchases, and something new is never far', () => {
  for (const k of calendars.keys()) {
    const { start, end, bought, first, over } = had(k), owned = new Set(Object.keys(bought).filter(id => ['core', 'memory', 'supply', 'link'].includes(id) || Math.min(...bought[id]!) < start + 60))
    const news = Object.entries(bought).filter(([id]) => !owned.has(id)).map(([, t]) => Math.min(...t)).concat(first.filter(t => !Object.values(bought).some(b => Math.min(...b) === t)))
    expect(longest(news, start, end)).toBeLessThanOrEqual(24)
    expect(longest([...news, ...over], start, end)).toBeLessThanOrEqual(13)
    for (let day = start; day + DAY <= end; day += DAY) expect(Object.values(bought).filter(l => l.some(t => t >= day && t < day + DAY)).length).toBeGreaterThanOrEqual(10)
  }
})
// @spec ECO-PACE-059
test('a universe moves while the player looks, ends within thirty hours, and the first star is nearly full at the ending', () => {
  for (const k of calendars.keys()) {
    const { end, state, universes } = had(k), next = play({ shift: calendars[k]!, state: structuredClone(state), until: 'star.1', days: state.tick / DAY + 6 })
    expect(state.universes!.stars[0]!.lit.length).toBeGreaterThanOrEqual(9); expect(next.stars[1]! - end).toBeLessThanOrEqual(4 * DAY)
    const done = new Map([...universes, ...next.universes].filter(u => u.done).map(u => [u.number, u.done!]))
    for (const u of universes) if (done.has(u.number)) expect(done.get(u.number)! - u.begun, `universe ${u.number}`).toBeLessThanOrEqual(30 * HOUR)
  }
  // The first one of the second star has its first three ages behind it before the player puts the phone away.
  const full = play({ state: structuredClone(era(0).state), until: 'star.1', days: era(0).state.tick / DAY + 6 }).state
  for (const u of play({ state: full, until: 'none', days: (full.tick + 180) / DAY }).state.universes!.running) if (u.star === 2 && u.number === 16) expect(BigInt(u.done) * 1_000_000n).toBeGreaterThan(BigInt(u.size))
  expect(era(0).steps[LAST]).toBeDefined()
})
