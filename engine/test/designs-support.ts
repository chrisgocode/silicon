import type { Cause, DesignsCatalog, DesignsQuote, DesignsResult, DesignsState, MachinesProposal, MachinesState, Raises, State } from '../src/index'
import type { MachinesEvent } from './machines-support'
import { bytes, engine, parse } from './support'
export { act, begin, boost, gone, planOff, planOn, take, wait } from './machines-support'
export type { MachinesEvent } from './machines-support'

type Up = DesignsCatalog['upgrades'][number]
type Design = DesignsCatalog['designs'][number]
const e = (lead: number, zeros: number) => `${lead}${'0'.repeat(zeros)}`
const up = (item: string, name: string, from: string, baseCost: string, raises: Raises, bonus: number, limit = 150, growth = 20): Up => ({ item, name, raises, from, baseCost, growth, bonus, limit })
const design = (item: string, name: string, from: string | undefined, needs: { core?: number; memory?: number; supply?: number }, baseCost: string, raises: Raises, bonus: number, grows?: Design['grows']): Design =>
  ({ item, name, raises, ...(from ? { from } : {}), needs: Object.entries(needs).map(([item, count]) => ({ item, count })) as Design['needs'], baseCost, bonus, ...(grows ? { grows } : {}) })
const study = (feature: string, name: string, from: string, baseCost: string, costPower: number, seconds: number, raises: Raises, bonusBps: number, limit: number) => ({ feature, name, raises, from, baseCost, costPower, seconds, bonusBps, limit })

/** The catalog of the design, typed by hand. A test compares it with the tables there and with the shipped file. */
export const designs: DesignsCatalog = {
  catalogId: 'machines.2', ruleVersion: 3, stateVersion: 3, minimumBuild: 1, startCycles: '100', awaySeconds: 7200,
  boost: { duration: 10, cooldown: 120, cyclesFactor: 2, opsFactor: 3 },
  parts: [{ item: 'core', baseCost: '40', rate: 5, limit: 10 ** 12 }, { item: 'memory', baseCost: '30', rate: 5, limit: 10 ** 12 }, { item: 'supply', baseCost: '30', rate: 5, limit: 10 ** 12, from: 'adder' }],
  milestones: [25, 100, 500, 2500, 10_000, 50_000, 250_000, 1_000_000, 5_000_000],
  upgrades: [
    up('clock', 'Clock speed', 'register', '1500', 'core', 1000), up('branch', 'Branch prediction', 'processor', '60000', 'operations', 500),
    up('vector', 'Vector units', 'workstation', '3000000', 'operations', 500), up('balancing', 'Load balancing', 'server', '60000000', 'core', 1000),
    up('bandwidth', 'Bandwidth', 'register', '1200', 'memory', 1000), up('prefetch', 'Prefetching', 'processor', '50000', 'cycles', 500),
    up('cache', 'Cache', 'computer', '300000', 'cycles', 500), up('correction', 'Error correction', 'server', '60000000', 'memory', 1000),
    up('regulator', 'Voltage regulators', 'adder', '8000', 'supply', 1000), up('cooler', 'Coolers', 'processor', '20000', 'awaySeconds', 900, 24, 16),
    up('capacitor', 'Capacitors', 'processor', '30000', 'overclockSeconds', 15, 60), up('voltage', 'Voltage', 'computer', '400000', 'overclock', 200, 40, 15),
    up('standby', 'Standby power', 'workstation', '3000000', 'away', 200, 50), up('hotswap', 'Hot-swap power', 'server', '60000000', 'supply', 1000)
  ],
  designs: [
    design('copper', 'Copper wiring', undefined, { core: 4 }, '1200', 'core', 20_000),
    design('refresh', 'Refresh circuit', undefined, { memory: 5 }, '3000', 'memory', 20_000),
    design('bus', 'Shared bus', 'register', { memory: 20 }, '20000', 'core', 100, { with: 'memory', every: 1, most: 20_000 }),
    design('trench', 'Trench capacitor', 'register', { core: 15 }, '50000', 'overclockLength', 10_000),
    design('carry', 'Carry lookahead', 'adder', { core: 30 }, '150000', 'core', 20_000),
    design('ground', 'Common ground', 'adder', { supply: 25 }, '800000', 'memory', 50, { with: 'supply', every: 1, most: 20_000 }),
    design('batch', 'Batch production', 'processor', { memory: 150 }, e(2, 9), 'partPrices', 6000),
    design('heatsink', 'Heat sink', 'processor', { supply: 500 }, e(8, 10), 'overclock', 6000),
    design('dualRail', 'Dual rail', 'processor', { supply: 500 }, e(8, 10), 'supply', 20_000),
    design('scheduler', 'Scheduler', 'computer', { core: 1500 }, e(1, 11), 'researchTime', 3000),
    design('sleep', 'Sleep mode', 'computer', { supply: 600 }, e(15, 11), 'away', 4000),
    design('paging', 'Paging', 'computer', { memory: 5000 }, e(8, 12), 'memory', 20_000),
    design('dualSocket', 'Dual socket', 'workstation', { core: 20_000 }, e(6, 13), 'operations', 10_000),
    design('process', 'Refined process', 'workstation', { memory: 50_000 }, e(25, 13), 'levels', 1000),
    design('knowledge', 'Shared knowledge', 'workstation', { memory: 80_000 }, e(8, 14), 'production', 100, { with: 'research', every: 1 }),
    design('grid', 'Power grid', 'workstation', { core: 100_000 }, e(2, 15), 'supply', 150, { with: 'core', every: 10_000, most: 20_000 }),
    design('cluster', 'Cluster', 'server', { core: 500_000 }, e(2, 17), 'core', 20_000),
    design('racks', 'Rack power', 'server', { supply: 400_000 }, e(2, 17), 'supply', 20_000),
    design('pool', 'Memory pool', 'server', { memory: 500_000 }, e(8, 17), 'memory', 20_000),
    design('contract', 'Bulk contract', 'server', { memory: 1_200_000 }, e(4, 18), 'partPrices', 6000),
    design('nightShift', 'Night shift', 'server', { supply: 15_000_000 }, e(3, 20), 'away', 5000),
    design('mesh', 'Mesh', 'server', { core: 40_000_000, supply: 40_000_000, memory: 50_000_000 }, e(15, 20), 'production', 10_000),
    design('fabric', 'Fabric', 'server', { core: 80_000_000, memory: 100_000_000, supply: 100_000_000 }, e(1, 22), 'production', 20_000)
  ],
  research: [
    study('parallelism', 'Parallelism', 'logicGate', '200', 1, 180, 'production', 500, 10), study('lithography', 'Lithography', 'processor', '8000', 2, 300, 'partPrices', 500, 10),
    study('lowPower', 'Low-power design', 'computer', '20000', 2, 300, 'supply', 2000, 10), study('pipelining', 'Pipelining', 'workstation', '500000', 2, 1200, 'production', 600, 20),
    study('cooling', 'Cooling theory', 'workstation', '300000', 2, 600, 'away', 500, 20), study('distributed', 'Distributed computing', 'server', '20000000', 2, 1800, 'production', 500, 1_000_000)
  ],
  planFrom: 'computer',
  stages: ([['logicGate', e(1, 3), 1, 1], ['register', e(1, 4), 10, 8], ['adder', e(6, 6), 100, 80], ['processor', e(6, 9), 100, 80], ['computer', e(8, 15), 100, 80], ['workstation', e(15, 19), 100, 80], ['server', e(8, 26), 250, 200], ['supercomputer', e(14, 36), 100, 80]] as const)
    .map(([feature, operations, speed, prices]) => ({ feature, operations, speed, prices }))
}
export const names = designs.stages.map(s => s.feature)
export const rich = '9'.repeat(100)
export const edited = (edit: (c: DesignsCatalog) => void) => { const c = structuredClone(designs); edit(c); return c }
/** Bonuses so small that any other bonus in a save stands, because a stronger catalog would raise it. */
export const weak = edited(c => { for (const x of [...c.upgrades, ...c.designs]) x.bonus = 1; for (const p of c.research) p.bonusBps = 1 })

type Answer = DesignsResult | { result: 'fault'; cause: Cause }
export interface Options { state?: DesignsState | MachinesState | State; catalog?: DesignsCatalog; mode?: 'solo' | 'season'; allowance?: number }
export const inputOf = (events: MachinesEvent[], o: Options = {}) => {
  const initialTick = o.state?.tick ?? 0
  return { context: { mode: o.mode ?? 'solo', initialTick, targetTick: initialTick + events.reduce((sum, e) => sum + e.deltaSeconds, 0), eventAllowance: o.allowance ?? 1_000_000 }, catalog: o.catalog ?? designs, events, ...(o.state ? { state: o.state } : {}) }
}
export const attempt = (events: MachinesEvent[], o: Options = {}) => parse<Answer>(engine.evaluate(bytes(inputOf(events, o))))
export function play(events: MachinesEvent[], o: Options = {}) {
  const r = attempt(events, o)
  if (r.result !== 'complete') throw new Error(`expected complete, got ${JSON.stringify(r)}`)
  return r
}
export const after = (events: MachinesEvent[], o: Options = {}) => play(events, o).state
export const ask = (state: DesignsState, action: MachinesProposal, catalog = designs) => parse<DesignsQuote>(engine.quote(bytes({ catalog, state, action })))
export function offered(state: DesignsState, action: MachinesProposal, catalog = designs) {
  const q = ask(state, action, catalog)
  if (!('allowed' in q) || !q.allowed) throw new Error(`expected an offer, got ${JSON.stringify(q)}`)
  return q
}
/** What a machine is worth now. Starting an Overclock that has cooled down is always allowed, so its quote always answers. */
export const present = (state: DesignsState, catalog = designs) => offered({ ...state, cooldownUntil: 0 }, { kind: 'overclock' }, catalog).present
export const buying = (state: DesignsState, item: string, levels = 1, catalog = designs) => offered({ ...state, cycles: rich }, { kind: 'buy', item, levels }, catalog)
export const reached = (stage: string, tick = 0, catalogId = 'machines.2') => ({ feature: stage, source: stage, catalogId, tick })
export const own = (item: string, level: number, bonus = level * designs.upgrades.find(u => u.item === item)!.bonus) => ({ item, level, bonus })
export const built = (...items: string[]) => items.map(item => ({ item, bonus: designs.designs.find(d => d.item === item)!.bonus }))
export const done = (feature: string, level: number, bonusBps = level * designs.research.find(p => p.feature === feature)!.bonusBps) => ({ feature, level, bonusBps })
/** A machine that has reached every stage up to the named one, with speed and price level to match. */
export function at(stage: string | undefined, changes: Partial<DesignsState> = {}): DesignsState {
  const passed = stage ? designs.stages.slice(0, names.indexOf(stage) + 1) : [], product = (k: 'speed' | 'prices') => String(passed.reduce((x, s) => x * BigInt(s[k]), 1n))
  return {
    stateVersion: 3, tick: 0, cycles: '0', operations: passed.at(-1)?.operations ?? '0', cyclesRemainder: 0, opsRemainder: 0, speed: product('speed'), priceLevel: product('prices'), cores: 1, memory: 1, supplies: stage && names.indexOf(stage) >= 2 ? 1 : 0,
    upgrades: [], designs: [], cooldownUntil: 0, research: [], unlocks: passed.map(s => reached(s.feature)), ...changes
  }
}
