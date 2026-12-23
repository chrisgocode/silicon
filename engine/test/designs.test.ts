import { createHash } from 'node:crypto'
import { existsSync, readFileSync } from 'node:fs'
import { URL, fileURLToPath } from 'node:url'
import { describe, expect, test } from 'vitest'
import type { DesignsCatalog, DesignsState, MachinesProposal, MachinesState } from '../src/index'
import { act, after, ask, at, attempt, begin, boost, built, buying, designs, done, edited, gone, inputOf, names, offered, own, planOff, planOn, play, present, reached, rich, take, wait, weak } from './designs-support'
import * as M from './machines-support'
import { beyondOracle, bytes, canonical, engine, foundation, machine, parse, text, unlocked } from './support'

const file = (path: string) => fileURLToPath(new URL(`../../${path}`, import.meta.url))
const stage = (feature: string) => designs.stages.find(s => s.feature === feature)!, fault = (cause: string) => ({ result: 'fault', cause })
/** One second before a threshold at a rate of at least one Operation a second. */
const near = (feature: string, changes: Partial<DesignsState> = {}) => at(names[names.indexOf(feature) - 1], { operations: String(BigInt(stage(feature).operations) - 1n), ...changes })
/** Production at speed 1 in thousandths of an Operation, so tests can state it as a sum of parts. */
const base = (stage: string, changes: Partial<DesignsState>, catalog = designs) => Number(present(at(stage, { speed: '1', ...changes }), catalog).rates.operationsMilli)
const all = { cores: 10, memory: 10, supplies: 10 } // 50 from each part
/** A catalog with one more design that the player already owns. */
const extra = (more: Partial<DesignsCatalog['designs'][number]>) => edited(c => { c.designs.push({ item: 'extra', name: 'Extra', raises: 'production', needs: [{ item: 'core', count: 1 }], baseCost: '1', bonus: 1000, ...more }) })
const extraOwned = (bonus = 1000) => [{ item: 'extra', bonus }]

describe('rule version 3', () => {
  // @spec ECO-VER-007
  test.skipIf(beyondOracle)('an engine with rule 3 still returns the published bytes of both earlier catalogs', () => {
    expect(attempt([wait(1)])).toMatchObject({ result: 'complete' })
    // Pinned here so that rewriting the shared cases cannot hide a change.
    for (const [name, digest] of [['foundation-1', '744f0e47aa63a9699b532d4ff02d6f3b7ac6320cb870f33ba534312083822078'], ['machines-1', '7cd3af31c12a8faf1f9c55b7e7bd7278f534623a69be6981102d99300a60eb02']] as const) {
      const published = readFileSync(file(`engine/corpus/${name}.json`), 'utf8')
      expect(createHash('sha256').update(published).digest('hex'), name).toBe(digest)
      for (const c of JSON.parse(published) as { name: string; call: 'evaluate' | 'quote'; input: string; output: string }[]) expect(text(engine[c.call](bytes(c.input))), c.name).toBe(c.output)
    }
  })
  // @spec ECO-VER-008
  test('a rule 3 save cannot go back', () => {
    expect(attempt([wait(1)], { state: at('register') })).toMatchObject({ result: 'complete' })
    for (const catalog of [foundation, M.machines]) expect(attempt([wait(1)], { state: at('register'), catalog: catalog as never })).toEqual(fault('versionMismatch'))
  })
  // @spec ECO-VER-009
  test('a quote never moves an older save', () => {
    expect(ask(at('register'), { kind: 'overclock' })).toMatchObject({ allowed: true })
    for (const old of [machine(), M.at('register')]) expect(ask(old as never, { kind: 'overclock' })).toEqual(fault('versionMismatch'))
  })
  // @spec ECO-VER-010
  test('the shipped catalog has every number of the design', () => {
    const path = file('engine/catalogs/machines.2.json')
    expect(existsSync(path), 'engine/catalogs/machines.2.json exists').toBe(true)
    const raw = readFileSync(path, 'utf8'), shipped = JSON.parse(raw) as DesignsCatalog
    expect(raw).toBe(canonical(shipped))
    expect({ ...shipped, minimumBuild: 1 }).toEqual(designs)
  })
  // The tables that people approved, read from the design itself.
  // @spec ECO-VER-010
  test('the tests use the numbers of the design', () => {
    const rules = readFileSync(file('docs/intent/economy/economy-design.md'), 'utf8').split('## Designs rules\n')[1]!.split('\n## ')[0]!
    const rows = (heading: string) => rules.split(`### ${heading}\n`)[1]!.split('\n### ')[0]!.split('\n').filter(l => l.startsWith('| ')).map(l => l.split('|').slice(1, -1).map(c => c.trim())).slice(1)
    const amount = (t: string) => {
      const m = t.replaceAll(',', '').match(/^([\d.]+)?(?: × )?(?:10\^(\d+))?( million)?$/)!, [whole = '1', part = ''] = (m[1] ?? '1').split('.')
      return String(BigInt(whole + part) * 10n ** BigInt(Number(m[2] ?? 0) + (m[3] ? 6 : 0) - part.length))
    }
    const from = (name: string) => name === '–' ? undefined : designs.stages.find(s => s.feature.toLowerCase() === name.replace(' ', '').toLowerCase())!.feature
    expect(rows('Upgrades').map(([, name, stage, cost, growth, raises, bonus, limit]) => [name, from(stage!), amount(cost!), Number(growth), raises, Number(amount(bonus!)), Number(limit)]))
      .toEqual(designs.upgrades.map(u => [u.name, u.from, u.baseCost, u.growth, u.raises, u.bonus, u.limit]))
    const section = (raises: string) => ['core', 'operations'].includes(raises) ? 'Compute' : ['memory', 'cycles'].includes(raises) ? 'Memory' : 'Power'
    expect(rows('Upgrades').map(r => r[0])).toEqual(designs.upgrades.map(u => section(u.raises)))
    const PART = { core: 'core', cores: 'core', memory: 'memory', supply: 'supply', supplies: 'supply' } as Record<string, string>
    const needs = (t: string) => t.split(', ').flatMap(piece => { const m = piece.match(/^([\d,.]+(?: million)?) (.+)$/)!; return m[2]!.split(' and ').map(p => `${PART[p]} ${amount(m[1]!)}`) }).sort()
    expect(rows('Designs').map(([name, stage, need, cost, raises, bonus]) => { const m = bonus!.match(/^([\d,]+)(?: for (each|every ([\d,]+)) (?:memory bank|power supply|cores|research level)(?:, at most ([\d,]+))?)?$/)!; return [name, from(stage!), needs(need!), amount(cost!), raises, m.slice(1).map(x => x && /\d/.test(x) ? Number(amount(x.replace('every ', ''))) : x)] }))
      .toEqual(designs.designs.map(d => [d.name, d.from, d.needs.map(n => `${n.item} ${n.count}`).sort(), d.baseCost, d.raises, [d.bonus, d.grows && (d.grows.every === 1 ? 'each' : d.grows.every), d.grows && d.grows.every > 1 ? d.grows.every : undefined, d.grows?.most]]))
    expect(rows('Research and stages').map(([name, stage, cost, takes, raises, bonus, limit]) => [name, from(stage!), amount(cost!.split(' × ')[0]!), cost!.endsWith('²') ? 2 : 1, Number(amount(takes!.split(' × ')[0]!)), raises, Number(amount(bonus!)), Number(amount(limit!))]))
      .toEqual(designs.research.map(p => [p.name, p.from, p.baseCost, p.costPower, p.seconds, p.raises, p.bonusBps, p.limit]))
    // Thresholds and milestones stand in sentences.
    const goals = rules.match(/Their thresholds are (.+) Operations\./)![1]!.split(/, | and /).map(amount), doubles = rules.match(/The catalog lists the numbers at which a part doubles: (.+?)\./)![1]!.split(/(?<!\d), | and |, (?=\d)/).map(t => Number(amount(t)))
    expect(designs.stages.map(s => s.operations)).toEqual(goals)
    expect(designs.milestones).toEqual(doubles)
    // Everything else stays as it was.
    expect(designs.stages.map(s => [s.feature, s.speed, s.prices])).toEqual(M.machines.stages.map(s => [s.feature, s.speed, s.prices]))
    expect([designs.startCycles, designs.awaySeconds, designs.boost, designs.planFrom]).toEqual([M.machines.startCycles, M.machines.awaySeconds, M.machines.boost, M.machines.planFrom])
    expect(designs.parts.map(p => [p.item, p.rate, p.from])).toEqual(M.machines.parts.map(p => [p.item, p.rate, p.from]))
  })
  // @spec ECO-VER-011
  test('a new machine starts small', () => {
    expect(after([])).toEqual({
      stateVersion: 3, tick: 0, cycles: '100', operations: '0', cyclesRemainder: 0, opsRemainder: 0, speed: '1', priceLevel: '1', cores: 1, memory: 1, supplies: 0,
      upgrades: [], designs: [], cooldownUntil: 0, research: [], unlocks: []
    })
  })
})

describe('stages under rule 3', () => {
  // @spec ECO-STAGE-013
  test.each(designs.stages.slice(1).map((s, i) => [s.feature, i + 1] as const))('%s multiplies speed, prices, saved Cycles and the plan, after paying the old rate', (feature, i) => {
    const s = near(feature, { cycles: '100', plan: { order: ['parallelism'], ceiling: '7' }, research: [done('parallelism', 10)] }), r = after([wait(1)], { state: s }), { speed, prices } = designs.stages[i]!
    const earned = BigInt(present(s).rates.cyclesMilli)
    expect(r).toMatchObject({ speed: String(BigInt(s.speed) * BigInt(speed)), priceLevel: String(BigInt(s.priceLevel) * BigInt(prices)), plan: { ceiling: String(7 * prices) } })
    expect(BigInt(r.cycles) * 1000n + BigInt(r.cyclesRemainder)).toBe((100_000n + earned) * BigInt(prices))
    expect(after([wait(1000)], { state: r }).speed).toBe(r.speed) // Its factors apply once.
  })
  // @spec ECO-STAGE-013
  test('several stages on one second follow the catalog, and power arrives with as many supplies as cores', () => {
    const r = play([], { state: at('logicGate', { operations: '7000000', cycles: '10', cores: 3, memory: 3 }) })
    expect(r.effects).toEqual([['unlock', 'register', 'register', 1], ['unlock', 'adder', 'adder', 1], ['grant', 'adder', 'supply', 3]].map(([kind, sourceId, targetId, level], ordinal) => ({ kind, sourceId, targetId, level, ordinal, tick: 0 })))
    expect(r.state).toMatchObject({ speed: '1000', priceLevel: '640', cycles: '6400', supplies: 3 })
    expect(after([wait(1)], { state: near('adder', { cores: 2, supplies: 9 }) }).supplies).toBe(9)
    expect(after([wait(1)], { state: near('adder', { cores: 30 }), catalog: edited(c => { c.parts[2]!.limit = 5 }) }).supplies).toBe(30)
  })
  // @spec ECO-STAGE-013
  test('running research and Overclock keep their terms when a stage arrives', () => {
    const job = { startId: 'j', feature: 'parallelism', level: 1, dueTick: 90, paid: '200', bonusBps: 500 }, on = { startId: 'b', endTick: 10, cyclesBps: 20_000, opsBps: 30_000 }
    expect(after([wait(1)], { state: near('register', { job, boost: on, cooldownUntil: 120 }) })).toMatchObject({ speed: '10', job, boost: on, cooldownUntil: 120 })
  })
})

describe('bonuses', () => {
  // @spec ECO-GAIN-001, ECO-GAIN-002
  test('all parts add up, each with its own rate, doublings and factors, and power counts from Adder', () => {
    expect(base('register', { cores: 10, memory: 4, supplies: 9 })).toBe(70_000)
    expect(base('adder', { cores: 10, memory: 4, supplies: 9 })).toBe(115_000)
    expect(base('adder', { cores: 25, memory: 4, supplies: 9 })).toBe(250_000 + 65_000)
    // Two factors for cores, one for memory and one for power: 50 × 1.5 × 3, 50 × 3 and 50 × 1.4.
    expect(base('computer', { ...all, upgrades: [own('clock', 5)], designs: built('copper', 'refresh'), research: [done('lowPower', 2)] })).toBe(225_000 + 150_000 + 70_000)
    expect(base('register', { cores: 1, memory: 1 }, edited(c => { c.parts[0]!.rate = 7 }))).toBe(12_000)
  })
  // @spec ECO-GAIN-003
  test('the whole product is rounded once, for each rate on its own', () => {
    const s = at('workstation', {
      cores: 1, memory: 1, supplies: 1, speed: '7', upgrades: [own('branch', 1, 333), own('vector', 1, 333), own('prefetch', 1, 777)], designs: [{ item: 'dualSocket', bonus: 1111 }],
      research: [done('parallelism', 1, 333), done('pipelining', 1, 77)], boost: { startId: 'b', endTick: 9, cyclesBps: 21_111, opsBps: 34_567 }
    })
    const shared = 15_000n * 7n * 10_333n * 10_077n
    expect(present(s, weak).rates).toEqual({ operationsMilli: String(shared * 10_333n * 10_333n * 11_111n * 34_567n / 10n ** 24n), cyclesMilli: String(shared * 10_777n * 21_111n / 10n ** 16n) })
    // Nothing is left of an Overclock that has ended.
    expect(present({ ...s, tick: 9 }, weak).rates.cyclesMilli).toBe(String(shared * 10_777n / 10n ** 12n))
  })
  // @spec ECO-GAIN-004
  test('every entry is a factor of its own, and none makes another weaker', () => {
    const s = (more: Partial<DesignsState>) => base('server', { ...all, ...more })
    expect(s({ upgrades: [own('clock', 10), own('balancing', 10)], designs: built('copper', 'carry') })).toBe(50_000 * (2 * 2 * 3 * 3) + 100_000)
    expect(s({ research: [done('parallelism', 10), done('pipelining', 5)], designs: built('mesh', 'fabric') })).toBe(150_000 * 1.5 * 1.3 * 2 * 3)
    // Discounts multiply as well: 40%, 40% and 50% of the price are left.
    const cheap = present(at('server', { designs: built('batch', 'contract', 'scheduler'), research: [done('lithography', 10)] }))
    expect([cheap.partPrices, cheap.researchTime]).toEqual([80_000, 700_000])
    expect([present(at('server')).partPrices, present(at('server')).researchTime]).toEqual([1_000_000, 1_000_000])
  })
  // @spec ECO-GAIN-005
  test('a design that grows with a part follows the number owned, in full steps and up to its highest value', () => {
    const cores = (memory: number) => (base('register', { cores: 10, memory, designs: built('bus') }) - base('register', { cores: 1, memory, designs: [] }) + 5000) / 50_000
    expect(cores(20)).toBe(1.2)
    expect(cores(21)).toBe(1.21)
    expect(cores(200)).toBe(3)
    expect(cores(400)).toBe(3)
    const grid = (cores: number) => base('workstation', { cores, supplies: 10, designs: built('grid') }) - base('workstation', { cores, supplies: 10 })
    expect(grid(9_999)).toBe(0)
    expect(grid(10_000)).toBe(50_000 * 0.015)
    expect(grid(19_999)).toBe(50_000 * 0.015)
    expect(grid(2_000_000)).toBe(50_000 * 2)
    // The bonus of one step is what the save has banked.
    expect(base('register', { cores: 10, memory: 24, designs: [{ item: 'bus', bonus: 250 }] })).toBe(50_000 * 1.6 + 120_000)
  })
  // @spec ECO-GAIN-006
  test('a design that grows with research counts one level more than were finished', () => {
    const of = (...research: DesignsState['research']) => base('workstation', { designs: built('knowledge'), research })
    expect(of()).toBe(15_000 * 1.01)
    expect(of(done('lithography', 3), done('cooling', 4))).toBe(16_200)
    expect(of(done('cooling', 900, 1))).toBe(15_000 * 10.01) // It has no highest value.
  })
  // @spec ECO-GAIN-007
  test('a design for levels strengthens the points of upgrades and nothing else', () => {
    const s = at('server', { ...all, speed: '1', upgrades: [own('clock', 10), own('cooler', 2), own('capacitor', 2), own('voltage', 10), own('standby', 5)], research: [done('parallelism', 2)] }), plain = present(s), better = present({ ...s, designs: built('process') })
    expect(plain.rates.operationsMilli).toBe('220000')
    expect(Number(better.rates.operationsMilli)).toBeCloseTo((50_000 * 2.1 + 100_000) * 1.1, 6)
    expect([plain.overclock, better.overclock]).toEqual([{ seconds: 40, cyclesBps: 24_000, opsBps: 36_000 }, { seconds: 40, cyclesBps: 24_400, opsBps: 36_600 }])
    expect(Number(better.away.rates.operationsMilli) / Number(better.rates.operationsMilli)).toBeCloseTo(1.11, 9)
    expect(better.away.seconds).toBe(plain.away.seconds)
    expect(base('workstation', { ...all, designs: built('copper', 'process') })).toBe(250_000) // Designs do not strengthen designs.
    // The same factor without rounding: 333 points become 366.3.
    expect(base('workstation', { cores: 100_000, memory: 1, supplies: 1, upgrades: [own('clock', 1, 333)], designs: [{ item: 'process', bonus: 1000 }] }, weak)).toBe(33_172_170_000) // 100,000 × 5 × 64 × 1.03663, and 10 from the others
    // Points that come off never grow, so no discount can reach the whole price.
    const discount = edited(c => { c.upgrades[0]!.raises = 'partPrices' })
    expect(present(at('server', { upgrades: [own('clock', 2, 4000)], designs: built('process') }), discount).partPrices).toBe(600_000)
  })
  // @spec ECO-GAIN-008
  test.each(designs.milestones.map((n, i) => [n, i] as const))('a part doubles at %i, whatever brought it there', (n, i) => {
    const of = (cores: number) => base('register', { cores, memory: 1 }) - 5000
    expect(of(n - 1)).toBe((n - 1) * 5000 * 2 ** i)
    expect(of(n)).toBe(n * 5000 * 2 ** (i + 1))
    // Supplies that a stage gives count as well.
    if (n > 2500) return
    const given = after([wait(1)], { state: near('adder', { cores: n }) })
    expect(given.supplies).toBe(n)
    expect(present(given).shares.map(s => s.item === 'supply' ? s.bps : 0)[2]).toBe(present(given).shares[0]!.bps)
  })
  // @spec ECO-GAIN-009, ECO-GAIN-010
  test('bonuses for time away count then, and only then', () => {
    const s = at('server', { upgrades: [own('standby', 5)], designs: built('sleep', 'nightShift'), research: [done('cooling', 4)] }), rate = 15n * BigInt(s.speed)
    const made = (events: M.MachinesEvent[]) => BigInt(after(events, { state: s }).operations) - BigInt(s.operations)
    expect(made([wait(100)])).toBe(100n * rate)
    expect(made([gone(100)])).toBe(100n * rate * 11n * 14n * 15n * 12n / 10_000n)
    expect(made([gone(8000)])).toBe(7200n * rate * 11n * 14n * 15n * 12n / 10_000n)
    expect(BigInt(after([gone(100)], { state: s }).cycles)).toBe(100n * rate * 11n * 14n * 15n * 12n / 10_000n)
    expect(present(s)).toMatchObject({ rates: { operationsMilli: String(rate * 1000n) }, away: { rates: { operationsMilli: String(rate * 2772n / 1n * 1000n / 1000n), cyclesMilli: String(rate * 2772n) } } })
    // One floor for the whole product: 15.0 × 1.0333 × 1.0333 thousandths.
    const small = at('workstation', { speed: '1', upgrades: [own('standby', 1, 333), own('branch', 1, 333)] })
    expect(after([gone(1)], { state: small, catalog: weak })).toMatchObject({ opsRemainder: Number(15_000n * 10_333n * 10_333n / 10n ** 8n % 1000n), cyclesRemainder: 499 })
  })
  // @spec ECO-GAIN-011
  test.each(designs.parts.map(p => p.item))('one more %s raises both rates, however lopsided the machine is', item => {
    for (const s of machines(item === 'supply' ? 'adder' : undefined)) {
      const q = buying(s, item)
      for (const of of ['operationsMilli', 'cyclesMilli'] as const) expect(BigInt(q.rates[of]) > BigInt(q.present.rates[of]), `${s.cores} ${s.memory} ${s.supplies}`).toBe(true)
    }
  })
  // @spec ECO-GAIN-012
  test.each([...designs.upgrades.map(u => [u.item, u.raises] as const), ...designs.designs.map(d => [d.item, d.raises] as const), ...designs.research.map(p => [p.feature, p.raises] as const)])('one more of %s improves %s', (item, raises) => {
    const entry = [...designs.upgrades, ...designs.designs].find(x => x.item === item), study = designs.research.find(p => p.feature === item), need = Object.fromEntries((entry && 'needs' in entry ? entry.needs : []).map(n => [n.item, n.count]))
    const list = machines((entry ?? study)!.from).map(s => ({ ...s, cores: Math.max(s.cores, need.core ?? 0), memory: Math.max(s.memory, need.memory ?? 0), supplies: Math.max(s.supplies, need.supply ?? 0), designs: s.designs.filter(d => d.item !== item) }))
    expect(list.length).toBeGreaterThan(3)
    for (const s of list) {
      const q = study ? offered(s, { kind: 'startResearch', item }) : buying(s, item), higher = (pick: (o: typeof q.present) => string | number) => BigInt(pick(q)) > BigInt(pick(q.present)), better = {
        operations: higher(o => o.rates.operationsMilli), cycles: higher(o => o.rates.cyclesMilli), away: higher(o => o.away.rates.operationsMilli) && higher(o => o.away.rates.cyclesMilli), awaySeconds: higher(o => o.away.seconds),
        overclock: higher(o => o.overclock.opsBps) && higher(o => o.overclock.cyclesBps), longer: higher(o => o.overclock.seconds), partPrices: q.partPrices < q.present.partPrices, researchTime: q.researchTime < q.present.researchTime
      }
      const expected = raises === 'operations' ? better.operations : raises === 'cycles' ? better.cycles : raises === 'away' || raises === 'awaySeconds' || raises === 'overclock' || raises === 'partPrices' || raises === 'researchTime' ? better[raises] : raises === 'overclockSeconds' || raises === 'overclockLength' ? better.longer : raises === 'levels' ? Object.values(better).some(Boolean) || !s.upgrades.length : better.operations && better.cycles
      expect(expected, `${item} at ${s.unlocks.length} stages, ${s.cores} ${s.memory} ${s.supplies}`).toBe(true)
    }
  })
  /** Machines at every stage from one on, balanced and lopsided, bare and with nearly everything. */
  function machines(from?: string) {
    return names.slice(from ? names.indexOf(from) : 0).flatMap(name => [[1, 1, 1], [10 ** 11, 1, 1], [1, 1, 10 ** 11], [300, 200, 250]].flatMap(([cores, memory, supplies]) => [false, true].map(full => {
      const open = <T extends { from?: string }>(list: T[]) => full ? list.filter(x => !x.from || names.indexOf(x.from) <= names.indexOf(name)) : []
      return at(name, {
        cycles: rich, cores: cores!, memory: memory!, supplies: names.indexOf(name) >= 2 ? supplies! : 0,
        upgrades: open(designs.upgrades).map(u => own(u.item, u.limit - 1)), designs: built(...open(designs.designs).map(d => d.item)), research: open(designs.research).map(p => done(p.feature, Math.min(p.limit, 60) - 1))
      })
    })))
  }
  // @spec ECO-GAIN-013
  test('the worked example of the design comes out exactly', () => {
    const s = at('processor', { cores: 200, memory: 150, supplies: 120, upgrades: [own('clock', 10)], designs: built('copper', 'refresh', 'bus') }), q = buying(s, 'memory')
    expect(s).toMatchObject({ speed: '100000', priceLevel: '51200' })
    expect(q.present.rates.operationsMilli).toBe('7140000000000')
    expect(q.present.shares).toEqual([{ item: 'core', bps: 8403 }, { item: 'memory', bps: 1260 }, { item: 'supply', bps: 336 }]) // 60,000, 9,000 and 2,400 of 71,400
    expect(q.price).toBe('34560000000')
    expect(BigInt(q.rates.operationsMilli) - BigInt(q.present.rates.operationsMilli)).toBe(30_000_000_000n)
    expect(q.shares.map(p => p.bps)).toEqual([60_240, 9060, 2400].map(x => Math.floor(x * 10_000 / 71_700)))
    expect(buying({ ...s, designs: built('copper', 'refresh', 'bus', 'batch') }, 'memory').price).toBe('13824000000')
  })
})

describe('prices', () => {
  // @spec ECO-COST-001
  test.each([['core', 40n, 'cores'], ['memory', 30n, 'memory'], ['supply', 30n, 'supplies']] as const)('%s costs its base price times the number before, squared', (item, price, field) => {
    const s = at('adder', { [field]: 7 }), cost = (levels: number, off = 10_000n) => { let sum = 0n; for (let n = 7; n < 7 + levels; n++) sum += price * BigInt(n) ** 2n * 640n; return String((sum * off + 9_999n) / 10_000n) }
    for (const levels of [1, 4, 2000]) expect(buying(s, item, levels).price).toBe(cost(levels))
    // Discounts multiply, and what is left is rounded up once for the whole purchase.
    const cheap = { ...s, priceLevel: '1', designs: [{ item: 'batch', bonus: 6000 }], research: [done('lithography', 1, 333)] }, sum = (levels: number) => { let t = 0n; for (let n = 7; n < 7 + levels; n++) t += price * BigInt(n) ** 2n; return t }
    for (const levels of [1, 3]) expect(buying(cheap, item, levels, weak).price).toBe(String((sum(levels) * 4000n * 9667n + 10n ** 8n - 1n) / 10n ** 8n))
    const paid = buying(cheap, item, 3, weak).price, r = after([take(item, 3, paid)], { state: { ...cheap, cycles: rich }, catalog: weak })
    expect(r).toMatchObject({ [field]: 10, cycles: String(BigInt(rich) - BigInt(paid)) })
  })
  // @spec ECO-COST-001
  test('a discount that grows with what is bought counts from the next purchase', () => {
    const c = extra({ raises: 'partPrices', bonus: 100, grows: { with: 'core', every: 1, most: 5000 } }), s = at('register', { cores: 10, priceLevel: '1', designs: extraOwned(100) })
    expect(buying(s, 'core', 2, c).price).toBe(String(Math.ceil(40 * (100 + 121) * 0.9)))
    expect(buying({ ...s, cores: 12 }, 'core', 1, c).price).toBe(String(Math.ceil(40 * 144 * 0.88)))
  })
  // @spec ECO-COST-002
  test.each(designs.upgrades.map(u => [u.item, u] as const))('%s follows its price formula', (item, u) => {
    const s = at('server', { priceLevel: '7' }), one = (n: number) => BigInt(u.baseCost) * BigInt(u.growth) ** BigInt(n - 1) / 10n ** BigInt(n - 1)
    expect(buying(s, item).price).toBe(String(one(1) * 7n))
    expect(buying({ ...s, upgrades: [own(item, 9)] }, item, 3).price).toBe(String((one(10) + one(11) + one(12)) * 7n))
  })
  // @spec ECO-COST-002
  test('a price that is not whole is rounded down before the price level', () => {
    const c = edited(c => { c.upgrades[0]!.baseCost = '15'; c.upgrades[0]!.growth = 13 }) // 15, 19.5, 25.35
    expect(buying(at('register'), 'clock', 3, c).price).toBe(String((15 + 19 + 25) * 8))
  })
  // @spec ECO-COST-003
  test('a design costs its base price at the present price level', () => {
    expect(buying(at('register', { cores: 15 }), 'trench').price).toBe(String(50_000 * 8))
    expect(buying(at(undefined, { cores: 4 }), 'copper').price).toBe('1200')
    expect(after([take('copper', 1, '1200')], { state: at(undefined, { cores: 4, cycles: '1201' }) }).cycles).toBe('1')
  })
  // @spec ECO-COST-004
  test('a stage multiplies every price by its factor, and parts by no more', () => {
    const s = near('computer', { cycles: rich, cores: 1501, memory: 5001, supplies: 601, upgrades: [own('cooler', 7), own('clock', 3)], designs: built('batch'), research: [done('lithography', 3)] }), r = after([wait(1)], { state: s })
    expect(r.priceLevel).toBe(String(BigInt(s.priceLevel) * 80n))
    const price = (s: DesignsState, action: MachinesProposal) => BigInt(offered({ ...s, cycles: rich }, action).price)
    for (const item of ['cooler', 'clock', 'capacitor', 'heatsink', 'trench']) expect(price(r, { kind: 'buy', item, levels: 1 }), item).toBe(price(s, { kind: 'buy', item, levels: 1 }) * 80n)
    expect(price(r, { kind: 'startResearch', item: 'lithography' })).toBe(price(s, { kind: 'startResearch', item: 'lithography' }) * 80n)
    // Rounding up can only make a part a little cheaper than that.
    const small = near('register', { priceLevel: '1', memory: 7, research: [done('lithography', 1, 333)] }), later = after([wait(1)], { state: small, catalog: weak })
    expect([buying(small, 'memory', 1, weak).price, buying(later, 'memory', 1, weak).price]).toEqual(['1422', '11369']) // 1,421.05 and 8 × 1,421.05
  })
  // @spec ECO-COST-005
  test('a billion parts are priced and bought at once', () => {
    const s = at('server', { cycles: rich, designs: built('batch') }), levels = 10 ** 9
    ask(s, { kind: 'overclock' }) // The first call may still be warming up.
    const start = performance.now(), q = offered(s, { kind: 'buy', item: 'core', levels }), asked = performance.now(), r = after([take('core', levels, q.price)], { state: s })
    expect(r.cores).toBe(levels + 1)
    expect(asked - start).toBeLessThan(100)
    expect(performance.now() - asked).toBeLessThan(100)
  })
})

describe('purchases', () => {
  // @spec ECO-PART-021
  test('levels are bought together or not at all, with one effect and up to the last level', () => {
    const s = (cycles: string) => at('logicGate', { cycles }), e = take('core', 3, '560') // 40 + 160 + 360
    expect(attempt([e], { state: s('559') })).toEqual({ result: 'reject', index: 0, reason: 'insufficientCycles' })
    const r = play([e], { state: s('560') })
    expect(r.state).toMatchObject({ cores: 4, cycles: '0' })
    expect(r.effects).toEqual([{ sourceId: e.eventId, kind: 'purchase', targetId: 'core', tick: 0, ordinal: 0, cyclesDelta: '-560', level: 4 }])
    expect(attempt([take('core', 3, '561')], { state: s(rich) })).toEqual({ result: 'reject', index: 0, reason: 'priceChanged' })
    for (const [item, changes] of [['core', { cores: 10 ** 12 - 2 }], ['cooler', { upgrades: [own('cooler', 22)] }], ['clock', { upgrades: [own('clock', 148)] }]] as const) {
      const full = at('processor', { cycles: rich, ...structuredClone(changes) as object })
      expect(ask(full, { kind: 'buy', item, levels: 2 }), item).toMatchObject({ allowed: true })
      expect(ask(full, { kind: 'buy', item, levels: 3 }), item).toEqual({ allowed: false, reason: 'maxLevel' })
    }
  })
  // @spec ECO-PART-021
  test.each(['supply', ...designs.upgrades.map(u => u.item)])('%s is locked until its stage', item => {
    const from = [...designs.parts, ...designs.upgrades].find(x => x.item === item)!.from!
    expect(ask(at(names[names.indexOf(from) - 1]!, { cycles: rich }), { kind: 'buy', item, levels: 1 })).toEqual({ allowed: false, reason: 'locked' })
    expect(ask(at(from, { cycles: rich }), { kind: 'buy', item, levels: 1 })).toMatchObject({ allowed: true })
  })
  // @spec ECO-PART-021
  test('levels keep what they gave when they were bought, in the order of the catalog', () => {
    const weaker = edited(c => { c.upgrades[0]!.bonus = 100 }), s = at('register', { cycles: rich }), pay = (s: DesignsState, item: string, c = designs) => take(item, 1, buying(s, item, 1, c).price)
    const one = after([pay(s, 'bandwidth')], { state: s }), two = after([pay(one, 'clock')], { state: one }), three = after([pay(two, 'clock', weaker)], { state: two, catalog: weaker })
    expect(two.upgrades).toEqual([own('clock', 1), own('bandwidth', 1)])
    expect(three.upgrades[0]).toEqual(own('clock', 2, 1100))
  })
  // @spec ECO-PART-022
  test('a purchase needs at least one whole level of something that exists', () => {
    const s = at('logicGate', { cycles: rich })
    expect(attempt([take('core', 1, '40')], { state: s })).toMatchObject({ result: 'complete' })
    for (const levels of [0, -1]) expect(attempt([take('core', levels, '0')], { state: s }), String(levels)).toEqual(fault('malformed'))
    expect(attempt([take('wing', 1, '1')], { state: s })).toEqual(fault('malformed'))
    expect(attempt([act({ kind: 'buy', item: 'core', quotedCost: '40' } as never)], { state: s })).toEqual(fault('malformed'))
  })
  // @spec ECO-PART-023
  test('a quote says how many levels the balance pays for, up to the limit alone', () => {
    const most = (s: DesignsState, item: string, c = designs) => offered(s, { kind: 'buy', item, levels: 1 }, c).most, exactly = (item: string, levels: number, s: DesignsState) => BigInt(buying(s, item, levels).price)
    for (const levels of [1, 3, 1000, 1001, 123_456_789]) {
      const s = at('server', { designs: built('batch') }), price = exactly('core', levels, s)
      expect(most({ ...s, cycles: String(price) }, 'core')).toBe(levels)
      if (levels > 1) expect(most({ ...s, cycles: String(price - 1n) }, 'core')).toBe(levels - 1)
    }
    expect(most(at('logicGate', { cycles: rich, cores: 5 }), 'core')).toBe(10 ** 12 - 5)
    expect(most(at('processor', { cycles: rich, upgrades: [own('cooler', 20)] }), 'cooler')).toBe(4)
    expect(most(at('register', { cycles: String((1500 + 3000 + 6000) * 8) }), 'clock')).toBe(3)
    expect(most(at('register', { cycles: rich, cores: 15 }), 'trench')).toBe(1)
    expect(offered(at('register', { cycles: rich }), { kind: 'overclock' })).not.toHaveProperty('most')
  })
})

describe('designs', () => {
  const met = (item: string) => { const d = designs.designs.find(d => d.item === item)!, n = (part: string) => d.needs.find(n => n.item === part)?.count; return { cores: n('core') ?? 1, memory: n('memory') ?? 1, supplies: n('supply') ?? (d.from && names.indexOf(d.from) >= 2 ? 1 : 0) } }
  // @spec ECO-DES-001
  test.each(designs.designs.map(d => [d.item, d] as const))('%s is locked until its stage and until every part it needs is there', (item, d) => {
    const locked = { allowed: false, reason: 'locked' }, buy = { kind: 'buy', item, levels: 1 } as const, s = at(d.from, { cycles: rich, ...met(item) })
    expect(ask(s, buy)).toMatchObject({ allowed: true })
    if (d.from) expect(ask(at(names[names.indexOf(d.from) - 1], { cycles: rich, ...met(item) }), buy)).toEqual(locked)
    for (const n of d.needs) expect(ask({ ...s, [({ core: 'cores', memory: 'memory', supply: 'supplies' } as const)[n.item]]: n.count - 1 }, buy), n.item).toEqual(locked)
    expect(attempt([take(item, 1, '0')], { state: { ...s, cores: 1, memory: 1, supplies: 0 } })).toEqual({ result: 'reject', index: 0, reason: 'locked' })
  })
  // @spec ECO-DES-002
  test('a design is bought once with the bonus of the catalog in force', () => {
    const s = at('register', { cycles: rich, cores: 15, memory: 20 }), buy = (item: string, c = designs) => take(item, 1, buying(s, item, 1, c).price), e = buy('trench')
    const r = play([e, buy('copper')], { state: s })
    expect(r.state.designs).toEqual(built('copper', 'trench')) // in catalog order
    expect(r.effects[0]).toEqual({ sourceId: e.eventId, kind: 'purchase', targetId: 'trench', tick: 0, ordinal: 0, cyclesDelta: '-400000', level: 1 })
    const c = edited(c => { c.designs[2]!.bonus = 70 })
    expect(after([buy('bus', c)], { state: s, catalog: c }).designs).toEqual([{ item: 'bus', bonus: 70 }]) // the bonus of one step
  })
  // @spec ECO-DES-003
  test('a second time, or two at once, is one level too many', () => {
    const s = at('register', { cycles: rich, cores: 15 }), last = { allowed: false, reason: 'maxLevel' }
    expect(ask(s, { kind: 'buy', item: 'trench', levels: 1 })).toMatchObject({ allowed: true })
    expect(ask(s, { kind: 'buy', item: 'trench', levels: 2 })).toEqual(last)
    expect(ask({ ...s, designs: built('trench') }, { kind: 'buy', item: 'trench', levels: 1 })).toEqual(last)
    // Even if a later catalog asks for more than the machine has.
    expect(ask({ ...s, designs: built('trench') }, { kind: 'buy', item: 'trench', levels: 1 }, edited(c => { c.designs[3]!.needs[0]!.count = 99 }))).toEqual(last)
  })
})

describe('research under rule 3', () => {
  // @spec ECO-LAB-007
  test.each(designs.research.map(p => [p.feature, p] as const))('%s follows its price formula, its stage and its last level', (item, p) => {
    const s = at(p.from, { cycles: rich, priceLevel: '3', research: [done(item, 3)] }), cost = String(BigInt(p.baseCost) * 4n ** BigInt(p.costPower) * 3n), e = begin(item, cost), r = play([e], { state: s })
    expect(r.state.job).toMatchObject({ startId: e.eventId, feature: item, level: 4, paid: cost, bonusBps: p.bonusBps })
    expect(r.effects).toEqual([{ sourceId: e.eventId, kind: 'jobStarted', targetId: item, tick: 0, ordinal: 0, cyclesDelta: `-${cost}`, level: 4 }])
    if (p.from !== 'logicGate') expect(ask(at(names[names.indexOf(p.from) - 1], { cycles: rich }), { kind: 'startResearch', item })).toEqual({ allowed: false, reason: 'locked' })
    expect(ask({ ...s, research: [done(item, p.limit)] }, { kind: 'startResearch', item })).toEqual({ allowed: false, reason: 'maxLevel' })
    expect(ask({ ...s, research: [done(item, p.limit - 1)], job: r.state.job! }, { kind: 'startResearch', item })).toEqual({ allowed: false, reason: 'maxLevel' })
  })
  // @spec ECO-LAB-007
  test('a finished level banks the bonus it was started with', () => {
    const job = { startId: 'j', feature: 'cooling', level: 3, dueTick: 5, paid: '600', bonusBps: 700 }, r = play([wait(5)], { state: at('workstation', { research: [done('cooling', 2), done('parallelism', 1)], job }) })
    expect(r.state.research).toEqual([done('parallelism', 1), done('cooling', 3, 1700)])
    expect(r.state).not.toHaveProperty('job')
    expect(r.effects).toEqual([{ sourceId: 'j', kind: 'jobFinished', targetId: 'cooling', tick: 5, ordinal: 0, level: 3 }])
  })
  // @spec ECO-LAB-008
  test('a level takes its seconds times its number, less what designs take off, rounded up', () => {
    const s = (more: Partial<DesignsState> = {}) => at('computer', { cycles: rich, tick: 50, research: [done('parallelism', 2)], ...more }), due = (s: DesignsState) => after([begin('parallelism', offered(s, { kind: 'startResearch', item: 'parallelism' }).price)], { state: s }).job!.dueTick
    expect(due(s())).toBe(50 + 540)
    expect(due(s({ designs: built('scheduler') }))).toBe(50 + 378)
    expect(due(s({ designs: [{ item: 'scheduler', bonus: 3333 }] }))).toBe(50 + 361) // 360.018
    // Automatic research is no slower.
    expect(after([planOn(['parallelism'], rich), wait(1)], { state: s({ designs: built('scheduler') }) }).job).toMatchObject({ dueTick: 51 + 378 })
  })
  // @spec ECO-LAB-009
  test('a faster lab shortens what is running', () => {
    const job = { startId: 'j', feature: 'parallelism', level: 1, dueTick: 111, paid: '1', bonusBps: 500 }, s = at('computer', { cycles: rich, tick: 10, cores: 1500, job }), buy = (s: DesignsState, c = designs, item = 'scheduler') => after([take(item, 1, buying(s, item, 1, c).price)], { state: s, catalog: c })
    expect(buy(s).job).toEqual({ ...job, dueTick: 10 + 71 }) // 70.7 of 101 seconds
    expect(buy(s, designs, 'copper').job).toEqual(job)
    // Only the new discount counts, not the ones that were there before: 101 × 0.6 / 0.8.
    const levelled = edited(c => { c.upgrades[0] = { ...c.upgrades[0]!, raises: 'researchTime', bonus: 2000, limit: 4 } })
    expect(buy({ ...s, upgrades: [{ item: 'clock', level: 1, bonus: 2000 }] }, levelled, 'clock').job!.dueTick).toBe(10 + 76)
    // The last second is never lost, so a purchase cannot finish a project by itself.
    expect(buy({ ...s, job: { ...job, dueTick: 11 } }).job!.dueTick).toBe(11)
    // Parts can shorten it too, through a design that grows.
    const grows = extra({ raises: 'researchTime', bonus: 1000, grows: { with: 'core', every: 1000, most: 5000 } })
    expect(buy({ ...s, cores: 1999, designs: extraOwned() }, grows, 'core').job!.dueTick).toBe(10 + 90) // 101 × 0.8 / 0.9 = 89.8
  })
})

describe('research plans under rule 3', () => {
  const s = (changes: Partial<DesignsState> = {}) => at('computer', { priceLevel: '1', speed: '1', ...changes }), starts = (r: ReturnType<typeof play>) => r.effects.filter(e => e.kind === 'jobStarted').map(e => [e.sourceId, e.tick])
  const first = (order: string[], ceiling: string, changes: Partial<DesignsState> = {}) => starts(play([planOn(order, ceiling), wait(1)], { state: s({ cycles: rich, ...changes }) }))[0]?.[0]
  // @spec ECO-PLAN-014
  test('the first possible project of the list starts, and nothing cheaper while it is saved for', () => {
    expect(first(['lowPower', 'parallelism'], '20000')).toBe('repeat.lowPower.1')
    expect(first(['lowPower', 'parallelism'], '19999')).toBe('repeat.parallelism.1')
    expect(first(['pipelining', 'lithography'], rich)).toBe('repeat.lithography.1') // not open yet
    expect(first(['parallelism', 'lithography'], rich, { research: [done('parallelism', 10)] })).toBe('repeat.lithography.1')
    expect(starts(play([planOn(['parallelism'], '400'), wait(400)], { state: s() }))).toEqual([['repeat.parallelism.1', 14], ['repeat.parallelism.2', 194]])
    expect(starts(play([planOn(['lowPower', 'parallelism'], '20000'), wait(1334)], { state: s() }))).toEqual([['repeat.lowPower.1', 1334]])
  })
  // @spec ECO-PLAN-014
  test('a plan replaces the one before, stays while nothing can start, and can be turned off', () => {
    expect(starts(play([planOn(['parallelism'], '200')], { state: s({ cycles: rich }) }))).toEqual([]) // The first check comes a second later.
    expect(after([planOn(['parallelism'], '200'), planOn(['lowPower'], '70000')], { state: s() }).plan).toEqual({ order: ['lowPower'], ceiling: '70000' })
    expect(after([wait(1000)], { state: s({ plan: { order: ['parallelism'], ceiling: '199' } }) }).plan).toEqual({ order: ['parallelism'], ceiling: '199' })
    const on = after([planOn(['parallelism'], '400'), wait(1)], { state: s({ cycles: '1000' }) }), off = after([planOff()], { state: on })
    expect(off).toEqual({ ...on, plan: undefined })
    expect(after([planOff()], { state: off })).toEqual(off)
  })
  // @spec ECO-PLAN-014
  test('before Computer a plan repeats one open project, and later it may name any', () => {
    const early = at('processor'), locked = { result: 'reject', index: 0, reason: 'locked' }
    expect(attempt([planOn(['lithography'], '1')], { state: early })).toMatchObject({ result: 'complete' })
    expect(attempt([planOn(['parallelism', 'lithography'], '1')], { state: early })).toEqual(locked)
    expect(attempt([planOn(['lowPower'], '1')], { state: early })).toEqual(locked)
    expect(after([planOn(['distributed', 'cooling'], '5')], { state: s() }).plan!.order).toEqual(['distributed', 'cooling'])
    for (const order of [[], ['cooling', 'cooling'], ['magic']]) expect(attempt([planOn(order, '5')], { state: s() })).toEqual(fault('malformed'))
  })
  // @spec ECO-PLAN-014
  test('a project that opens during the wait comes first', () => {
    const c = edited(c => { c.stages[5]!.speed = 1; c.stages[5]!.prices = 1; c.research.find(p => p.feature === 'pipelining')!.baseCost = '200' })
    const state = s({ plan: { order: ['pipelining', 'lowPower'], ceiling: '600000' }, operations: String(BigInt(stage('workstation').operations) - 80n) })
    expect(starts(play([wait(13)], { state, catalog: c }))).toEqual([])
    expect(starts(play([wait(14)], { state, catalog: c }))).toEqual([['repeat.pipelining.1', 14]])
  })
})

describe('Overclock under rule 3', () => {
  const open = (changes: Partial<DesignsState> = {}) => at('computer', { cycles: rich, ...changes }), buy = (s: DesignsState, item: string, tick = 5, levels = 1) => take(item, levels, buying(s, item, levels).price, tick)
  // @spec ECO-OC-001
  test('it lasts its seconds and those of capacitors, times every factor for length, free of charge', () => {
    const start = boost(), r = play([start], { state: at('processor', { upgrades: [own('capacitor', 3)], designs: built('trench'), cycles: '5' }) })
    expect(r.state).toMatchObject({ boost: { startId: start.eventId, endTick: (10 + 45) * 2 }, cooldownUntil: 120, cycles: '5' })
    expect(r.effects).toEqual([{ sourceId: start.eventId, kind: 'boostStarted', targetId: 'overclock', tick: 0, ordinal: 0, level: 1 }])
    expect(after([boost()], { state: at('register') }).boost!.endTick).toBe(10)
    // Rounded down once: 25 × 1.0333 × 1.0333 is 26.69.
    const c = structuredClone(weak); c.designs.push({ ...extra({ raises: 'overclockLength', bonus: 1 }).designs.at(-1)! })
    expect(after([boost()], { state: at('processor', { upgrades: [own('capacitor', 1, 15)], designs: [{ item: 'trench', bonus: 333 }, ...extraOwned(333)] }), catalog: c }).boost!.endTick).toBe(26)
  })
  // @spec ECO-OC-002
  test('it keeps its factors, each rounded down once', () => {
    expect(after([boost()], { state: at('logicGate') }).boost).toMatchObject({ cyclesBps: 20_000, opsBps: 30_000 })
    const s = at('computer', { upgrades: [own('voltage', 10)], designs: built('heatsink') }), r = play([boost(), wait(11)], { state: s })
    expect(after([boost()], { state: s }).boost).toMatchObject({ cyclesBps: 38_400, opsBps: 57_600 }) // × 1.2 × 1.6
    expect(BigInt(r.state.operations) - BigInt(s.operations)).toBe(15n * BigInt(s.speed) * 586n / 10n) // ten seconds at 5.76 and one at 1
    expect(after([boost()], { state: at('computer', { upgrades: [own('voltage', 1, 333)], designs: [{ item: 'heatsink', bonus: 333 }] }), catalog: weak }).boost).toMatchObject({ cyclesBps: 21_354, opsBps: 32_031 }) // 21,354.2 and 32,031.3
  })
  // @spec ECO-OC-003
  test('whatever makes it longer moves the end of the running one by the difference', () => {
    const s = open({ cores: 15 }), end = (events: M.MachinesEvent[], state = s) => after(events, { state }).boost?.endTick
    expect(end([boost(), buy(s, 'capacitor', 5, 2)])).toBe(40)
    expect(end([boost(), buy(s, 'trench')])).toBe(20)
    const both = { ...s, upgrades: [own('capacitor', 2)] } // 40 seconds, then 80
    expect(end([boost(), buy(both, 'trench', 30)], both)).toBe(80)
    expect(end([boost(), buy(s, 'core')])).toBe(10)
    expect(end([boost(), buy(s, 'capacitor', 10)])).toBeUndefined() // It is over.
    // A finished project can do it as well.
    const c = edited(c => { c.research[0]!.raises = 'overclockLength' }), job = { startId: 'j', feature: 'parallelism', level: 1, dueTick: 4, paid: '1', bonusBps: 5000 }
    expect(after([boost(), wait(5)], { state: { ...s, job }, catalog: c }).boost!.endTick).toBe(15)
  })
  // @spec ECO-OC-004
  test('whatever makes it stronger raises the running one, and nothing lowers it', () => {
    const s = open({ supplies: 500 }), on = { startId: 'b', endTick: 50, cyclesBps: 20_000, opsBps: 30_000 }, then = (state: DesignsState, item: string) => after([buy(state, item)], { state }).boost
    expect(then({ ...s, boost: on }, 'voltage')).toEqual({ ...on, cyclesBps: 20_400, opsBps: 30_600 })
    expect(then({ ...s, boost: on }, 'heatsink')).toEqual({ ...on, cyclesBps: 32_000, opsBps: 48_000 })
    expect(then({ ...s, boost: { ...on, cyclesBps: 90_000 } }, 'voltage')).toEqual({ ...on, cyclesBps: 90_000, opsBps: 30_600 })
    // A purchase that has nothing to do with it changes nothing, even if a new start would be stronger.
    expect(then({ ...s, upgrades: [own('voltage', 5)], boost: on }, 'core')).toEqual(on)
    const c = edited(c => { c.research[0]!.raises = 'overclock' }), job = { startId: 'j', feature: 'parallelism', level: 1, dueTick: 4, paid: '1', bonusBps: 1000 }
    expect(after([wait(5)], { state: { ...s, boost: on, job }, catalog: c }).boost).toEqual({ ...on, cyclesBps: 22_000, opsBps: 33_000 })
  })
  // @spec ECO-OC-005
  test('starting again keeps the later end and the stronger factors, and it ends once', () => {
    const s = open({ upgrades: [own('capacitor', 20)] }), second = boost(120), r = play([boost(), second, wait(1000)], { state: s }) // 310 seconds
    expect(after([boost(), second], { state: s })).toMatchObject({ boost: { startId: second.eventId, endTick: 430 }, cooldownUntil: 240 })
    expect(r.effects.filter(e => e.kind === 'boostEnded')).toMatchObject([{ sourceId: second.eventId, tick: 430 }])
    const long = { startId: 'long', endTick: 5000, cyclesBps: 50_000, opsBps: 20_000 }
    expect(after([boost()], { state: { ...s, boost: long } }).boost).toMatchObject({ endTick: 5000, cyclesBps: 50_000, opsBps: 30_000 })
  })
  // @spec ECO-OC-006
  test('it cools down for two minutes from its start', () => {
    expect(attempt([boost(), boost(119)], { state: at('logicGate') })).toEqual({ result: 'reject', index: 1, reason: 'cooling' })
    expect(attempt([boost(), boost(120)], { state: at('logicGate') })).toMatchObject({ result: 'complete' })
  })
})

describe('time away under rule 3', () => {
  // @spec ECO-AWAY-008
  test('everything that lengthens it adds seconds to the next absence', () => {
    const c = extra({ raises: 'awaySeconds', bonus: 100 }), s = at('processor', { upgrades: [own('cooler', 3)], designs: extraOwned(100) })
    expect(after([gone(20_000)], { state: s, catalog: c }).away).toEqual({ used: 10_000, allowance: 10_000 })
    expect(after([gone(20_000)], { state: at('processor') }).away).toEqual({ used: 7200, allowance: 7200 })
    // An absence that is already open keeps its allowance.
    expect(after([gone(20_000)], { state: { ...s, away: { used: 5, allowance: 7200 } }, catalog: c }).away).toEqual({ used: 7200, allowance: 7200 })
  })
  // @spec ECO-AWAY-009
  test('a season pays the same rate all the time', () => {
    const s = at('server', { designs: built('sleep') }), made = (e: M.MachinesEvent, mode: 'solo' | 'season') => BigInt(after([e], { state: s, mode }).cycles)
    expect(made(gone(100), 'solo')).toBe(made(wait(100), 'solo') * 14n / 10n)
    expect(made(gone(9000), 'season')).toBe(made(wait(9000), 'season'))
  })
})

describe('what a quote says', () => {
  // @spec ECO-CON-021
  test('everything a bonus can change, before and after', () => {
    const s = at('server', { cycles: rich, cores: 20_000_000, memory: 1_200_000, supplies: 15_000_000 }), now = present(s)
    expect(now).toEqual({
      rates: now.rates, shares: now.shares, away: { rates: now.rates, seconds: 7200 }, overclock: { seconds: 10, cyclesBps: 20_000, opsBps: 30_000 }, partPrices: 1_000_000, researchTime: 1_000_000, growing: now.growing
    })
    for (const item of ['nightShift', 'heatsink', 'trench', 'contract', 'scheduler', 'cooler', 'cluster']) {
      const q = buying(s, item), { allowed, price, most, present: before, ...later } = q
      expect(before, item).toEqual(now)
      expect(later, item).toEqual(present(after([take(item, 1, price)], { state: s })))
    }
    expect(buying(s, 'nightShift').away.rates.operationsMilli).toBe(String(BigInt(now.rates.operationsMilli) * 3n / 2n))
    expect(buying(s, 'nightShift').rates).toEqual(now.rates)
    expect(buying(s, 'cooler')).toMatchObject({ away: { seconds: 8100 } })
    expect(buying(s, 'heatsink')).toMatchObject({ overclock: { seconds: 10, cyclesBps: 32_000, opsBps: 48_000 } })
    expect(buying(s, 'trench')).toMatchObject({ overclock: { seconds: 20 } })
    expect([buying(s, 'contract').partPrices, buying(s, 'scheduler').researchTime]).toEqual([400_000, 700_000])
    // Time away is stated without the Overclock that runs now.
    const on = present({ ...s, boost: { startId: 'b', endTick: 9, cyclesBps: 20_000, opsBps: 30_000 } })
    expect(on.away).toEqual(now.away)
    expect(on.rates.operationsMilli).toBe(String(BigInt(now.rates.operationsMilli) * 3n))
    // A start is quoted with the rates it brings.
    expect(offered(s, { kind: 'overclock' }).rates).toEqual({ operationsMilli: on.rates.operationsMilli, cyclesMilli: on.rates.cyclesMilli })
  })
  // @spec ECO-CON-022
  test('how long a project would take', () => {
    const quote = (s: DesignsState) => offered({ ...s, cycles: rich }, { kind: 'startResearch', item: 'lowPower' })
    expect(quote(at('computer')).seconds).toBe(300)
    expect(quote(at('computer', { research: [done('lowPower', 2)], designs: [{ item: 'scheduler', bonus: 3333 }] })).seconds).toBe(601) // 900 × 0.6667 = 600.03
    expect(buying(at('computer'), 'core')).not.toHaveProperty('seconds')
  })
  // @spec ECO-CON-023
  test('the bonus of every design that grows, owned or not', () => {
    const s = at('workstation', { cores: 29_999, memory: 30, supplies: 500, designs: [{ item: 'bus', bonus: 200 }], research: [done('parallelism', 4)] }), of = (list: { item: string; bonus: number }[]) => Object.fromEntries(list.map(g => [g.item, g.bonus]))
    expect(of(present(s).growing)).toEqual({ bus: 6000, ground: 20_000, knowledge: 500, grid: 300 })
    expect(of(buying(s, 'core').growing)).toEqual({ bus: 6000, ground: 20_000, knowledge: 500, grid: 450 })
    expect(of(buying(s, 'memory', 3).growing).bus).toBe(6600)
    expect(of(offered({ ...s, cycles: rich }, { kind: 'startResearch', item: 'parallelism' }).growing).knowledge).toBe(600)
  })
})

describe('moving from rule 2', () => {
  const old = (changes: Partial<MachinesState> = {}) => M.at('processor', { tick: 70, cores: 30, memory: 20, supplies: 30, ...changes })
  // @spec ECO-MOVE-001
  test('a save moves first and earns afterwards under the new rules', () => {
    expect(after([wait(0)], { state: old() })).toMatchObject({ stateVersion: 3, tick: 70, operations: old().operations })
    // 30 cores and 30 supplies have doubled: 60 + 20 + 60 parts at 5.
    expect(BigInt(after([wait(10)], { state: old() }).operations) - BigInt(old().operations)).toBe(10n * 700n * BigInt(old().speed))
  })
  // @spec ECO-MOVE-002
  test('what the player has stays', () => {
    const job = { startId: 'j', feature: 'parallelism', level: 3, dueTick: 99, paid: '600', bonusBps: 500 }
    const kept = { tick: 70, cycles: '12345', operations: '1000000007', cyclesRemainder: 12, opsRemainder: 321, speed: '100000', priceLevel: '51200', cores: 7, memory: 5, supplies: 11, cooldownUntil: 180, away: { used: 9, allowance: 9900 }, research: [done('parallelism', 2)], job, unlocks: old().unlocks }
    const r = play([], { state: old({ ...kept, upgrades: [{ item: 'clock', level: 3, bonus: 9000 }] }) })
    expect(r.state).toEqual({ stateVersion: 3, ...kept, designs: [], upgrades: [{ item: 'clock', level: 3, bonus: 9000 }] })
    expect(r.effects).toEqual([])
  })
  // @spec ECO-MOVE-003
  test('coolers become an upgrade with the seconds they gave', () => {
    const tight = edited(c => { c.upgrades.find(u => u.item === 'cooler')!.bonus = 1 })
    expect(after([], { state: old({ coolers: 5 }), catalog: tight }).upgrades).toEqual([own('cooler', 5, 4500)])
    expect(after([], { state: old() }).upgrades).toEqual([])
    expect(after([], { state: old({ coolers: 5 }) })).not.toHaveProperty('coolers')
  })
  // @spec ECO-MOVE-004
  test('a running Overclock goes on as it was', () => {
    expect(after([], { state: old({ boost: { startId: 'b', endTick: 75, cyclesFactor: 2, opsFactor: 3 }, upgrades: [{ item: 'capacitor', level: 1, bonus: 60 }] }) }).boost).toEqual({ startId: 'b', endTick: 75, cyclesBps: 20_000, opsBps: 30_000 })
  })
  // @spec ECO-MOVE-005
  test('owned levels get the stronger bonus, up to the last level of the new list, and never a weaker one', () => {
    const s = M.at('workstation', { upgrades: [{ item: 'clock', level: 10, bonus: 5000 }, { item: 'capacitor', level: 4, bonus: 240 }], research: [{ feature: 'lowPower', level: 15, bonusBps: 7500 }, { feature: 'pipelining', level: 2, bonusBps: 1000 }] })
    expect(after([], { state: s })).toMatchObject({ upgrades: [own('clock', 10, 10_000), own('capacitor', 4, 240)], research: [done('lowPower', 15, 20_000), done('pipelining', 2, 1200)] })
    // The same between two catalogs of rule 3, for designs too, and as often as it is asked.
    const later = edited(c => { c.catalogId = 'machines.3'; c.designs[0]!.bonus = 25_000; c.designs[1]!.bonus = 15_000; c.designs[2]!.bonus = 110; c.upgrades[0]!.bonus = 1100; c.upgrades[0]!.limit = 8 }), own3 = at('register', { cycles: rich, upgrades: [own('clock', 10)], designs: built('copper', 'refresh', 'bus') })
    const moved = after([], { state: own3, catalog: later })
    expect(moved).toMatchObject({ upgrades: [own('clock', 10)], designs: [{ item: 'copper', bonus: 25_000 }, { item: 'refresh', bonus: 20_000 }, { item: 'bus', bonus: 110 }] })
    expect(after([wait(9)], { state: moved, catalog: later })).toMatchObject({ upgrades: moved.upgrades, designs: moved.designs })
    // A quote sees the same machine.
    expect(present(own3, later)).toEqual(present(moved, later))
    expect(present(own3, later).rates).not.toEqual(present(own3).rates)
  })
  // @spec ECO-MOVE-006
  test('the running project gives the stronger bonus if the new list has that level', () => {
    const run = (feature: string, level: number, bonusBps: number) => after([], { state: M.at('workstation', { job: { startId: 'j', feature, level, dueTick: 9, paid: '1', bonusBps } }) }).job!.bonusBps
    expect(run('lowPower', 10, 500)).toBe(2000)
    expect(run('lowPower', 11, 500)).toBe(500)
    expect(run('lowPower', 3, 9000)).toBe(9000)
    const s = at('computer', { cycles: rich, job: { startId: 'j', feature: 'lowPower', level: 1, dueTick: 9, paid: '1', bonusBps: 500 } })
    expect(after([wait(9)], { state: s }).research).toEqual([done('lowPower', 1)])
  })
  // @spec ECO-MOVE-007
  test('stages count once, and new ones that are already earned are reached at once', () => {
    const kept = play([], { state: old() })
    expect(kept.effects).toEqual([]) // Processor asks for more now, but it stays reached.
    expect(kept.state).toMatchObject({ speed: '100000', priceLevel: '51200', unlocks: old().unlocks })
    const c = edited(c => { c.stages.find(s => s.feature === 'computer')!.operations = '7000000000' }), r = play([], { state: old({ operations: '8000000000', cycles: '3' }), catalog: c })
    expect(r.effects).toEqual([{ sourceId: 'computer', kind: 'unlock', targetId: 'computer', tick: 70, ordinal: 0, level: 1 }])
    expect(r.state).toMatchObject({ speed: '10000000', cycles: '240', unlocks: [...old().unlocks, reached('computer', 70)] })
  })
  // @spec ECO-MOVE-008
  test('a save of the first rules passes through both changes in one step', () => {
    const past = ['parallelism', 'logicGate', 'register'].map((f, i) => unlocked(f, i)), job = { startId: 'repeat.parallelism.3', level: 3, dueTick: 99, paid: '600', bonusBps: 500 }
    const r = play([], { state: machine({ tick: 5, operations: '7000000000', cores: 300, memory: 200, cycles: '1', researchLevel: 2, researchBonusBps: 1000, job, repeatCeiling: '900', boost: { startId: 'b', endTick: 9, cyclesFactor: 2, opsFactor: 3 }, unlocks: past }) })
    expect(r.effects.map(e => [e.kind, e.targetId, e.tick])).toEqual([['advance', 'logicGate', 5], ['advance', 'register', 5], ['unlock', 'adder', 5], ['grant', 'supply', 5], ['unlock', 'processor', 5]])
    expect(r.state).toEqual({
      ...at('processor'), tick: 5, operations: '7000000000', cycles: '51200', cores: 300, memory: 200, supplies: 300, research: [done('parallelism', 2)], job: { ...job, feature: 'parallelism' },
      boost: { startId: 'b', endTick: 9, cyclesBps: 20_000, opsBps: 30_000 }, unlocks: [...past, reached('adder', 5), reached('processor', 5)]
    })
    // The thresholds are those of machines.2: 2 × 10^9 Operations are not enough for Processor any more.
    expect(after([], { state: machine({ operations: '2000000000', unlocks: past }) }).unlocks.at(-1)).toEqual(reached('adder'))
  })
  // @spec ECO-MOVE-009
  test('no save is weaker after the move', () => {
    const wealth = M.names.slice(1).flatMap(name => [[1, 1, 1], [24, 9_999, 300], [10_000, 10_000, 10_000]].flatMap(([cores, memory, supplies]) => [0, 1, 50].map(level => {
      const open = (from: string) => M.names.indexOf(from) <= M.names.indexOf(name) && level > 0
      return M.at(name, {
        cores: cores!, memory: memory!, supplies: M.names.indexOf(name) >= 2 ? supplies! : 0, coolers: open('processor') ? Math.min(24, level) : 0, upgrades: M.machines.upgrades.filter(u => open(u.from)).map(u => ({ item: u.item, level, bonus: level * u.bonus })),
        research: M.machines.research.filter(p => open(p.from)).map(p => ({ feature: p.feature, level: Math.min(p.limit, level), bonusBps: Math.min(p.limit, level) * p.bonusBps }))
      })
    })))
    for (const s of wealth) {
      const before = M.offered(s, { kind: 'overclock' }), now = present(after([], { state: s })), seconds = 10 + (s.upgrades.find(u => u.item === 'capacitor')?.bonus ?? 0), label = `${s.unlocks.length} stages, ${s.cores} cores, ${s.upgrades[0]?.level}`
      for (const of of ['operationsMilli', 'cyclesMilli'] as const) expect(BigInt(now.rates[of]) >= BigInt(before.present.rates[of]), label).toBe(true)
      expect(now.away.seconds, label).toBeGreaterThanOrEqual(7200 + s.coolers * 900)
      expect(now.overclock.seconds, label).toBeGreaterThanOrEqual(seconds)
      expect(Math.min(now.overclock.cyclesBps - 20_000, now.overclock.opsBps - 30_000), label).toBeGreaterThanOrEqual(0)
    }
    // And a save of the first rules, where the scarcest part set the pace.
    for (const [cores, memory] of [[1, 1], [30, 20], [1000, 90]] as const) for (const operations of ['5000', '30000', '7000000', '9000000000']) {
      const goals = ([['parallelism', 1000], ['logicGate', 1000], ['register', 10_000]] as const).filter(g => Number(operations) >= g[1]).map(g => unlocked(g[0]))
      const now = present(after([], { state: machine({ cores, memory, operations, researchLevel: 1, researchBonusBps: 500, unlocks: goals }) }))
      expect(Number(now.rates.operationsMilli)).toBeGreaterThanOrEqual(Math.min(cores * 8, memory * 12) * 1050)
    }
  })
  // @spec ECO-MOVE-010
  test('the research plan is off after the move', () => {
    const r = after([wait(500)], { state: M.at('computer', { cycles: '9'.repeat(20), plan: { order: ['parallelism'], ceiling: '99999999999999' } }) })
    expect(r).not.toHaveProperty('plan')
    expect(r).not.toHaveProperty('job')
  })
  // @spec ECO-MOVE-011
  test('stronger bonuses leave a running Overclock and project alone', () => {
    const later = edited(c => { c.upgrades.find(u => u.item === 'capacitor')!.bonus = 100; c.upgrades.find(u => u.item === 'voltage')!.bonus = 900; c.designs.find(d => d.item === 'scheduler')!.bonus = 6000 })
    const s = at('computer', { upgrades: [own('capacitor', 2), own('voltage', 2)], designs: built('scheduler'), boost: { startId: 'b', endTick: 50, cyclesBps: 20_800, opsBps: 31_200 }, job: { startId: 'j', feature: 'parallelism', level: 1, dueTick: 90, paid: '1', bonusBps: 500 } }), r = after([], { state: s, catalog: later })
    expect(r).toMatchObject({ boost: s.boost, job: s.job, upgrades: [own('capacitor', 2, 200), own('voltage', 2, 1800)], designs: [{ item: 'scheduler', bonus: 6000 }] })
    // The next start uses them.
    expect(after([boost(60)], { state: s, catalog: later }).boost).toMatchObject({ endTick: 60 + 210, opsBps: 35_400 })
  })
  // @spec ECO-MOVE-012
  test('every list follows the order of the catalog in force', () => {
    const turned = edited(c => { c.upgrades.reverse(); c.designs.reverse(); c.research.reverse() }), s = at('processor', { upgrades: [own('clock', 1), own('cooler', 1)], designs: built('copper', 'bus'), research: [done('parallelism', 1), done('lithography', 1)] })
    expect(after([], { state: s })).toEqual(s)
    expect(after([], { state: s, catalog: turned })).toEqual({ ...s, upgrades: s.upgrades.toReversed(), designs: s.designs.toReversed(), research: s.research.toReversed() })
    // Coolers stand among the upgrades.
    expect(after([], { state: M.at('processor', { coolers: 1, upgrades: [{ item: 'clock', level: 1, bonus: 1000 }, { item: 'capacitor', level: 1, bonus: 60 }] }) }).upgrades.map(u => u.item)).toEqual(['clock', 'cooler', 'capacitor'])
  })
  // @spec CAT-MIG-017, CAT-MIG-018
  test('between two rule 3 catalogs a save keeps its factors, and a later stage brings the new ones', () => {
    const c = edited(c => { c.catalogId = 'machines.3'; for (const s of c.stages) if (['register', 'adder'].includes(s.feature)) [s.speed, s.prices] = [500, 300] }), s = near('adder', { cycles: '700', designs: built('copper') })
    expect(after([], { state: s, catalog: c })).toEqual(s)
    const next = after([wait(1)], { state: s, catalog: c })
    expect(next).toMatchObject({ speed: '5000', priceLevel: '2400', designs: s.designs, unlocks: [...s.unlocks, reached('adder', 1, 'machines.3')] })
    expect(BigInt(next.cycles)).toBe((700n + 200n) * 300n) // 5 × 3 + 5 at speed 10
    const longer = { ...c, stages: [...c.stages.slice(0, 2), { feature: 'extra', operations: '20000', speed: 5, prices: 4 }, ...c.stages.slice(2)] }
    expect(after([], { state: at('register', { cycles: '10', operations: '50000' }), catalog: longer })).toMatchObject({ tick: 0, speed: '50', priceLevel: '32', cycles: '40' })
  })
})

// The engine's general promises hold for rule 3 as well.
describe('calls under rule 3', () => {
  // @spec ECO-CON-006, ECO-NUM-008
  test.each([1, 2])('a history in pieces of %i matches the whole', allowance => {
    const s = at('processor', { supplies: 5, designs: built('trench') }), events = [boost(), wait(5), take('capacitor', 1, String(30_000 * 51_200), 1), planOn(['parallelism'], '900', 60), gone(9000), wait(5)], full = { ...s, cycles: rich }, whole = play(events, { state: full })
    const input = inputOf(events, { state: full, allowance }), effects: unknown[] = []
    let continuation: unknown, yields = 0
    for (;;) {
      const r = parse<any>(engine.evaluate(bytes(continuation ? { ...input, continuation } : input)))
      expect(['complete', 'yield']).toContain(r.result)
      effects.push(...r.effects)
      if (r.result === 'complete') { expect(canonical(r.state)).toBe(canonical(whole.state)); break }
      continuation = r.continuation; yields++
    }
    expect(yields).toBeGreaterThan(0)
    expect(effects).toEqual(whole.effects)
  })
  // @spec ECO-CON-010
  test.each([['speed', '0'], ['priceLevel', '0'], ['cores', 0], ['cyclesRemainder', 1000]])('a state with an impossible %s is refused', (field, value) => {
    expect(attempt([wait(0)], { state: at('register') })).toMatchObject({ result: 'complete' })
    expect(attempt([wait(0)], { state: at('register', { [field]: value }) })).toEqual(fault('invalidState'))
  })
  // @spec ECO-TIME-007
  test.skipIf(beyondOracle)('a quiet year with a plan takes few steps', () => {
    const r = play([gone(365 * 86_400)], { state: at('supercomputer', { plan: { order: ['parallelism'], ceiling: '1' } }) })
    expect(r.incomeIntervals).toBeLessThanOrEqual(2)
  })
})
