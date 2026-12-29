import { readFileSync } from 'node:fs'
import { URL } from 'node:url'
import { describe, expect, test } from 'vitest'
import { gentle } from './gentle-support'
import { referenceEngine } from './reference'
import { at, act, after, attempt, buying, edited, inputOf, list, present, rich, skillOf, skills, steps, wait } from './skills-support'
import * as D from './designs-support'
import { bytes, canonical, engine, parse } from './support'

const upgrade = (c: typeof skills, item: string) => c.upgrades.find(u => u.item === item)!
/** Clock speed compounds with 2% for each level, and Bandwidth adds up as always. */
const two = edited(c => { Object.assign(upgrade(c, 'clock'), { compounds: true, bonus: 200, growth: 13, limit: 1000 }) })
/** Enough for level 1,000 at every stage. It costs about 10^114 times the first. */
const wealthy = '9' + '0'.repeat(170)
const owns = (level: number, bonus: number, item = 'clock') => at('register', { cycles: wealthy, cores: 10, memory: 10, upgrades: [{ item, level, bonus }] })
const buy = (state: ReturnType<typeof at>, item: string, levels: number, catalog = two) => act({ kind: 'buy', item, levels, quotedCost: buying(state, item, levels, catalog).price })
const clock = (s: ReturnType<typeof at>) => s.upgrades.find(u => u.item === 'clock')

describe('levels that compound', () => {
  // Pins the formula by hand: 10,200, 10,404, 10,612 (from 10,612.08), 10,824 (from 10,824.24).
  // @spec ECO-COMP-001
  test('multiply what the levels before them gave and drop the fraction of a point', () => {
    let s = at('register', { cycles: rich, cores: 10, memory: 10 })
    for (const points of [200, 404, 612, 824]) { s = after([buy(s, 'clock', 1)], { state: s, catalog: two }); expect(clock(s)!.bonus).toBe(points) }
  })
  // @spec ECO-COMP-003
  test.each([[1, 29], [10, 20], [7, 23]])('give the same in pieces of %i and %i', (a, b) => {
    const s = at('register', { cycles: rich, cores: 10, memory: 10 }), first = after([buy(s, 'clock', a)], { state: s, catalog: two })
    expect(clock(after([buy(first, 'clock', b)], { state: first, catalog: two }))).toEqual(clock(after([buy(s, 'clock', a + b)], { state: s, catalog: two })))
  })
  // @spec ECO-COMP-002
  test('leave an upgrade alone that adds up', () => {
    const s = owns(4, 4000, 'bandwidth')
    expect(after([buy(s, 'bandwidth', 3)], { state: s, catalog: two }).upgrades).toEqual([{ item: 'bandwidth', level: 7, bonus: 7000 }])
  })
  // Level 60 gives 22,810 points by itself. Sixty old levels gave 60,000, and level 99 is the first one to give that much: 7.1 times instead of 7.
  // @spec ECO-COMP-004
  test('give a save the levels that its points are worth', () => {
    const old = after([wait(0)], { state: owns(60, 60_000), catalog: two }), weak = after([wait(0)], { state: owns(60, 5), catalog: two })
    const levels = (n: number) => clock(after([buy(at('register', { cycles: wealthy, cores: 10, memory: 10 }), 'clock', n)], { state: at('register', { cycles: wealthy, cores: 10, memory: 10 }), catalog: two }))!
    expect(clock(old)).toEqual(levels(99))
    expect(levels(98).bonus).toBeLessThan(60_000)
    expect(levels(99).bonus).toBeGreaterThanOrEqual(60_000)
    expect(clock(after([wait(0)], { state: old, catalog: two }))).toEqual(clock(old))
    expect(clock(weak)!.bonus).toBeGreaterThan(22_700)
    expect(clock(weak)!.bonus).toBeLessThanOrEqual(22_810)
    expect(clock(weak)!.level).toBe(60)
    expect(clock(after([wait(0)], { state: owns(900, 9e12), catalog: two }))).toEqual({ item: 'clock', level: 1000, bonus: 9e12 })
  })
  // @spec ECO-COMP-004
  test('hold for a save that comes from rule 3', () => {
    const s = D.at('register', { upgrades: [{ item: 'clock', level: 100, bonus: 7 }] }), moved = after([wait(0)], { state: s, catalog: two }), direct = after([wait(0)], { state: owns(100, 7), catalog: two })
    expect(clock(moved)).toEqual(clock(direct))
  })
  // @spec ECO-COMP-001
  test('every level raises production, however many there are', () => {
    let s = at('supercomputer', { cycles: wealthy, cores: 1e6, memory: 1e6, supplies: 1e6, upgrades: [{ item: 'clock', level: 990, bonus: 3_000_000_000_000 }] })
    for (let i = 0; i < 10; i++) {
      const next = after([buy(s, 'clock', 1)], { state: s, catalog: two })
      expect(BigInt(present(next, two).rates.operationsMilli)).toBeGreaterThan(BigInt(present(s, two).rates.operationsMilli)); s = next
    }
  })
  // @spec ECO-COMP-005
  test.each([
    ['seconds away', edited(c => { upgrade(c, 'cooler').compounds = true })], ['seconds of Overclock', edited(c => { upgrade(c, 'capacitor').compounds = true })],
    ['points off part prices', edited(c => { Object.assign(upgrade(c, 'clock'), { raises: 'partPrices', bonus: 5, compounds: true }) })],
    ['points off research time', edited(c => { Object.assign(upgrade(c, 'clock'), { raises: 'researchTime', bonus: 5, compounds: true }) })],
    ['a field that says no', edited(c => { Object.assign(upgrade(c, 'clock'), { compounds: false }) })]
  ])('are refused for %s', (_, catalog) => {
    expect(attempt([wait(0)], { catalog })).toEqual({ result: 'fault', cause: 'malformed' })
  })
  // @spec ECO-COMP-005
  test('are unknown to rule 3', () => {
    const catalog = structuredClone(D.designs); Object.assign(catalog.upgrades[0]!, { compounds: true })
    expect(parse<any>(engine.evaluate(bytes({ ...inputOf([wait(0)]), catalog })))).toEqual({ result: 'fault', cause: 'malformed' })
  })
  // @spec ECO-COMP-001
  test('match the calculator at every height', () => {
    for (const [level, bonus] of [[0, 0], [1, 200], [99, 60_000], [500, 199_000_000], [900, 9]] as const) {
      const s = level ? owns(level, bonus) : at('register', { cycles: rich, cores: 10, memory: 10 }), input = bytes(inputOf([buy(s, 'clock', 37)], { state: s, catalog: two }))
      expect(parse<any>(engine.evaluate(input)).state).toEqual(parse<any>(referenceEngine.evaluate(input)).state)
    }
  })
})

describe('machines.4', () => {
  const file = (path: string) => readFileSync(new URL(`../../${path}`, import.meta.url), 'utf8')
  // @spec ECO-VER-018
  test('the shipped catalog has every number of the design', () => {
    const raw = file('engine/catalogs/machines.4.json'), shipped = JSON.parse(raw)
    expect(raw).toBe(canonical(shipped))
    // The first build whose engine knows levels that compound.
    expect(shipped.minimumBuild).toBeGreaterThanOrEqual(30_000_020)
    expect({ ...shipped, minimumBuild: 1 }).toEqual(gentle)
  })
  // The tables that people approved, read from the design itself.
  // @spec ECO-VER-018
  test('the tests use the numbers of the design', () => {
    const section = file('docs/intent/economy/economy-design.md').split('### Gentler prices\n')[1]!.split('\n### ')[0]!.trim(), number = (t: string) => Number(t.replaceAll(',', '').match(/^\d+/)![0])
    const [upgrades, goals, better] = section.split('\n\n').filter(p => p.startsWith('| ')).map(t => t.split('\n').slice(2).map(l => l.split('|').slice(1, -1).map(x => x.trim())))
    const amount = (t: string) => { const [, lead, power] = t.match(/^([\d.]+) × 10\^(\d+)$/)!, [whole, part = ''] = lead!.split('.'); return whole + part + '0'.repeat(Number(power) - part.length) }
    const now = upgrades!.flatMap(([names, each, growth, limit]) => names!.split(', ').map(name => ({ name, bonus: number(each!), compounds: each!.endsWith('compounds'), growth: number(growth!), limit: number(limit!) })))
    const plain = (c: typeof skills) => c.upgrades.map(({ name, bonus, compounds = false, growth, limit }) => ({ name, bonus, compounds, growth, limit })), byName = (a: { name: string }, b: { name: string }) => a.name < b.name ? -1 : 1
    expect(plain(gentle).filter(u => u.compounds).sort(byName)).toEqual(now.sort(byName))
    expect(plain(gentle).filter(u => !u.compounds)).toEqual(plain(skills).filter(u => !now.some(x => x.name === u.name)))
    const table = goals!.flatMap(([stage, ...cells]) => cells.filter(Boolean).map((c, i) => [`${stage!.toLowerCase()}.${i + 1}`, amount(c)]))
    expect(steps(gentle).filter((s, i) => s.operations !== steps()[i]!.operations).map(s => [s.id, s.operations])).toEqual(table)
    expect(list.filter(s => skillOf(s.item, gentle).effects[0]!.bonus !== s.effects[0]!.bonus).map(s => [s.name, skillOf(s.item, gentle).effects[0]!.bonus])).toEqual(better!.map(([name, bonus]) => [name, number(bonus!)]))
    expect(gentle.parts.map(p => p.limit)).toEqual([1e15, 1e15, 1e15])
  })
})
