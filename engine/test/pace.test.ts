import { readFileSync } from 'node:fs'
import { URL } from 'node:url'
import { describe, expect, test } from 'vitest'
import { journey, players, simulate, wish } from '../balance/simulator'
import { createEngine, type Engine } from '../src/index'
import * as D from './designs-support'
import { machines, names } from './machines-support'
import { bytes, canonical, text } from './support'

const HOUR = 3600, DAY = 24 * HOUR, last = names.at(-1)!
const published = () => new Uint8Array(readFileSync(new URL('../catalogs/machines.1.json', import.meta.url)))
const play = (days: number, without?: string) => simulate({ engine: createEngine(), catalog: published(), player: players.regular, days, ...(without ? { without } : {}) })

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
    const best = play(30)[last]!, reached = play(30, without)[last] ?? Infinity
    expect(best).toBeGreaterThan(0)
    expect(reached / best).toBeGreaterThanOrEqual(1.1)
  })
})

describe('the pace of machines.2', () => {
  const catalog = () => new Uint8Array(readFileSync(new URL('../catalogs/machines.2.json', import.meta.url)))
  const play = (without?: string) => journey({ engine: createEngine(), catalog: catalog(), player: players.regular, days: 30, ...(without ? { without } : {}) })
  let whole: ReturnType<typeof play> | undefined
  const best = () => whole ??= play()
  // @spec ECO-PACE-002
  test('a regular player meets a new stage in the first two hours, on the first day and before the fifth day', () => {
    const times = D.names.slice(2).map(s => best().reached[s]).filter(t => t !== undefined)
    expect(times.filter(t => t <= 2 * HOUR).length).toBeGreaterThan(0)
    expect(times.filter(t => t > 2 * HOUR && t <= DAY).length).toBeGreaterThan(0)
    expect(times.filter(t => t > DAY && t <= 4 * DAY).length).toBeGreaterThan(0)
  })
  // @spec ECO-PACE-004
  test.each([...D.designs.upgrades.map(u => u.item), ...D.designs.designs.map(d => d.item), ...D.designs.research.map(p => p.feature), 'plan'])('leaving out %s delays the last stage by at least a tenth', without => {
    const end = best().reached[last]!, reached = play(without).reached[last] ?? Infinity
    expect(end).toBeGreaterThan(0)
    expect(reached / end).toBeGreaterThanOrEqual(1.1)
  })
  // @spec ECO-PACE-005
  test('there are ten different things to buy on every day, and never two days without a new one', () => {
    const { reached, bought } = best(), end = reached[last]!, days = Math.ceil(end / DAY), known = new Set([...D.designs.parts, ...D.designs.upgrades, ...D.designs.designs].map(x => x.item))
    expect(days).toBeGreaterThan(1)
    for (const item of Object.keys(bought)) expect(known, item).toContain(item) // Projects do not count.
    for (let day = 0; day < days; day++) expect(Object.values(bought).filter(times => times.some(t => t >= day * DAY && t < (day + 1) * DAY)).length, `day ${day + 1}`).toBeGreaterThanOrEqual(10)
    const fresh = [...Object.values(bought).map(times => Math.min(...times)), end].filter(t => t <= end).sort((a, b) => a - b)
    for (const [i, t] of fresh.entries()) expect(t - (fresh[i - 1] ?? 0)).toBeLessThanOrEqual(2 * DAY)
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
