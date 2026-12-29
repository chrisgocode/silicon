import { describe, expect, test } from 'vitest'
import { players, simulate, wish } from '../balance/simulator'
import { createEngine, type Engine } from '../src/index'
import * as D from './designs-support'
import { machines, names } from './machines-support'
import { best, best2, best4, play, published } from './pace-support'
import { gentle } from './gentle-support'
import { list, steps } from './skills-support'
import { bytes, canonical, text } from './support'

const HOUR = 3600, DAY = 24 * HOUR, last = names.at(-1)!

describe('the balance simulator', () => {
  // @spec ECO-PACE-001
  test('sends the published bytes to the shipped engine and reads the stages from its answers', () => {
    const real = createEngine(), sent: string[] = [], unlocked = new Map<string, number>()
    const engine: Engine = {
      describe: real.describe, quote: input => { sent.push(text(input)); return real.quote(input) },
      evaluate: input => {
        sent.push(text(input))
        const answer = real.evaluate(input), r = JSON.parse(text(answer))
        for (const u of r.state?.unlocks ?? []) unlocked.set(u.feature, u.tick)
        return answer
      }
    }
    const catalog = published(), reached = simulate({ engine, catalog, player: players.regular, days: 1 })
    expect(sent.length).toBeGreaterThan(0)
    for (const input of sent) expect(input.includes(`"catalog":${text(catalog)}`)).toBe(true)
    expect(reached).toEqual(Object.fromEntries(unlocked))
  })
  // Another catalog gives another pace, so no number of machines.1 is written into the simulator.
  // @spec ECO-PACE-001
  test('follows the catalog it is given', () => {
    const slow = { ...machines, stages: machines.stages.map((s, i) => i === 1 ? { ...s, operations: '100000' } : s) }
    const run = (catalog: Uint8Array) => simulate({ engine: createEngine(), catalog, player: players.regular, days: 1 }).register!
    expect(run(bytes(canonical(slow)))).toBeGreaterThan(run(published()))
  })
})

describe('the pace of machines.1', () => {
  // @spec ECO-PACE-002
  test('a regular player meets a new stage in the first two hours, on the first day and before the fifth day', () => {
    // Every machine passes the first two stages within minutes, so only stages of this era count.
    const reached = play(5), times = names.slice(2).map(s => reached[s]).filter(t => t !== undefined)
    const early = times.filter(t => t <= 2 * HOUR), first = times.filter(t => t > 2 * HOUR && t <= DAY), later = times.filter(t => t > DAY && t <= 4 * DAY)
    expect(early.length).toBeGreaterThan(0)
    expect(first.length).toBeGreaterThan(0)
    expect(later.length).toBeGreaterThan(0)
  })
  // @spec ECO-PACE-003
  test.each([...machines.upgrades.map(u => u.item), 'cooler', 'lowPower', 'pipelining', 'plan'])('leaving out %s delays the last stage by at least a tenth', without => {
    const end = best()[last]!, reached = play(30, without)[last] ?? Infinity
    expect(end).toBeGreaterThan(0)
    expect(reached / end).toBeGreaterThanOrEqual(1.1)
  })
})

describe('the pace of machines.2', () => {
  // @spec ECO-PACE-002
  test('a regular player meets a new stage in the first two hours, on the first day and before the fifth day', () => {
    const times = D.names.slice(2).map(s => best2().reached[s]).filter(t => t !== undefined)
    expect(times.filter(t => t <= 2 * HOUR).length).toBeGreaterThan(0)
    expect(times.filter(t => t > 2 * HOUR && t <= DAY).length).toBeGreaterThan(0)
    expect(times.filter(t => t > DAY && t <= 4 * DAY).length).toBeGreaterThan(0)
  })
  // pace-choices-1 to -4 leave out one choice at a time.
  // @spec ECO-PACE-005
  test('there are ten different things to buy on every day, and never two days without a new one', () => {
    const { reached, bought } = best2(), end = reached[last]!, days = Math.ceil(end / DAY), known = new Set([...D.designs.parts, ...D.designs.upgrades, ...D.designs.designs].map(x => x.item))
    expect(days).toBeGreaterThan(1)
    for (const item of Object.keys(bought)) expect(known, item).toContain(item) // Projects do not count.
    for (let day = 0; day < days; day++) expect(Object.values(bought).filter(times => times.some(t => t >= day * DAY && t < (day + 1) * DAY)).length, `day ${day + 1}`).toBeGreaterThanOrEqual(10)
    const fresh = [...Object.values(bought).map(times => Math.min(...times)), end].filter(t => t <= end).sort((a, b) => a - b)
    for (const [i, t] of fresh.entries()) expect(t - (fresh[i - 1] ?? 0)).toBeLessThanOrEqual(2 * DAY)
  })
})

describe('the pace of machines.4', () => {
  const items = [...gentle.parts, ...gentle.upgrades, ...gentle.designs].map(x => x.item)
  // @spec ECO-PACE-007
  test('a regular player meets a new stage in the first two hours, on the first day and before the fifth day', () => {
    const times = names.slice(2).map(s => best4().reached[s]).filter(t => t !== undefined)
    expect(times.filter(t => t <= 2 * HOUR).length).toBeGreaterThan(0)
    expect(times.filter(t => t > 2 * HOUR && t <= DAY).length).toBeGreaterThan(0)
    expect(times.filter(t => t > DAY && t <= 4 * DAY).length).toBeGreaterThan(0)
  })
  // @spec ECO-PACE-007
  test('the regular player learns the lowest place first, then in the order of the list, as soon as the Insights suffice', () => {
    const { learned, steps: seen, visits } = best4(), depth = Math.max(...gentle.tree.map(b => b.places.length)), wanted = Array.from({ length: depth }, (_, i) => gentle.tree.map(b => b.places[i]![0]!)).flat()
    const order = Object.entries(learned).sort(([, a], [, b]) => a - b).map(([item]) => item)
    expect(order.length).toBeGreaterThan(10)
    // Several at one moment have no order of their own.
    expect(new Set(order)).toEqual(new Set(wanted.slice(0, order.length).map(s => s.item)))
    let spent = 0
    for (const { item, cost } of wanted.slice(0, order.length)) {
      spent += cost
      let earned = 0
      const enough = steps(gentle).filter(s => seen[s.id] !== undefined).sort((a, b) => seen[a.id]! - seen[b.id]!).find(s => (earned += s.insights) >= spent)!
      expect(learned[item]!, item).toBeGreaterThanOrEqual(seen[enough.id]!)
      // During that visit, or at the start of the next one.
      expect(learned[item]!, item).toBeLessThanOrEqual((visits.find(v => v.at >= seen[enough.id]!)?.at ?? best4().reached[last]!) + 5)
    }
  })
  // @spec ECO-PACE-008
  test('there are ten different things on every day, and never more than 36 hours without a new one', () => {
    const { reached, bought, learned } = best4(), end = reached[last]!, days = Math.ceil(end / DAY)
    expect(days).toBeGreaterThan(1)
    for (const item of Object.keys(bought)) expect(items).toContain(item) // Projects and skills do not count here.
    for (let day = 0; day < days; day++) expect(Object.values(bought).filter(times => times.some(t => t >= day * DAY && t < (day + 1) * DAY)).length, `day ${day + 1}`).toBeGreaterThanOrEqual(10)
    expect(Object.keys(learned).length).toBeGreaterThan(10)
    const fresh = [...Object.values(bought).map(times => Math.min(...times)), ...Object.values(learned), end].filter(t => t <= end).sort((a, b) => a - b)
    for (const [i, t] of fresh.entries()) expect(t - (fresh[i - 1] ?? 0)).toBeLessThanOrEqual(36 * HOUR)
    expect(Object.keys(learned).every(k => list.some(s => s.item === k))).toBe(true)
  })
})

describe('the scripted player under rule 3', () => {
  const plain = (more: (c: typeof D.designs) => void = () => {}) => D.edited(c => { c.milestones = [1000]; c.designs = []; more(c) })
  // @spec ECO-PACE-006
  test('saves for the next doubling of a part', () => {
    const s = D.at('logicGate', { cores: 23, memory: 19 })
    expect(wish(plain(), s)).toBe('memory') // 10,830 Cycles instead of 21,160 for the same gain
    expect(wish(plain(c => { c.milestones = [25] }), s)).toBe('core') // Two more double all 25.
  })
  // @spec ECO-PACE-006
  test('saves for the parts of a closed design together with the design', () => {
    const s = D.at('logicGate', { cores: 9, memory: 10 }), copper = { ...D.designs.designs[0]!, needs: [{ item: 'core' as const, count: 10 }] }
    expect(wish(plain(), s)).toBe('memory') // 3,000 Cycles instead of 3,240
    expect(wish(plain(c => { c.designs = [copper] }), s)).toBe('core') // The tenth core opens Copper wiring.
    expect(wish(plain(c => { c.designs = [copper] }), { ...s, cores: 10 })).toBe('copper')
  })
})
