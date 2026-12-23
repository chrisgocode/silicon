import type { Cause, MachinesAction, MachinesCatalog, MachinesEffect, MachinesProposal, MachinesQuote, MachinesState, Reason, State } from '../src/index'
import { bytes, engine, parse } from './support'

const percent = (item: string, raises: MachinesCatalog['upgrades'][number]['raises'], from: string, baseCost: string) => ({ item, raises, from, baseCost, costPower: 3, bonus: 500, limit: 50 })
export const machines: MachinesCatalog = {
  catalogId: 'machines.1', ruleVersion: 2, stateVersion: 2, minimumBuild: 1, startCycles: '100', awaySeconds: 7200,
  boost: { duration: 10, cooldown: 120, cyclesFactor: 2, opsFactor: 3 },
  parts: [{ item: 'core', baseCost: '40', rate: 5, limit: 10_000 }, { item: 'memory', baseCost: '30', rate: 5, limit: 10_000 }, { item: 'supply', baseCost: '40', rate: 5, limit: 10_000, from: 'adder' }],
  cooler: { baseCost: '20000', seconds: 900, limit: 24, from: 'processor' },
  upgrades: [
    percent('clock', 'core', 'register', '800'), percent('vector', 'operations', 'workstation', '4000'), percent('bandwidth', 'memory', 'register', '600'), percent('cache', 'cycles', 'computer', '4000'),
    percent('regulator', 'supply', 'adder', '800'), { item: 'capacitor', raises: 'overclock', from: 'processor', baseCost: '2000', costPower: 2, bonus: 60, limit: 60 }
  ],
  research: [
    { feature: 'parallelism', raises: 'production', from: 'logicGate', baseCost: '200', costPower: 1, seconds: 180, bonusBps: 500, limit: 10 },
    { feature: 'lowPower', raises: 'efficiency', from: 'computer', baseCost: '20000', costPower: 2, seconds: 600, bonusBps: 500, limit: 20 },
    { feature: 'pipelining', raises: 'production', from: 'workstation', baseCost: '500000', costPower: 2, seconds: 1200, bonusBps: 500, limit: 20 }
  ],
  planFrom: 'computer',
  stages: ([['logicGate', '1', 3, 1, 1], ['register', '1', 4, 10, 8], ['adder', '1', 6, 100, 80], ['processor', '1', 9, 100, 80], ['computer', '1', 12, 100, 80], ['workstation', '1', 15, 100, 80], ['server', '1', 19, 250, 200], ['supercomputer', '3', 23, 100, 80]] as const)
    .map(([feature, first, zeros, speed, prices]) => ({ feature, operations: `${first}${'0'.repeat(zeros)}`, speed, prices }))
}
export const names = machines.stages.map(s => s.feature)

export interface MachinesEvent { eventId: string; deltaSeconds: number; activity: 'active' | 'away'; action: MachinesAction | { kind: 'wait' } }
let n = 0
export const act = (action: MachinesEvent['action'], after = 0, activity: MachinesEvent['activity'] = 'active'): MachinesEvent => ({ eventId: `m${++n}`, deltaSeconds: after, activity, action })
export const wait = (seconds: number) => act({ kind: 'wait' }, seconds)
export const gone = (seconds: number) => act({ kind: 'wait' }, seconds, 'away')
export const take = (item: string, levels: number, quotedCost: string, after = 0) => act({ kind: 'buy', item, levels, quotedCost }, after)
export const boost = (after = 0) => act({ kind: 'overclock' }, after)
export const begin = (item: string, quotedCost: string, after = 0) => act({ kind: 'startResearch', item, quotedCost }, after)
export const planOn = (order: string[], ceiling: string, after = 0) => act({ kind: 'planOn', order, ceiling }, after)
export const planOff = (after = 0) => act({ kind: 'planOff' }, after)

type Answer =
  | { result: 'complete'; state: MachinesState; effects: MachinesEffect[]; incomeIntervals: number }
  | { result: 'yield'; continuation: unknown; effects: MachinesEffect[] } | { result: 'reject'; index: number; reason: Reason } | { result: 'fault'; cause: Cause }
export interface Options { state?: MachinesState | State; catalog?: MachinesCatalog; mode?: 'solo' | 'season'; allowance?: number }
export const inputOf = (events: MachinesEvent[], o: Options = {}) => {
  const initialTick = o.state?.tick ?? 0
  return { context: { mode: o.mode ?? 'solo', initialTick, targetTick: initialTick + events.reduce((sum, e) => sum + e.deltaSeconds, 0), eventAllowance: o.allowance ?? 1_000_000 }, catalog: o.catalog ?? machines, events, ...(o.state ? { state: o.state } : {}) }
}
export const attempt = (events: MachinesEvent[], o: Options = {}) => parse<Answer>(engine.evaluate(bytes(inputOf(events, o))))
export function play(events: MachinesEvent[], o: Options = {}) {
  const r = attempt(events, o)
  if (r.result !== 'complete') throw new Error(`expected complete, got ${JSON.stringify(r)}`)
  return r
}
export const after = (events: MachinesEvent[], o: Options = {}) => play(events, o).state
export const ask = (state: MachinesState, action: MachinesProposal, catalog = machines) => parse<MachinesQuote>(engine.quote(bytes({ catalog, state, action })))
export function offered(state: MachinesState, action: MachinesProposal, catalog = machines) {
  const q = ask(state, action, catalog)
  if (!('allowed' in q) || !q.allowed) throw new Error(`expected an offer, got ${JSON.stringify(q)}`)
  return q
}
export const reached = (stage: string, tick = 0, catalogId = 'machines.1') => ({ feature: stage, source: stage, catalogId, tick })
/** A machine that has reached every stage up to the named one, with speed and price level to match. */
export function at(stage: string | undefined, changes: Partial<MachinesState> = {}): MachinesState {
  const passed = stage ? machines.stages.slice(0, names.indexOf(stage) + 1) : [], product = (k: 'speed' | 'prices') => String(passed.reduce((x, s) => x * BigInt(s[k]), 1n))
  return {
    stateVersion: 2, tick: 0, cycles: '0', operations: passed.at(-1)?.operations ?? '0', cyclesRemainder: 0, opsRemainder: 0, speed: product('speed'), priceLevel: product('prices'), cores: 1, memory: 1, supplies: stage && names.indexOf(stage) >= 2 ? 1 : 0, coolers: 0,
    upgrades: [], cooldownUntil: 0, research: [], unlocks: passed.map(s => reached(s.feature)), ...changes
  }
}
