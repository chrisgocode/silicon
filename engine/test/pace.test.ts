import { readFileSync } from 'node:fs'
import { URL } from 'node:url'
import { describe, expect, test } from 'vitest'
import { players, simulate } from '../balance/simulator'
import { createEngine, type Engine } from '../src/index'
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
