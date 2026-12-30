import { createHash } from 'node:crypto'
import { existsSync, readdirSync, readFileSync } from 'node:fs'
import { URL, fileURLToPath } from 'node:url'
import { describe, expect, test } from 'vitest'
import type { MachinesCatalog } from '../src/index'
import { act, after, ask, at, attempt, begin, boost, gone, inputOf, machines, names, offered, planOff, planOn, play, reached, take, wait } from './machines-support'
import { beyondOracle, bytes, canonical, describeEngine, engine, evaluate as evaluateFoundation, buy, machine, parse, repeatOn, researcher, text, unlocked } from './support'

const file = (path: string) => fileURLToPath(new URL(`../../${path}`, import.meta.url))
const rich = '9'.repeat(40), stage = (feature: string) => machines.stages.find(s => s.feature === feature)!
/** One second before a threshold at a rate of at least one Operation a second. */
const before = (feature: string) => String(BigInt(stage(feature).operations) - 1n)
const changed = (edit: (c: MachinesCatalog) => void) => { const c = structuredClone(machines); edit(c); return c }
const rates = (s: ReturnType<typeof at>) => offered({ ...s, cycles: rich }, { kind: 'buy', item: 'core', levels: 1 }).present.rates

describe('rule versions', () => {
  // @spec ECO-VER-001
  test('each history follows the rules its catalog names', () => {
    // Every version up to the newest that a published catalog names.
    const newest = Math.max(...readdirSync(file('engine/catalogs')).map(name => JSON.parse(readFileSync(file(`engine/catalogs/${name}`), 'utf8')).ruleVersion)), all = Array.from({ length: newest }, (_, i) => i + 1)
    expect(describeEngine().ruleVersions).toEqual(all)
    expect(describeEngine().stateVersions).toEqual(all)
    // Both start alike. Only rule 2 makes Register ten times faster.
    expect(after([wait(1)], { state: at('logicGate', { operations: before('register') }) })).toMatchObject({ speed: '10', priceLevel: '8' })
    const old = evaluateFoundation([{ ...buy('core', '40'), deltaSeconds: 1 }], { state: machine({ operations: '9999' }) })
    expect(old).toMatchObject({ result: 'complete', state: { stateVersion: 1, cores: 2 } })
    expect(old).not.toHaveProperty('state.speed')
  })
  // @spec ECO-VER-002
  test.skipIf(beyondOracle)('an engine with rule 2 still returns the published bytes of foundation.1', () => {
    expect(describeEngine().ruleVersions).toContain(2)
    const published = readFileSync(file('engine/corpus/foundation-1.json'), 'utf8')
    // Pinned here so that rewriting the shared cases cannot hide a change.
    expect(createHash('sha256').update(published).digest('hex')).toBe('744f0e47aa63a9699b532d4ff02d6f3b7ac6320cb870f33ba534312083822078')
    for (const c of JSON.parse(published) as { name: string; call: 'evaluate' | 'quote'; input: string; output: string }[]) expect(text(engine[c.call](bytes(c.input))), c.name).toBe(c.output)
  })
  // @spec ECO-VER-003
  test('a rule 2 save cannot go back to rule 1', () => {
    const { catalog } = JSON.parse(JSON.parse(readFileSync(file('engine/corpus/foundation-1.json'), 'utf8'))[0].input)
    expect(attempt([wait(1)], { state: at('register') })).toMatchObject({ result: 'complete' })
    expect(attempt([wait(1)], { state: at('register'), catalog })).toEqual({ result: 'fault', cause: 'versionMismatch' })
  })
  // @spec ECO-VER-004
  test('actions of one rule version are malformed under the other', () => {
    const malformed = { result: 'fault', cause: 'malformed' }, s = at('computer', { cycles: rich })
    expect(attempt([planOn(['parallelism'], '1')], { state: s })).toMatchObject({ result: 'complete' })
    for (const action of [{ kind: 'repeatOn', ceiling: '800' }, { kind: 'repeatOff' }, { kind: 'buy', item: 'core', quotedCost: '40' }, { kind: 'buy', item: 'turbo', levels: 1, quotedCost: '40' }, { kind: 'startResearch', item: 'magic', quotedCost: '40' }])
      expect(attempt([act(action as never)], { state: s }), action.kind).toEqual(malformed)
    for (const action of [{ kind: 'planOn', order: ['parallelism'], ceiling: '800' }, { kind: 'planOff' }, { kind: 'buy', item: 'core', levels: 1, quotedCost: '40' }, { kind: 'buy', item: 'supply', quotedCost: '40' }])
      expect(evaluateFoundation([{ eventId: 'x', deltaSeconds: 0, activity: 'active', action: action as never }], { state: researcher() }), action.kind).toEqual(malformed)
  })
  // @spec ECO-VER-005
  test('the shipped catalog has every number of the design', () => {
    const path = file('engine/catalogs/machines.1.json')
    expect(existsSync(path), 'engine/catalogs/machines.1.json exists').toBe(true)
    const raw = readFileSync(path, 'utf8'), shipped = JSON.parse(raw) as MachinesCatalog
    expect(raw).toBe(canonical(shipped))
    expect({ ...shipped, minimumBuild: 1 }).toEqual(machines)
    // The tables that people approved, read from the design itself.
    const design = readFileSync(file('docs/intent/economy/economy-design.md'), 'utf8'), num = (t: string) => t.replaceAll(',', '')
    const rows = (heading: string) => design.split(`### ${heading}\n`)[1]!.split('\n### ')[0]!.split('\n').filter(l => l.startsWith('| ')).map(l => l.split('|').slice(1, -1).map(c => c.trim())).slice(1)
    const id = (name: string) => ({ 'Clock speed': 'clock', 'Vector units': 'vector', Bandwidth: 'bandwidth', Cache: 'cache', 'Voltage regulators': 'regulator', Capacitors: 'capacitor', 'Low-power design': 'lowPower', 'Logic Gate': 'logicGate', 'Power supply': 'supply' })[name] ?? name[0]!.toLowerCase() + name.slice(1)
    const amount = (t: string) => { const [, lead, zeros] = t.match(/^(?:(\d+) × )?10\^(\d+)$/)!; return (lead ?? '1') + '0'.repeat(Number(zeros)) }
    expect(shipped.stages.map(s => [s.feature, s.operations, s.speed, s.prices])).toEqual(rows('Stages').map(([name, ops, speed, prices]) => [id(name!), amount(ops!), Number(speed), Number(prices)]))
    const first = (t: string) => num(t).match(/\d+/)![0], power = (t: string) => t.includes('n³') ? 3 : t.includes('n²') ? 2 : 1
    expect(rows('Upgrades').map(([, name, from, cost, adds, limit]) => [id(name!), id(from!), first(cost!), power(cost!), Number(first(adds!)), Number(limit)])).toEqual(shipped.upgrades.map(u => [u.item, u.from, u.baseCost, u.costPower, u.bonus, u.limit]))
    expect(rows('Research and the plan').map(([name, from, cost, takes, adds, limit]) => [id(name!), id(from!), first(cost!), power(cost!), Number(first(takes!)), Number(first(adds!)), Number(limit)])).toEqual(shipped.research.map(p => [p.feature, p.from, p.baseCost, p.costPower, p.seconds, p.bonusBps, p.limit]))
    expect(rows('Parts').map(([name, cost, effect]) => [id(name!), first(cost!), Number(first(effect!))])).toEqual([...shipped.parts.map(p => [p.item, p.baseCost, p.rate]), ['cooler', shipped.cooler.baseCost, shipped.cooler.seconds]])
  })
  // @spec ECO-VER-006
  test('a new machine starts small', () => {
    expect(after([])).toEqual({
      stateVersion: 2, tick: 0, cycles: '100', operations: '0', cyclesRemainder: 0, opsRemainder: 0, speed: '1', priceLevel: '1', cores: 1, memory: 1, supplies: 0, coolers: 0,
      upgrades: [], cooldownUntil: 0, research: [], unlocks: []
    })
  })
})

describe('stages', () => {
  const near = (feature: string, changes = {}) => at(names[names.indexOf(feature) - 1], { operations: before(feature), ...changes })
  // @spec ECO-STAGE-001, ECO-STAGE-002
  test.each(machines.stages.slice(1).map((s, i) => [s.feature, i + 1] as const))('%s multiplies speed and prices', (feature, i) => {
    const s = near(feature), r = after([wait(1)], { state: s })
    expect(BigInt(r.speed)).toBe(BigInt(s.speed) * BigInt(machines.stages[i]!.speed))
    expect(BigInt(r.priceLevel)).toBe(BigInt(s.priceLevel) * BigInt(machines.stages[i]!.prices))
    expect(offered({ ...r, cycles: rich }, { kind: 'buy', item: 'core', levels: 1 }).price).toBe(String(40n * BigInt(r.priceLevel)))
  })
  // @spec ECO-STAGE-003
  test('saved Cycles grow with prices, fractions included', () => {
    // 100.2 plus 10.5 Cycles is 110.7, times 8 is 885.6.
    const s = near('register', { cycles: '100', cyclesRemainder: 200, research: [{ feature: 'parallelism', level: 1, bonusBps: 500 }] })
    expect(after([wait(1)], { state: s })).toMatchObject({ cycles: '885', cyclesRemainder: 600, opsRemainder: 500 })
  })
  // @spec ECO-STAGE-004
  test('the highest price of the plan grows with prices', () => {
    expect(after([wait(1)], { state: near('workstation', { plan: { order: ['lowPower'], ceiling: '12345' } }) }).plan).toEqual({ order: ['lowPower'], ceiling: '987600' })
  })
  // @spec ECO-STAGE-005
  test('the second that reaches a stage still pays the old rate', () => {
    const s = near('register')
    expect(after([wait(1)], { state: s })).toMatchObject({ operations: '10009', cycles: '80' })
    expect(after([wait(2)], { state: s })).toMatchObject({ operations: '10109', cycles: '180' })
  })
  // @spec ECO-STAGE-006
  test('several stages on one second follow the catalog, each on top of the one before', () => {
    const r = play([wait(0)], { state: at('logicGate', { operations: '2000000', cycles: '10', cores: 3, memory: 3 }) })
    expect(r.effects.map(e => [e.kind, e.targetId, e.level])).toEqual([['unlock', 'register', 1], ['unlock', 'adder', 1], ['grant', 'supply', 3]])
    expect(r.state).toMatchObject({ speed: '1000', priceLevel: '640', cycles: '6400', supplies: 3 })
  })
  // @spec ECO-STAGE-007
  test('a machine receives as many power supplies as it has cores', () => {
    const supplies = (changes: object) => after([wait(1)], { state: near('adder', changes) }).supplies
    expect(supplies({ cores: 30, memory: 20 })).toBe(30)
    expect(supplies({ cores: 3, memory: 40 })).toBe(3)
    expect(supplies({})).toBe(1)
    expect(supplies({ cores: 2, memory: 2, supplies: 9 })).toBe(9)
  })
  // @spec ECO-STAGE-008
  test('free power supplies are an effect of their own', () => {
    const r = play([wait(1)], { state: near('adder', { cores: 30, memory: 20 }) })
    expect(r.effects).toEqual([{ sourceId: 'adder', kind: 'unlock', targetId: 'adder', tick: 1, ordinal: 0, level: 1 }, { sourceId: 'adder', kind: 'grant', targetId: 'supply', tick: 1, ordinal: 1, level: 30 }])
    expect(play([wait(1)], { state: near('adder', { supplies: 9 }) }).effects.map(e => e.kind)).toEqual(['unlock'])
  })
  // @spec ECO-STAGE-009
  test('running research and Overclock keep their terms', () => {
    const job = { startId: 'j', feature: 'parallelism', level: 1, dueTick: 90, paid: '200', bonusBps: 500 }, on = { startId: 'b', endTick: 10, cyclesFactor: 2, opsFactor: 3 }
    expect(after([wait(1)], { state: near('register', { job, boost: on, cooldownUntil: 120 }) })).toMatchObject({ speed: '10', job, boost: on, cooldownUntil: 120 })
  })
  // @spec ECO-STAGE-010
  test('a stage counts once, however the time is divided', () => {
    const s = near('register'), whole = after([wait(5000)], { state: s }), parts = after(Array.from({ length: 50 }, () => wait(100)), { state: s })
    expect(whole.speed).toBe('10')
    expect(parts).toEqual(whole)
    // Even when the threshold is raised later.
    expect(after([wait(1000)], { state: whole, catalog: changed(c => { c.stages[1]!.operations = '600000' }) })).toMatchObject({ operations: '609909', speed: '10' })
  })
  // @spec ECO-STAGE-011
  test('a stage is recorded without an amount', () => {
    const [unlock] = play([wait(1)], { state: near('register', { cycles: '500' }) }).effects
    expect(unlock).toEqual({ sourceId: 'register', kind: 'unlock', targetId: 'register', tick: 1, ordinal: 0, level: 1 })
    const [advance] = play([wait(0)], { state: machine({ operations: '20000', unlocks: ['parallelism', 'logicGate', 'register'].map(f => unlocked(f)) }) }).effects.slice(1)
    expect(advance).toEqual({ sourceId: 'register', kind: 'advance', targetId: 'register', tick: 0, ordinal: 1, level: 1 })
  })
  // @spec ECO-STAGE-012
  test('free power may exceed the limit for buying', () => {
    const small = changed(c => { c.parts[2]!.limit = 5 }), r = after([wait(1)], { state: near('adder', { cores: 30, memory: 20 }), catalog: small })
    expect(r.supplies).toBe(30)
    expect(ask({ ...r, cycles: rich }, { kind: 'buy', item: 'supply', levels: 1 }, small)).toEqual({ allowed: false, reason: 'maxLevel' })
  })
})

describe('parts', () => {
  // @spec ECO-PART-001
  test('all parts add up, and power counts from Adder', () => {
    const base = (s: ReturnType<typeof at>) => Number(rates(s).operationsMilli) / Number(s.speed) / 1000
    expect(base(at('register', { cores: 10, memory: 5 }))).toBe(75)
    expect(base(at('register', { cores: 10, memory: 10, supplies: 4 }))).toBe(100)
    expect(base(at('adder', { cores: 10, memory: 10, supplies: 4 }))).toBe(120)
  })
  // @spec ECO-PART-002
  test('low-power design raises what each supply gives, without rounding', () => {
    // 3 × 5 × 1.05 = 15.75 of power beside 100 of the others.
    expect(rates(at('computer', { cores: 10, memory: 10, supplies: 3, speed: '1', research: [{ feature: 'lowPower', level: 1, bonusBps: 500 }] })).operationsMilli).toBe('115750')
  })
  // @spec ECO-PART-003
  test('the whole product is rounded once', () => {
    // 55 × 1.0333 × 1.0333 × 7 × 3 = 1233.2037… and × 2 for Cycles without vector units.
    const s = at('workstation', { supplies: 9, speed: '7', research: [{ feature: 'parallelism', level: 1, bonusBps: 333 }], upgrades: [{ item: 'vector', level: 1, bonus: 333 }], boost: { startId: 'b', endTick: 9, cyclesFactor: 2, opsFactor: 3 } })
    expect(rates(s)).toEqual({ operationsMilli: String(55_000n * 10333n * 10333n * 21n / 100_000_000n), cyclesMilli: String(55_000n * 10333n * 14n / 10_000n) })
  })
  // @spec ECO-PART-004
  test('a quote states the machine before and after', () => {
    const s = at('adder', { cycles: rich, cores: 10, memory: 5, supplies: 10 })
    expect(offered(s, { kind: 'buy', item: 'memory', levels: 1 })).toMatchObject({
      present: { rates: { operationsMilli: '125000000', cyclesMilli: '125000000' } }, rates: { operationsMilli: '130000000', cyclesMilli: '130000000' }
    })
    expect(offered(s, { kind: 'overclock' })).toMatchObject({ present: { rates: { operationsMilli: '125000000' } }, rates: { operationsMilli: '375000000', cyclesMilli: '250000000' } })
  })
  // @spec ECO-PART-005
  test.each([['core', 3, '40', 'cores'], ['memory', 5, '30', 'memory'], ['supply', 2, '40', 'supplies']] as const)('%s costs its base price times the level squared', (item, level, base, field) => {
    const s = at('adder', { cores: 1, memory: 1, supplies: 1, [field]: level, cycles: rich })
    const cost = (from: number, count: number) => String(Array.from({ length: count }, (_, i) => BigInt(base) * BigInt(from + i) ** 2n * 640n).reduce((a, b) => a + b))
    expect(offered(s, { kind: 'buy', item, levels: 1 }).price).toBe(cost(level, 1))
    expect(offered(s, { kind: 'buy', item, levels: 4 }).price).toBe(cost(level, 4))
    expect(after([take(item, 4, cost(level, 4))], { state: s })[field]).toBe(level + 4)
  })
  // @spec ECO-PART-006
  test('a cooler costs its base price times the new level squared', () => {
    const s = at('processor', { coolers: 2, cycles: rich, priceLevel: '3' })
    expect(offered(s, { kind: 'buy', item: 'cooler', levels: 2 }).price).toBe(String(20_000 * (9 + 16) * 3))
    expect(after([take('cooler', 2, '1500000')], { state: s })).toMatchObject({ coolers: 4, cycles: String(BigInt(rich) - 1_500_000n) })
  })
  // @spec ECO-PART-007
  test('several levels are bought together or not at all', () => {
    const s = (cycles: string) => at('logicGate', { cycles }) // 40 + 160 + 360
    expect(attempt([take('core', 3, '560')], { state: s('559') })).toEqual({ result: 'reject', index: 0, reason: 'insufficientCycles' })
    expect(after([take('core', 3, '560')], { state: s('560') })).toMatchObject({ cores: 4, cycles: '0' })
  })
  // @spec ECO-PART-008
  test('a purchase of several levels is one effect', () => {
    const e = take('core', 3, '560')
    expect(play([e], { state: at('logicGate', { cycles: '560' }) }).effects).toEqual([{ sourceId: e.eventId, kind: 'purchase', targetId: 'core', tick: 0, ordinal: 0, cyclesDelta: '-560', level: 4 }])
  })
  // @spec ECO-PART-009
  test.each([['core', 10_000, { cores: 9_998 }], ['supply', 10_000, { supplies: 9_998 }], ['cooler', 24, { coolers: 22 }], ['clock', 50, { upgrades: [{ item: 'clock', level: 48, bonus: 24_000 }] }]] as const)('%s stops at its limit', (item, _limit, changes) => {
    const s = at('processor', { cycles: rich, ...structuredClone(changes) as object })
    expect(offered(s, { kind: 'buy', item, levels: 2 })).toMatchObject({ allowed: true })
    expect(ask(s, { kind: 'buy', item, levels: 3 })).toEqual({ allowed: false, reason: 'maxLevel' })
    expect(attempt([take(item, 3, '1')], { state: s })).toEqual({ result: 'reject', index: 0, reason: 'maxLevel' })
  })
  // @spec ECO-PART-010
  test.each([['supply', 'adder'], ['cooler', 'processor'], ['clock', 'register'], ['bandwidth', 'register'], ['regulator', 'adder'], ['capacitor', 'processor'], ['cache', 'computer'], ['vector', 'workstation']])('%s is locked until %s', (item, from) => {
    const s = (name: string) => at(name, { cycles: rich })
    expect(ask(s(names[names.indexOf(from) - 1]!), { kind: 'buy', item, levels: 1 })).toEqual({ allowed: false, reason: 'locked' })
    expect(ask(s(from), { kind: 'buy', item, levels: 1 })).toMatchObject({ allowed: true })
  })
  // @spec ECO-PART-011
  test('a purchase buys from 1 to 1,000 levels', () => {
    const s = at('logicGate', { cycles: rich })
    expect(offered(s, { kind: 'buy', item: 'core', levels: 1000 })).toMatchObject({ allowed: true })
    for (const levels of [0, -1, 1001]) expect(attempt([take('core', levels, '1')], { state: s }), String(levels)).toEqual({ result: 'fault', cause: 'malformed' })
  })
  // @spec ECO-PART-012
  test('a quote says how many levels the balance pays for', () => {
    const most = (s: ReturnType<typeof at>, item: string) => offered(s, { kind: 'buy', item, levels: 1 }).most
    expect(most(at('logicGate', { cycles: '559' }), 'core')).toBe(2)
    expect(most(at('logicGate', { cycles: '560' }), 'core')).toBe(3)
    expect(most(at('logicGate', { cycles: rich }), 'core')).toBe(1000)
    expect(most(at('logicGate', { cycles: rich, cores: 9_990 }), 'core')).toBe(10)
    expect(most(at('processor', { cycles: rich, coolers: 20 }), 'cooler')).toBe(4)
    expect(most(at('register', { cycles: '57600' }), 'clock')).toBe(2) // (800 + 6,400) × 8
    expect(offered(at('register', { cycles: rich }), { kind: 'overclock' })).not.toHaveProperty('most')
  })
  // @spec ECO-PART-013
  test('coolers lengthen the next paid absence', () => {
    const s = at('processor', { coolers: 3 }), r = after([gone(20_000)], { state: s })
    expect(r.away).toEqual({ used: 9900, allowance: 9900 })
    expect(BigInt(r.operations) - BigInt(s.operations)).toBe(9900n * 15n * BigInt(s.speed))
    // An absence that is already open keeps its allowance.
    expect(after([gone(20_000)], { state: at('processor', { coolers: 3, away: { used: 5, allowance: 7200 } }) }).away).toEqual({ used: 7200, allowance: 7200 })
  })
  // @spec ECO-PART-014
  test('the worked example of the design comes out exactly', () => {
    const old = machine({ cores: 30, memory: 20, operations: '999000', cycles: '5000', unlocks: ['parallelism', 'logicGate', 'register'].map(f => unlocked(f)) })
    expect(evaluateFoundation([buy('core', '36000')], { state: { ...old, cycles: '36000' } })).toMatchObject({ result: 'complete' })
    const moved = after([wait(0)], { state: old }), price = (s: typeof moved, levels: number) => offered({ ...s, cycles: rich }, { kind: 'buy', item: 'core', levels }).price
    expect(moved).toMatchObject({ cycles: '40000', operations: '999000', supplies: 0 })
    expect(rates(moved)).toEqual({ operationsMilli: '2500000', cyclesMilli: '2500000' })
    expect(price(moved, 1)).toBe('288000')
    const later = after([wait(1)], { state: old })
    expect(later).toMatchObject({ operations: '1001500', cycles: '3400000', supplies: 30, speed: '1000', priceLevel: '640' })
    expect(rates(later)).toEqual({ operationsMilli: '400000000', cyclesMilli: '400000000' })
    expect(price(later, 1)).toBe('23040000')
    expect(price(later, 10)).toBe('306816000')
  })
  // @spec ECO-PART-015
  test('a quote says how much of production each part makes, and lists power only once it exists', () => {
    const buy = (s: ReturnType<typeof at>) => offered({ ...s, cycles: rich }, { kind: 'buy', item: 'core', levels: 1 }), shares = (core: number, memory: number, supply?: number) => [{ item: 'core', bps: core }, { item: 'memory', bps: memory }, ...(supply === undefined ? [] : [{ item: 'supply', bps: supply }])]
    expect(buy(at('register', { cores: 3, memory: 2 })).present.shares).toEqual(shares(6000, 4000))
    expect(buy(at('adder', { cores: 3, memory: 2, supplies: 3 })).present.shares).toEqual(shares(3750, 2500, 3750))
    expect(buy(at('adder'))).toMatchObject({ present: { shares: shares(3333, 3333, 3333) }, shares: shares(5000, 2500, 2500) }) // Rounded down, so they need not add up to 10,000.
    expect(buy(at('register', { upgrades: [{ item: 'clock', level: 20, bonus: 10_000 }] })).present.shares).toEqual(shares(6666, 3333))
    // Nothing holds a rule 2 machine back, so nothing is named as a limit.
    expect(buy(at('adder'))).not.toHaveProperty('limiting')
    expect(buy(at('adder')).present).not.toHaveProperty('limiting')
  })
  // @spec ECO-PART-016
  test('Overclock triples Operations and doubles Cycles for ten seconds, free of charge', () => {
    const s = at('logicGate'), start = boost(), r = play([start, wait(11)], { state: s })
    expect(r.state).toMatchObject({ operations: String(1000 + 300 + 10), cycles: String(200 + 10), cooldownUntil: 120 })
    expect(r.effects).toEqual([{ sourceId: start.eventId, kind: 'boostStarted', targetId: 'overclock', tick: 0, ordinal: 0, level: 1 }, { sourceId: start.eventId, kind: 'boostEnded', targetId: 'overclock', tick: 10, ordinal: 1, level: 0 }])
  })
  // @spec ECO-PART-017
  test('Overclock cools down for two minutes from its start', () => {
    expect(attempt([boost(), boost(119)], { state: at('logicGate') })).toEqual({ result: 'reject', index: 1, reason: 'cooling' })
    expect(attempt([boost(), boost(120)], { state: at('logicGate') })).toMatchObject({ result: 'complete' })
  })
})

describe('no purchase is empty', () => {
  /** Machines at every stage, balanced and as lopsided as the rules allow, with and without upgrades. */
  const all = names.slice(1).flatMap(name => [[1, 1, 1], [9_999, 1, 1], [1, 9_999, 1], [1, 1, 9_999], [300, 200, 250], [9_999, 9_999, 9_999]].flatMap(([cores, memory, supplies]) => [0, 49].map(level => at(name, {
    cycles: '9'.repeat(60), cores: cores!, memory: memory!, supplies: names.indexOf(name) >= 2 ? supplies! : 0,
    upgrades: level ? machines.upgrades.filter(u => names.indexOf(u.from) <= names.indexOf(name)).map(u => ({ item: u.item, level, bonus: level * u.bonus })) : []
  }))))
  const gain = (s: ReturnType<typeof at>, action: Parameters<typeof offered>[1], of: 'operationsMilli' | 'cyclesMilli') => { const q = offered(s, action); return BigInt(q.rates[of]) - BigInt(q.present.rates[of]) }
  const open = (from?: string) => all.filter(s => !from || s.unlocks.some(u => u.feature === from))
  // @spec ECO-PART-018
  test.each(['core', 'memory', 'supply', 'clock', 'bandwidth', 'regulator', 'vector'])('one more level of %s always raises Operations', item => {
    const from = machines.parts.find(p => p.item === item)?.from ?? machines.upgrades.find(u => u.item === item)?.from
    expect(open(from).length).toBeGreaterThan(20)
    for (const s of open(from)) expect(gain(s, { kind: 'buy', item, levels: 1 }, 'operationsMilli') > 0n, `${s.unlocks.length} stages, ${s.cores} ${s.memory} ${s.supplies}, ${s.upgrades.length} upgrades`).toBe(true)
  })
  // @spec ECO-PART-019
  test('one more level of cache always raises Cycles', () => {
    for (const s of open('computer')) expect(gain(s, { kind: 'buy', item: 'cache', levels: 1 }, 'cyclesMilli') > 0n).toBe(true)
  })
  // @spec ECO-PART-020
  test.each(machines.research.map(p => [p.feature, p.from]))('every level of %s raises both rates', (item, from) => {
    for (const s of [...open(from), at('logicGate')].filter(s => s.unlocks.some(u => u.feature === from))) for (const of of ['operationsMilli', 'cyclesMilli'] as const) expect(gain({ ...s, cycles: '9'.repeat(60) }, { kind: 'startResearch', item }, of) > 0n).toBe(true)
  })
  // @spec ECO-PART-018
  test('the first power upgrade is worth something the moment power opens', () => {
    const s = after([wait(1)], { state: at('register', { operations: before('adder') }) })
    expect(gain({ ...s, cycles: rich }, { kind: 'buy', item: 'regulator', levels: 1 }, 'operationsMilli')).toBe(250_000n) // 5% of one supply at speed 1,000.
  })
})

describe('upgrades', () => {
  const own = (item: string, level: number, bonus = level * 500) => ({ item, level, bonus })
  // @spec ECO-UP-001
  test.each([['clock', 800n, 3n], ['bandwidth', 600n, 3n], ['regulator', 800n, 3n], ['cache', 4000n, 3n], ['vector', 4000n, 3n], ['capacitor', 2000n, 2n]])('%s follows its price formula', (item, base, power) => {
    const s = at('workstation', { priceLevel: '7', cycles: rich, upgrades: [own(item, 2)] })
    expect(offered(s, { kind: 'buy', item, levels: 1 }).price).toBe(String(base * 3n ** power * 7n))
    expect(offered(s, { kind: 'buy', item, levels: 3 }).price).toBe(String(base * (3n ** power + 4n ** power + 5n ** power) * 7n))
    expect(offered({ ...s, upgrades: [] }, { kind: 'buy', item, levels: 1 }).price).toBe(String(base * 7n))
  })
  // @spec ECO-UP-002
  test('levels keep what they gave when they were bought', () => {
    const s = at('register', { cycles: rich }), weaker = changed(c => { c.upgrades[0]!.bonus = 100 }), clock = (r: typeof s) => r.upgrades.find(u => u.item === 'clock')
    const first = after([take('clock', 2, '57600')], { state: s })
    expect(clock(first)).toEqual(own('clock', 2, 1000))
    expect(clock(after([take('clock', 1, '172800')], { state: first, catalog: weaker }))).toEqual(own('clock', 3, 1100))
    // The list follows the catalog, whatever was bought first.
    expect(after([take('bandwidth', 1, '4800'), take('clock', 1, '6400')], { state: s }).upgrades).toEqual([own('clock', 1), own('bandwidth', 1)])
  })
  // @spec ECO-UP-003
  test.each([['clock', { cores: 10, memory: 90, supplies: 90 }], ['bandwidth', { cores: 90, memory: 10, supplies: 90 }], ['regulator', { cores: 90, memory: 90, supplies: 10 }]])('%s improves every part of its kind', (item, parts) => {
    const s = at('adder', { ...parts, speed: '1' }) // 50 from ten parts and 900 from the others.
    expect(rates(s).operationsMilli).toBe('950000')
    expect(rates({ ...s, upgrades: [own(item, 1, 333)] }).operationsMilli).toBe('951665')
    if (item === 'regulator') expect(rates({ ...s, upgrades: [own(item, 1)], research: [{ feature: 'lowPower', level: 1, bonusBps: 500 }] }).operationsMilli).toBe('955125') // 50 × 1.05 × 1.05
  })
  // @spec ECO-UP-004, ECO-UP-005
  test('vector units raise only Operations and cache raises only Cycles', () => {
    const s = at('workstation', { supplies: 9, speed: '1' })
    expect(rates({ ...s, upgrades: [own('vector', 2)] })).toEqual({ operationsMilli: '60500', cyclesMilli: '55000' })
    expect(rates({ ...s, upgrades: [own('cache', 3)] })).toEqual({ operationsMilli: '55000', cyclesMilli: '63250' })
  })
  // @spec ECO-UP-006
  test('capacitors lengthen Overclock, also while away', () => {
    const s = at('processor', { upgrades: [own('capacitor', 2, 120)] }), r = play([boost(), gone(500)], { state: s })
    expect(r.effects.map(e => [e.kind, e.tick])).toEqual([['boostStarted', 0], ['boostEnded', 130]])
    expect(BigInt(r.state.operations) - BigInt(s.operations)).toBe((130n * 3n + 370n) * 15n * BigInt(s.speed))
  })
  // @spec ECO-UP-007
  test('capacitors bought during Overclock make it longer at once', () => {
    const s = at('processor', { cycles: rich, priceLevel: '1' }), start = boost()
    expect(after([boost(), take('capacitor', 1, '2000', 5)], { state: s })).toMatchObject({ boost: { endTick: 70 }, cooldownUntil: 120 })
    expect(after([boost(), take('capacitor', 2, '10000', 9)], { state: s }).boost!.endTick).toBe(130)
    expect(after([boost(), take('capacitor', 1, '2000', 5), boost(115)], { state: s }).boost!.endTick).toBe(120 + 70)
    // It ends once, at the later end, just as if the capacitor had been there from the start.
    const r = play([start, take('capacitor', 1, '2000', 5), wait(100)], { state: s })
    expect(r.effects.filter(e => e.kind === 'boostEnded')).toMatchObject([{ sourceId: start.eventId, tick: 70 }])
    // An Overclock that is over does not come back.
    expect(after([boost(), take('capacitor', 1, '2000', 10)], { state: s })).not.toHaveProperty('boost')
    expect(after([boost(), take('core', 1, '40', 5)], { state: s }).boost!.endTick).toBe(10)
  })
  // @spec ECO-UP-008
  test('starting again while it runs moves the end, and never closer', () => {
    const s = at('processor', { upgrades: [own('capacitor', 10, 600)] })
    expect(attempt([boost(), boost(119)], { state: s })).toEqual({ result: 'reject', index: 1, reason: 'cooling' })
    expect(after([boost(), boost(120)], { state: s })).toMatchObject({ boost: { endTick: 730 }, cooldownUntil: 240 })
    const shorter = { ...s, boost: { startId: 'long', endTick: 5000, cyclesFactor: 2, opsFactor: 3 } }
    expect(after([boost()], { state: shorter }).boost!.endTick).toBe(5000)
  })
  // @spec ECO-UP-009
  test('an Overclock that was started again ends once', () => {
    const second = boost(120), r = play([boost(), second, wait(1000)], { state: at('processor', { upgrades: [own('capacitor', 10, 600)] }) })
    expect(r.effects.filter(e => e.kind === 'boostEnded')).toMatchObject([{ sourceId: second.eventId, tick: 730 }])
  })
  // @spec ECO-UP-010
  test('the example of the design comes out exactly', () => {
    const s = at('adder', { cores: 30, memory: 20, supplies: 30, cycles: '1408000' }), rate = (r: typeof s) => rates(r).operationsMilli
    expect(rate(s)).toBe('400000000')
    for (const [item, price] of [['clock', '512000'], ['bandwidth', '384000'], ['regulator', '512000']] as const) expect(offered(s, { kind: 'buy', item, levels: 1 }).price).toBe(price)
    const one = after([take('clock', 1, '512000')], { state: s }), two = after([take('bandwidth', 1, '384000')], { state: one }), all = after([take('regulator', 1, '512000')], { state: two })
    expect(rate(one)).toBe('407500000')
    expect(rate(two)).toBe('412500000')
    expect(all.cycles).toBe('0')
    expect(rate(all)).toBe('420000000')
  })
})

describe('research', () => {
  const done = (feature: string, level: number, bonusBps = level * 500) => ({ feature, level, bonusBps })
  // @spec ECO-LAB-001, ECO-LAB-002
  test.each([['parallelism', 200, 1, 180], ['lowPower', 20_000, 2, 600], ['pipelining', 500_000, 2, 1200]])('%s follows its price and time formulas', (item, base, power, seconds) => {
    const s = at('workstation', { cycles: rich, priceLevel: '3', research: [done(item, 3)], tick: 50 }), cost = String(base * 4 ** power * 3), e = begin(item, cost)
    const r = play([e], { state: s })
    expect(r.state.job).toEqual({ startId: e.eventId, feature: item, level: 4, dueTick: 50 + 4 * seconds, paid: cost, bonusBps: 500 })
    expect(r.effects).toEqual([{ sourceId: e.eventId, kind: 'jobStarted', targetId: item, tick: 50, ordinal: 0, cyclesDelta: `-${cost}`, level: 4 }])
  })
  // @spec ECO-LAB-003
  test('a finished level banks the points it was started with', () => {
    const job = { startId: 'j', feature: 'parallelism', level: 3, dueTick: 5, paid: '600', bonusBps: 700 }, r = play([wait(5)], { state: at('workstation', { research: [done('parallelism', 2), done('pipelining', 1)], job }) })
    expect(r.state.research).toEqual([done('parallelism', 3, 1700), done('pipelining', 1)])
    expect(r.state).not.toHaveProperty('job')
    expect(r.effects).toEqual([{ sourceId: 'j', kind: 'jobFinished', targetId: 'parallelism', tick: 5, ordinal: 0, level: 3 }])
  })
  // @spec ECO-LAB-004
  test('points add up by what they raise', () => {
    const s = at('workstation', { cores: 9, memory: 9, supplies: 1, speed: '1' })
    expect(rates({ ...s, research: [done('parallelism', 2), done('pipelining', 3)] }).operationsMilli).toBe('118750') // 95 × 1.25
    expect(rates({ ...s, research: [done('parallelism', 2), done('lowPower', 1)] }).operationsMilli).toBe('104775') // (90 + 5 × 1.05) × 1.1
  })
  // @spec ECO-LAB-005
  test.each([['parallelism', undefined, 'logicGate'], ['lowPower', 'processor', 'computer'], ['pipelining', 'computer', 'workstation']])('%s is locked until its stage', (item, early, from) => {
    expect(ask(at(early, { cycles: rich }), { kind: 'startResearch', item })).toEqual({ allowed: false, reason: 'locked' })
    expect(ask(at(from, { cycles: rich }), { kind: 'startResearch', item })).toMatchObject({ allowed: true })
  })
  // @spec ECO-LAB-006
  test('the last level counts a running one', () => {
    const s = (level: number, running?: string) => at('workstation', { cycles: rich, research: [done('parallelism', level)], ...(running ? { job: { startId: 'j', feature: running, level: 10, dueTick: 9, paid: '1', bonusBps: 500 } } : {}) })
    const reason = (x: ReturnType<typeof s>) => ask(x, { kind: 'startResearch', item: 'parallelism' })
    expect(reason(s(9))).toMatchObject({ allowed: true })
    expect(reason(s(10))).toEqual({ allowed: false, reason: 'maxLevel' })
    expect(reason(s(9, 'parallelism'))).toEqual({ allowed: false, reason: 'maxLevel' })
    expect(reason(s(9, 'lowPower'))).toEqual({ allowed: false, reason: 'slotBusy' })
  })
})

describe('research plans', () => {
  const s = (changes = {}) => at('computer', { priceLevel: '1', speed: '1', ...changes }), starts = (r: ReturnType<typeof play>) => r.effects.filter(e => e.kind === 'jobStarted').map(e => [e.sourceId, e.tick])
  // @spec ECO-PLAN-001, ECO-RES-012
  test('the first possible project of the list starts', () => {
    const first = (order: string[], ceiling: string, changes = {}) => starts(play([planOn(order, ceiling), wait(1)], { state: s({ cycles: rich, ...changes }) }))[0]?.[0]
    expect(first(['lowPower', 'parallelism'], '99999')).toBe('repeat.lowPower.1')
    expect(first(['lowPower', 'parallelism'], '20000')).toBe('repeat.lowPower.1') // exactly the highest price
    expect(first(['lowPower', 'parallelism'], '19999')).toBe('repeat.parallelism.1')
    expect(first(['pipelining', 'parallelism'], rich)).toBe('repeat.parallelism.1') // not open yet
    expect(first(['parallelism', 'lowPower'], rich, { research: [{ feature: 'parallelism', level: 10, bonusBps: 5000 }] })).toBe('repeat.lowPower.1')
  })
  // @spec ECO-PLAN-002
  test('a project starts on the first second that can pay for it', () => {
    // 15 Cycles a second towards 200, then towards 400 while the first level runs.
    expect(starts(play([planOn(['parallelism'], '400'), wait(400)], { state: s() }))).toEqual([['repeat.parallelism.1', 14], ['repeat.parallelism.2', 194]])
    expect(starts(play([planOn(['parallelism'], '400'), gone(400)], { state: s({ cycles: '199' }) }))[0]).toEqual(['repeat.parallelism.1', 1])
  })
  // @spec ECO-PLAN-003
  test('nothing cheaper starts while the first project is saved for', () => {
    const r = play([planOn(['lowPower', 'parallelism'], '20000'), wait(1333)], { state: s() })
    expect(starts(r)).toEqual([])
    expect(r.state.cycles).toBe('19995')
    expect(starts(play([planOn(['lowPower', 'parallelism'], '20000'), wait(1334)], { state: s() }))).toEqual([['repeat.lowPower.1', 1334]])
  })
  // @spec ECO-PLAN-004
  test('the first check comes one second after the plan is set', () => {
    expect(starts(play([planOn(['parallelism'], '200')], { state: s({ cycles: rich }) }))).toEqual([])
    expect(starts(play([planOn(['parallelism'], '200', 7), wait(1)], { state: s({ cycles: rich }) }))).toEqual([['repeat.parallelism.1', 8]])
  })
  // @spec ECO-PLAN-005
  test('a new plan replaces the old one', () => {
    const r = play([planOn(['parallelism'], '200'), planOn(['lowPower'], '70000'), wait(1)], { state: s({ cycles: rich }) })
    expect(r.state.plan).toEqual({ order: ['lowPower'], ceiling: '70000' })
    expect(starts(r)).toEqual([['repeat.lowPower.1', 1]])
  })
  // @spec ECO-PLAN-006, ECO-PLAN-007
  test('turning a plan off leaves the running project alone, and may be repeated', () => {
    const on = after([planOn(['parallelism'], '400'), wait(1)], { state: s({ cycles: '1000' }) }), off = after([planOff()], { state: on })
    expect(off).not.toHaveProperty('plan')
    expect(off.job).toEqual(on.job)
    expect(starts(play([planOff(), wait(500)], { state: on }))).toEqual([])
    expect(after([planOff()], { state: off })).toEqual(off)
  })
  // @spec ECO-PLAN-008, ECO-PLAN-009
  test('before Computer a plan repeats one open project', () => {
    const early = at('processor'), locked = { result: 'reject', index: 0, reason: 'locked' }
    expect(attempt([planOn(['parallelism'], '1')], { state: early })).toMatchObject({ result: 'complete' })
    expect(attempt([planOn(['parallelism', 'lowPower'], '1')], { state: early })).toEqual(locked)
    expect(attempt([planOn(['lowPower'], '1')], { state: early })).toEqual(locked)
    expect(attempt([planOn(['parallelism'], '1')], { state: at(undefined) })).toEqual(locked)
  })
  // @spec ECO-PLAN-010
  test('from Computer on a plan may name projects that open later', () => {
    expect(after([planOn(['pipelining', 'lowPower', 'parallelism'], '5')], { state: s() }).plan!.order).toEqual(['pipelining', 'lowPower', 'parallelism'])
  })
  // @spec ECO-PLAN-011
  test.each([['empty', []], ['repeating', ['parallelism', 'parallelism']], ['unknown', ['magic']]])('%s: the list is malformed', (_name, order) => {
    expect(attempt([planOn(['parallelism'], '5')], { state: s() })).toMatchObject({ result: 'complete' })
    expect(attempt([planOn(order, '5')], { state: s() })).toEqual({ result: 'fault', cause: 'malformed' })
  })
  // @spec ECO-PLAN-012
  test('a plan stays when nothing can start', () => {
    const plan = { order: ['parallelism'], ceiling: '199' }, r = play([wait(1000)], { state: s({ plan }) })
    expect(r.state.plan).toEqual(plan)
    expect(r.effects).toEqual([])
  })
  // @spec ECO-PLAN-013
  test('a project that opens during the wait comes first', () => {
    // Workstation is reached while the machine saves for low-power design.
    const state = s({ plan: { order: ['pipelining', 'lowPower'], ceiling: '600000' }, operations: String(10n ** 15n - 80n) })
    const free = changed(c => { c.stages[5]!.speed = 1; c.stages[5]!.prices = 1; c.research[2]!.baseCost = '200' })
    expect(starts(play([wait(13)], { state, catalog: free }))).toEqual([])
    expect(starts(play([wait(14)], { state, catalog: free }))).toEqual([['repeat.pipelining.1', 14]])
  })
})

describe('moving from rule 1', () => {
  const past = (...f: string[]) => f.map((x, i) => unlocked(x, i)), register = past('parallelism', 'logicGate', 'register')
  // @spec ECO-ENTER-001
  test('a save moves first and earns afterwards under the new rules', () => {
    const old = machine({ tick: 70, operations: '20000', unlocks: register })
    expect(after([wait(0)], { state: old })).toMatchObject({ stateVersion: 2, tick: 70, operations: '20000' })
    expect(after([wait(10)], { state: old })).toMatchObject({ tick: 80, operations: '21000' })
    // Only an evaluation moves a save. A quote never does.
    expect(ask(old as never, { kind: 'overclock' })).toEqual({ result: 'fault', cause: 'versionMismatch' })
  })
  // @spec ECO-ENTER-002
  test('what the player has stays', () => {
    const kept = { tick: 70, operations: '20000', opsRemainder: 321, cores: 7, memory: 5, boost: { startId: 'b', endTick: 75, cyclesFactor: 2, opsFactor: 3 }, cooldownUntil: 180, away: { used: 9, allowance: 7200 }, unlocks: register }
    expect(after([], { state: machine(kept) })).toMatchObject(kept)
  })
  // @spec ECO-ENTER-003
  test('Parallelism goes on as a project', () => {
    const job = { startId: 'repeat.parallelism.3', level: 3, dueTick: 99, paid: '600', bonusBps: 500 }
    const r = after([], { state: researcher({ researchLevel: 2, researchBonusBps: 1000, job }) })
    expect(r).toMatchObject({ research: [{ feature: 'parallelism', level: 2, bonusBps: 1000 }], job: { ...job, feature: 'parallelism' } })
    expect(r).not.toHaveProperty('researchLevel')
    expect(after([], { state: researcher() }).research).toEqual([])
  })
  // @spec ECO-ENTER-004, ECO-ENTER-005
  test('stages reached before the move give their factors, without a second record', () => {
    const r = play([], { state: machine({ operations: '20000', cycles: '10', cyclesRemainder: 500, unlocks: register }) })
    expect(r.state).toMatchObject({ speed: '10', priceLevel: '8', cycles: '84', cyclesRemainder: 0, unlocks: register })
    expect(r.effects.map(e => [e.kind, e.targetId, e.tick])).toEqual([['advance', 'logicGate', 0], ['advance', 'register', 0]])
  })
  // @spec ECO-ENTER-006
  test('a machine that is far ahead reaches every stage it has earned at once', () => {
    const r = play([], { state: machine({ tick: 5, operations: '2000000000', cores: 300, memory: 200, cycles: '1', unlocks: register }) })
    expect(r.effects.map(e => [e.kind, e.targetId])).toEqual([['advance', 'logicGate'], ['advance', 'register'], ['unlock', 'adder'], ['grant', 'supply'], ['unlock', 'processor']])
    expect(r.state).toMatchObject({ speed: '100000', priceLevel: '51200', cycles: '51200', supplies: 300 })
    expect(r.state.unlocks.slice(3)).toEqual([reached('adder', 5), reached('processor', 5)])
  })
  // @spec ECO-ENTER-007
  test('a moved save has no plan, coolers or upgrades', () => {
    const r = after([], { state: researcher({ repeatCeiling: '2000' }) })
    expect(r).toMatchObject({ coolers: 0, upgrades: [] })
    expect(r).not.toHaveProperty('plan')
    expect(r).not.toHaveProperty('repeatCeiling')
  })
  // @spec ECO-ENTER-008
  test('no save is slower after the move', () => {
    for (const [cores, memory] of [[1, 1], [3, 1], [30, 20], [700, 90], [1000, 1000]] as const) for (const operations of ['0', '5000', '30000', '5000000', '3000000000', '1'.padEnd(20, '0')]) for (const boosted of [false, true]) {
      const goals = ([['parallelism', 1000], ['logicGate', 1000], ['register', 10_000]] as const).filter(g => Number(operations) >= g[1]).map(g => unlocked(g[0]))
      const old = machine({ cores, memory, operations, researchLevel: 1, researchBonusBps: 500, unlocks: goals, ...(boosted ? { boost: { startId: 'b', endTick: 9, cyclesFactor: 2, opsFactor: 3 } } : {}) }), now = rates(after([], { state: old }))
      const was = Math.min(cores * 8, memory * 12) * 1050
      expect(Number(now.operationsMilli), `${cores} ${memory} ${operations}`).toBeGreaterThanOrEqual(was * (boosted ? 3 : 1))
      expect(Number(now.cyclesMilli)).toBeGreaterThanOrEqual(was * (boosted ? 2 : 1))
    }
  })
})

describe('moving between two rule 2 catalogs', () => {
  const faster: MachinesCatalog = { ...machines, catalogId: 'machines.2', upgrades: machines.upgrades.map(u => ({ ...u, bonus: 100 })), stages: machines.stages.map(s => s.feature === 'register' || s.feature === 'adder' ? { ...s, speed: 500, prices: 300 } : s) }
  // @spec CAT-MIG-013, CAT-MIG-014
  test('a save keeps the factors and points it has, and a later stage brings the new ones', () => {
    const before = at('register', { cycles: '700', operations: '999990', upgrades: [{ item: 'clock', level: 2, bonus: 1000 }] })
    expect(after([], { state: before, catalog: faster })).toEqual(before)
    const next = after([wait(1)], { state: before, catalog: faster })
    expect(next).toMatchObject({ speed: '5000', priceLevel: '2400', cycles: String((700 + 105) * 300), upgrades: before.upgrades })
    expect(next.unlocks.at(-1)).toEqual(reached('adder', 1, 'machines.2'))
  })
  // @spec CAT-MIG-013
  test('a new stage whose goal is already passed is reached at once', () => {
    const longer = { ...faster, stages: [...faster.stages.slice(0, 2), { feature: 'extra', operations: '20000', speed: 5, prices: 4 }, ...faster.stages.slice(2)] }
    expect(after([], { state: at('register', { cycles: '10', operations: '50000' }), catalog: longer })).toMatchObject({ tick: 0, speed: '50', priceLevel: '32', cycles: '40' })
  })
})

// The engine's general promises hold for rule 2 as well.
describe('calls under rule 2', () => {
  // @spec ECO-CON-006, ECO-NUM-008
  test.each([1, 2, 5])('a history in pieces of %i matches the whole', allowance => {
    const events = [boost(), wait(40), take('core', 2, '200', 80), planOn(['parallelism'], '900', 60), gone(9000), begin('parallelism', '1'), wait(5)].filter(e => e.action.kind !== 'startResearch'), whole = play(events, { state: at('logicGate') })
    const input = inputOf(events, { state: at('logicGate'), allowance }), effects: unknown[] = []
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
  // @spec ECO-NUM-004
  test('a stage that would overflow a balance fails instead', () => {
    expect(attempt([wait(1)], { state: at('logicGate', { operations: '9999', cycles: '9'.repeat(256) }) })).toEqual({ result: 'fault', cause: 'numericLimit' })
  })
  // @spec ECO-CON-010
  test.each([['speed', '0'], ['priceLevel', '0'], ['cores', 0], ['cyclesRemainder', 1000]])('a state with an impossible %s is refused', (field, value) => {
    expect(attempt([wait(0)], { state: at('register', { [field]: value }) })).toEqual({ result: 'fault', cause: 'invalidState' })
  })
  // @spec ECO-TIME-007
  test.skipIf(beyondOracle)('a quiet year with a plan takes few steps', () => {
    const r = play([gone(365 * 86_400)], { state: at('supercomputer', { plan: { order: ['parallelism'], ceiling: '1' } }) })
    expect(r.incomeIntervals).toBeLessThanOrEqual(2)
  })
})
