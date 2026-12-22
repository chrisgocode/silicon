import { createEngine } from '../src/index'
import type { Catalog, Description, Engine, EvaluateInput, EvaluateResult, Event, Proposal, QuoteInput, QuoteResult, State } from '../src/index'
import { referenceEngine } from './reference'

/** ORACLE=1 runs the same tests against the independent per-second calculator, to prove the tests themselves. */
export const engine: Engine = process.env.ORACLE ? referenceEngine : createEngine()
/** For behavior the oracle does not have: engine instances and skipping quiet time. */
export const beyondOracle = Boolean(process.env.ORACLE)

/** RFC 8785 for the values this contract allows: no fractions, ASCII keys. */
export function canonical(value: unknown): string {
  if (Array.isArray(value)) return `[${value.map(canonical).join(',')}]`
  if (value && typeof value === 'object') {
    const o = value as Record<string, unknown>
    return `{${Object.keys(o).filter(k => o[k] !== undefined).sort().map(k => `${JSON.stringify(k)}:${canonical(o[k])}`).join(',')}}`
  }
  return JSON.stringify(value)
}
export const bytes = (value: unknown) => new TextEncoder().encode(typeof value === 'string' ? value : canonical(value))
export const text = (value: Uint8Array) => new TextDecoder().decode(value)
export const parse = <T>(value: Uint8Array) => JSON.parse(text(value)) as T

export const foundation: Catalog = {
  catalogId: 'foundation.1', ruleVersion: 1, stateVersion: 1, minimumBuild: 1, startCycles: '100',
  coreRate: 8, memoryRate: 12, coreBase: '40', memoryBase: '30', maxLevel: 1000, awaySeconds: 7200,
  boost: { duration: 10, cooldown: 120, cyclesFactor: 2, opsFactor: 3 },
  research: { feature: 'parallelism', unlock: '1000', baseCost: '200', seconds: 180, limit: 10, bonusBps: 500 },
  milestones: [{ feature: 'logicGate', operations: '1000' }, { feature: 'register', operations: '10000' }]
}

let n = 0
export const event = (deltaSeconds: number, action: Event['action'] = { kind: 'wait' }, activity: Event['activity'] = 'active', eventId = `e${++n}`): Event =>
  ({ eventId, deltaSeconds, activity, action })
export const active = (seconds: number) => event(seconds)
export const away = (seconds: number) => event(seconds, { kind: 'wait' }, 'away')
export const buy = (item: 'core' | 'memory', quotedCost: string, after = 0) => event(after, { kind: 'buy', item, quotedCost })
export const overclock = (after = 0) => event(after, { kind: 'overclock' })
export const research = (quotedCost: string, after = 0) => event(after, { kind: 'startResearch', item: 'parallelism', quotedCost })
export const repeatOn = (ceiling: string, after = 0) => event(after, { kind: 'repeatOn', ceiling })
export const repeatOff = (after = 0) => event(after, { kind: 'repeatOff' })

export interface Options { state?: State; catalog?: Catalog; mode?: EvaluateInput['context']['mode']; allowance?: number; engine?: Engine }
export function inputFor(events: Event[], o: Options = {}): EvaluateInput {
  const initialTick = o.state?.tick ?? 0
  const targetTick = initialTick + events.reduce((sum, e) => sum + e.deltaSeconds, 0)
  return {
    context: { mode: o.mode ?? 'solo', initialTick, targetTick, eventAllowance: o.allowance ?? 1_000_000 },
    catalog: o.catalog ?? foundation, events, ...(o.state ? { state: o.state } : {})
  }
}
export const evaluate = (events: Event[], o: Options = {}) =>
  parse<EvaluateResult>((o.engine ?? engine).evaluate(bytes(inputFor(events, o))))
export function run(events: Event[], o: Options = {}) {
  const r = evaluate(events, o)
  if (r.result !== 'complete') throw new Error(`expected complete, got ${JSON.stringify(r)}`)
  return r
}
export const state = (events: Event[], o: Options = {}) => run(events, o).state
/** Runs with a small allowance, resuming each yield, and joins the effects. */
export function resumed(events: Event[], allowance: number, o: Options = {}) {
  const input = inputFor(events, { ...o, allowance }), effects = []
  let continuation: unknown, yields = 0
  for (;;) {
    const r = parse<EvaluateResult>(engine.evaluate(bytes(continuation === undefined ? input : { ...input, continuation })))
    if (r.result === 'reject' || r.result === 'fault') throw new Error(`expected progress, got ${JSON.stringify(r)}`)
    effects.push(...r.effects)
    if (r.result === 'complete') return { state: r.state, effects, yields }
    continuation = r.continuation
    if (++yields > 100_000) throw new Error('the engine keeps yielding without finishing')
  }
}
export const quote = (s: State, action: Proposal, catalog = foundation) => parse<QuoteResult>(engine.quote(bytes({ catalog, state: s, action } satisfies QuoteInput)))
export const describeEngine = () => parse<Description>(engine.describe())

export const machine = (changes: Partial<State> = {}): State => ({
  stateVersion: 1, tick: 0, cycles: '100', operations: '0', cyclesRemainder: 0, opsRemainder: 0, cores: 1, memory: 1,
  cooldownUntil: 0, researchLevel: 0, researchBonusBps: 0, unlocks: [], ...changes
})
export const unlocked = (feature: string, tick = 0) => ({ feature, source: feature, catalogId: 'foundation.1', tick })
/** A machine that has already passed 1,000 Operations and can afford research. */
export const researcher = (changes: Partial<State> = {}) =>
  machine({ operations: '1000', cycles: '100000', unlocks: [unlocked('parallelism'), unlocked('logicGate')], ...changes })

/** Deterministic generator, so a failing history can be reproduced from its seed. */
export function random(seed: number) {
  let a = seed >>> 0
  return (max: number) => {
    a = (a + 0x6d2b79f5) >>> 0
    let t = Math.imul(a ^ (a >>> 15), 1 | a)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return Math.floor((((t ^ (t >>> 14)) >>> 0) / 4294967296) * max)
  }
}
