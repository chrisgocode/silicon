import type { Cause, DesignsState, MachinesState, SkillsCatalog, SkillsEffect, SkillsEvent, SkillsProposal, SkillsQuote, SkillsReason, SkillsState, State } from '../src/index'
import { designs } from './designs-support'
import * as M from './machines-support'
import { bytes, engine, parse } from './support'
export { built, done, own, rich } from './designs-support'
export { begin, boost, gone, planOff, planOn, take, wait } from './machines-support'
export type { SkillsEvent } from '../src/index'

type Stage = SkillsCatalog['stages'][number]
type Skill = SkillsCatalog['tree'][number]['places'][number][number]
const e = (lead: number, zeros: number) => `${lead}${'0'.repeat(zeros)}`
const stage = (feature: string, operations: string, speed: number, prices: number, insights = 0, ...steps: [string, number][]): Stage => ({ feature, operations, speed, prices, insights, steps: steps.map(([operations, insights]) => ({ operations, insights })) })
const skill = (item: string, name: string, cost: number, ...effects: Skill['effects']): Skill => ({ item, name, cost, effects })

/** The catalog of the design, typed by hand. A test compares it with the tables there and with the shipped file. */
export const skills: SkillsCatalog = {
  ...structuredClone(designs), catalogId: 'machines.3', ruleVersion: 4, stateVersion: 4,
  designs: structuredClone(designs.designs).map(d => ['cluster', 'racks', 'pool'].includes(d.item) ? { ...d, bonus: 30_000 } : d),
  stages: [
    stage('logicGate', e(1, 3), 1, 1), stage('register', e(1, 4), 10, 8), stage('adder', e(6, 6), 100, 80, 0, [e(5, 7), 2], [e(5, 8), 1]), stage('processor', e(6, 9), 100, 80, 1, [e(1, 11), 1], [e(1, 13), 1]),
    stage('computer', e(64, 16), 100, 80, 2, [e(12, 20), 2], [e(7, 21), 2]), stage('workstation', e(42, 21), 100, 80, 2, [e(6, 26), 2], [e(1, 28), 2]),
    stage('server', e(16, 28), 250, 200, 4, [e(9, 37), 4], [e(3, 39), 4], [e(16, 39), 4], [e(6, 40), 4]), stage('supercomputer', e(14, 40), 100, 80, 4, [e(16, 42), 4], [e(45, 42), 4], [e(1, 44), 4], [e(3, 44), 4])
  ],
  tree: [
    { branch: 'architecture', name: 'Architecture', places: [
      [skill('dense', 'Dense layout', 2, { raises: 'core', bonus: 20_000 })], [skill('wide', 'Wide memory', 3, { raises: 'memory', bonus: 20_000 })], [skill('planes', 'Power planes', 3, { raises: 'supply', bonus: 20_000 })], [skill('masks', 'Better masks', 4, { raises: 'partPrices', bonus: 5000 })],
      [skill('twin', 'Twin machine', 4, { raises: 'production', bonus: 10_000 }), skill('scaling', 'Perfect scaling', 4, { raises: 'doublings', bonus: 1000 })]
    ] },
    { branch: 'efficiency', name: 'Efficiency', places: [
      [skill('longBurst', 'Long burst', 2, { raises: 'overclockLength', bonus: 7500 })], [skill('hotBurst', 'Hot burst', 3, { raises: 'overclock', bonus: 5000 })], [skill('nightMode', 'Night mode', 3, { raises: 'away', bonus: 5000 })], [skill('recovery', 'Energy recovery', 4, { raises: 'cycles', bonus: 10_000 })],
      [skill('deepSleep', 'Deep sleep', 4, { raises: 'away', bonus: 10_000 }), skill('redline', 'Red line', 4, { raises: 'overclock', bonus: 10_000 })]
    ] },
    { branch: 'intelligence', name: 'Intelligence', places: [
      [skill('labs', 'Faster labs', 2, { raises: 'researchTime', bonus: 5000 })], [skill('notes', 'Shared notes', 3, { raises: 'operations', bonus: 150, grows: { with: 'research', every: 1 } })], [skill('refinement', 'Refinement', 3, { raises: 'levels', bonus: 1000 })], [skill('secondLab', 'Second lab', 4, { raises: 'labs', bonus: 1 })],
      [skill('quick', 'Quick studies', 4, { raises: 'researchTime', bonus: 5000 }), skill('thorough', 'Thorough studies', 4, { raises: 'projects', bonus: 2500 })]
    ] },
    { branch: 'automation', name: 'Automation', places: [
      [skill('orders', 'Automatic orders', 2, { raises: 'orders', bonus: 3600 }, { raises: 'away', bonus: 2500 })], [skill('autoclock', 'Automatic Overclock', 3, { raises: 'autoOverclock', bonus: 7200 })], [skill('tuning', 'Self-tuning', 3, { raises: 'production', bonus: 200, grows: { with: 'designs', every: 1 } })],
      [skill('rhythm', 'Faster rhythm', 4, { raises: 'autoOverclock', bonus: 3600 })], [skill('autopilot', 'Autopilot', 4, { raises: 'production', bonus: 5000 }), skill('teamwork', 'Working together', 4, { raises: 'production', bonus: 500, grows: { with: 'skills', every: 1 } })]
    ] }
  ],
  earlierGoals: designs.stages.map(({ feature, operations }) => ({ feature, operations }))
}
export const names = skills.stages.map(s => s.feature)
export const list = skills.tree.flatMap(b => b.places.flat())
export const skillOf = (item: string, c = skills) => c.tree.flatMap(b => b.places.flat()).find(s => s.item === item)!
export const goalOf = (feature: string, c = skills) => ({ feature, operations: c.stages.find(s => s.feature === feature)!.operations })
export const edited = (edit: (c: SkillsCatalog) => void) => { const c = structuredClone(skills); edit(c); return c }
/** Learned skills as the catalog gives them now, in catalog order. */
export const knows = (...items: string[]) => list.filter(s => items.includes(s.item)).map(s => ({ item: s.item, cost: s.cost, bonuses: s.effects.map(e => e.bonus) }))
/** The skills of a branch down to one of them, which is what a player must learn to have it. */
export const path = (item: string) => { const places = skills.tree.find(b => b.places.some(p => p.some(s => s.item === item)))!.places, depth = places.findIndex(p => p.some(s => s.item === item)); return [...places.slice(0, depth).map(p => p[0]!.item), item] }
/** Every step in one list, as the state counts them. */
export const steps = (c = skills) => c.stages.flatMap(s => [{ id: `${s.feature}.1`, stage: s.feature, number: 1, operations: s.operations, insights: s.insights }, ...s.steps.map((x, i) => ({ id: `${s.feature}.${i + 2}`, stage: s.feature, number: i + 2, ...x }))])
export const allOrders = { parts: true, upgrades: true, designs: true, reserveBps: 5000 }

let n = 0
export const act = (action: SkillsEvent['action'], after = 0, activity: SkillsEvent['activity'] = 'active'): SkillsEvent => ({ eventId: `s${++n}`, deltaSeconds: after, activity, action })
export const learn = (item: string, after = 0, quotedInsights = skillOf(item).cost) => act({ kind: 'learn', item, quotedInsights }, after)
export const rebuild = (items: string[], after = 0, quotedInsights = items.reduce((sum, i) => sum + skillOf(i).cost, 0)) => act({ kind: 'rebuild', skills: items, quotedInsights }, after)
export const setOrders = (orders: Partial<typeof allOrders>, after = 0) => act({ kind: 'setOrders', orders: { ...allOrders, ...orders } }, after)

type Answer =
  | { result: 'complete'; state: SkillsState; effects: SkillsEffect[]; incomeIntervals: number }
  | { result: 'yield'; continuation: unknown; effects: SkillsEffect[] } | { result: 'reject'; index: number; reason: SkillsReason } | { result: 'fault'; cause: Cause }
export interface Options { state?: SkillsState | DesignsState | MachinesState | State; catalog?: SkillsCatalog; mode?: 'solo' | 'season'; allowance?: number }
export const inputOf = (events: SkillsEvent[], o: Options = {}) => {
  const initialTick = o.state?.tick ?? 0
  return { context: { mode: o.mode ?? 'solo', initialTick, targetTick: initialTick + events.reduce((sum, e) => sum + e.deltaSeconds, 0), eventAllowance: o.allowance ?? 1_000_000 }, catalog: o.catalog ?? skills, events, ...(o.state ? { state: o.state } : {}) }
}
export const attempt = (events: SkillsEvent[], o: Options = {}) => parse<Answer>(engine.evaluate(bytes(inputOf(events, o))))
export function play(events: SkillsEvent[], o: Options = {}) {
  const r = attempt(events, o)
  if (r.result !== 'complete') throw new Error(`expected complete, got ${JSON.stringify(r)}`)
  return r
}
export const after = (events: SkillsEvent[], o: Options = {}) => play(events, o).state
export const ask = (state: SkillsState, action: SkillsProposal, catalog = skills) => parse<SkillsQuote>(engine.quote(bytes({ catalog, state, action })))
export function offered(state: SkillsState, action: SkillsProposal, catalog = skills) {
  const q = ask(state, action, catalog)
  if (!('allowed' in q) || !q.allowed) throw new Error(`expected an offer, got ${JSON.stringify(q)}`)
  return q
}
/** What a machine is worth now. Starting an Overclock that has cooled down is always allowed, so its quote always answers. */
export const present = (state: SkillsState, catalog = skills) => offered({ ...state, cooldownUntil: 0 }, { kind: 'overclock' }, catalog).present
export const buying = (state: SkillsState, item: string, levels = 1, catalog = skills) => offered({ ...state, cycles: '9'.repeat(100) }, { kind: 'buy', item, levels }, catalog) as Extract<SkillsQuote, { allowed: true }> & { price: string; most: number }
export const reached = (stage: string, tick = 0, catalogId = 'machines.3') => ({ feature: stage, source: stage, catalogId, tick })
/** A machine that has reached every stage up to the named one and every step before it, with everything that follows from that. */
export function at(stage: string | undefined, changes: Partial<SkillsState> = {}): SkillsState {
  const index = stage ? names.indexOf(stage) : -1, passed = skills.stages.slice(0, index + 1), product = (k: 'speed' | 'prices') => String(passed.reduce((x, s) => x * BigInt(s[k]), 1n))
  const count = changes.steps ?? (stage ? steps().findIndex(s => s.id === `${stage}.1`) + 1 : 0)
  return {
    stateVersion: 4, tick: 0, cycles: '0', operations: passed.at(-1)?.operations ?? '0', cyclesRemainder: 0, opsRemainder: 0, speed: product('speed'), priceLevel: product('prices'), cores: 1, memory: 1, supplies: index >= 2 ? 1 : 0,
    upgrades: [], designs: [], cooldownUntil: 0, research: [], jobs: [], unlocks: passed.map(s => reached(s.feature)),
    steps: count, insights: steps().slice(0, count).reduce((sum, s) => sum + s.insights, 0), skills: [], rebuild: index >= 2, orders: allOrders, goal: goalOf(names[index + 1] ?? names.at(-1)!), ...changes
  }
}
/** The same machine as a rule 3 save, and one of rule 2. */
export { at as at3 } from './designs-support'
export const at2 = M.at
