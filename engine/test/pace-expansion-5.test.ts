import { expect, test } from 'vitest'
import { calendars, DAY, era, HOUR } from './pace-expansion-support'

const had = (k: number) => { const { start, bought, breakthroughs, outposts, climbs, steps, reached, seconds } = era(k); return { start, end: start + seconds, bought, outposts, climbs, first: [...Object.values(bought).map(t => Math.min(...t)), ...Object.values(outposts), ...Object.values(breakthroughs)], steps: [...Object.values(steps), ...Object.values(reached)] } }
const longest = (all: number[], start: number, end: number) => { const t = [start, ...all.filter(x => x > start && x < end), end].sort((a, b) => a - b); return Math.max(...t.slice(1).map((x, i) => x - t[i]!)) / HOUR }
// @spec ECO-PACE-045
test('it takes 10 to 14 days', () => {
  for (const k of calendars.keys()) { const days = era(k).seconds / DAY; expect(days).toBeGreaterThanOrEqual(10); expect(days).toBeLessThanOrEqual(14) }
})
// @spec ECO-PACE-046
test('every day brings ten different purchases, and something new is never far', () => {
  for (const k of calendars.keys()) {
    const { start, end, bought, first, steps } = had(k), owned = new Set(Object.keys(bought).filter(id => ['core', 'memory', 'supply', 'link'].includes(id) || Math.min(...bought[id]!) < start + 60))
    const news = Object.entries(bought).filter(([id]) => !owned.has(id)).map(([, t]) => Math.min(...t)).concat(first.filter(t => !Object.values(bought).some(b => Math.min(...b) === t)))
    expect(longest(news, start, end)).toBeLessThanOrEqual(24)
    expect(longest([...news, ...steps], start, end)).toBeLessThanOrEqual(13)
    for (let day = start; day + DAY <= end; day += DAY) expect(Object.values(bought).filter(l => l.some(t => t >= day && t < day + DAY)).length).toBeGreaterThanOrEqual(10)
  }
})
// @spec ECO-PACE-051
test('an outpost races at first, and one of them always climbs before long', () => {
  for (const k of calendars.keys()) {
    const { end, outposts, climbs, steps } = { ...had(k), steps: era(k).steps }
    for (const [item, opened] of Object.entries(outposts)) expect(climbs[item]!.filter(t => t <= opened + 180).length, item).toBeGreaterThanOrEqual(6)
    expect(climbs.orbit![18]!).toBeGreaterThan(steps['lunarGrid.5']!)
    expect(longest(Object.values(climbs).flat(), outposts.orbit!, end)).toBeLessThanOrEqual(16)
  }
})
