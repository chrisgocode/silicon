/**
 * An independent oracle. It advances one second at a time with none of the engine's shortcuts, straight from the
 * economy requirements. It is far too slow to ship. Do not share code between this file and the engine.
 */
import type { Action, Catalog, Cause, Effect, Engine, EvaluateInput, EvaluateResult, Proposal, QuoteInput, QuoteResult, Reason, State } from '../src/contract'
import * as designs from './designs-reference'
import * as machines from './machines-reference'
import * as networks from './networks-reference'
import * as skills from './skills-reference'
import { bytes, text } from './support'

class Fault extends Error { constructor(readonly why: Cause) { super(why) } }
const big = BigInt, LIMIT = 10n ** 256n
const amount = /^(0|[1-9][0-9]*)$/

function decode<T>(input: Uint8Array, valid: (v: any) => void): T {
  if (input.length > 1 << 20) throw new Fault('exhaustedMemory')
  const raw = text(input)
  let value: any
  try { value = JSON.parse(raw) } catch { throw new Fault('malformed') }
  // Canonical input is byte-identical when written again. This catches duplicate keys, spacing, fractions and exponents.
  if (text(bytes(value)) !== raw || /[:[,]-?\d+[.eE]/.test(raw.replace(/"[^"]*"/g, '""'))) throw new Fault('malformed')
  valid(value)
  return value
}
function check(catalog: Catalog, state?: State, moves = false) {
  if (!catalog || typeof catalog !== 'object') throw new Fault('malformed')
  if (![1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13].includes(catalog.ruleVersion) || catalog.stateVersion !== catalog.ruleVersion) throw new Fault('versionMismatch')
  if (!state) return
  // Only `evaluate` moves an older state to newer rules.
  if (state.stateVersion !== catalog.stateVersion && !(moves && state.stateVersion < catalog.stateVersion)) throw new Fault('versionMismatch')
  if ([state.cycles, state.operations].some(n => !amount.test(n) || n.length > (state.stateVersion > 8 ? 4096 : state.stateVersion > 7 ? 1024 : 256))) throw new Fault('malformed')
  if (state.cyclesRemainder > 999 || state.opsRemainder > 999 || Number(state.cores) < 1 || Number(state.memory) < 1) throw new Fault('invalidState')
  if (state.stateVersion >= 2 && ['speed', 'priceLevel'].some(k => !/^[1-9]\d*$/.test((state as any)[k]))) throw new Fault('invalidState')
}
const has = (s: State, feature: string) => s.unlocks.some(u => u.feature === feature)
function rates(s: State, c: Catalog) {
  const base = big(Math.min(s.cores * c.coreRate, s.memory * c.memoryRate)) * 1000n * big(10000 + s.researchBonusBps)
  const boost = s.boost && s.tick < s.boost.endTick ? s.boost : { opsFactor: 1, cyclesFactor: 1 }
  return { ops: base * big(boost.opsFactor) / 10000n, cycles: base * big(boost.cyclesFactor) / 10000n }
}
const price = (s: State, c: Catalog, a: Action | Proposal): bigint =>
  a.kind === 'buy' ? (a.item === 'core' ? big(c.coreBase) * big(s.cores) ** 2n : big(c.memoryBase) * big(s.memory) ** 2n)
    : a.kind === 'startResearch' ? big(c.research.baseCost) * big(s.researchLevel + 1) : 0n
function refusal(s: State, c: Catalog, a: Action | Proposal, checkQuote: boolean): Reason | undefined {
  if ((a.kind === 'startResearch' || a.kind === 'repeatOn') && !has(s, c.research.feature)) return 'locked'
  if (a.kind === 'buy' && s[a.item === 'core' ? 'cores' : 'memory'] >= c.maxLevel) return 'maxLevel'
  if (a.kind === 'startResearch' && s.researchLevel + (s.job ? 1 : 0) >= c.research.limit) return 'maxLevel'
  if (a.kind === 'startResearch' && s.job) return 'slotBusy'
  if (a.kind === 'overclock' && s.tick < s.cooldownUntil) return 'cooling'
  if (a.kind === 'buy' || a.kind === 'startResearch') {
    const cost = price(s, c, a)
    if (checkQuote && 'quotedCost' in a && big(a.quotedCost) !== cost) return 'priceChanged'
    if (big(s.cycles) < cost) return 'insufficientCycles'
  }
  return undefined
}
function begin(s: State, c: Catalog, startId: string) {
  const level = s.researchLevel + 1, cost = big(c.research.baseCost) * big(level)
  s.cycles = String(big(s.cycles) - cost)
  s.job = { startId, level, dueTick: s.tick + c.research.seconds * level, paid: String(cost), bonusBps: c.research.bonusBps }
  return { sourceId: startId, kind: 'jobStarted' as const, targetId: c.research.feature, cyclesDelta: `-${cost}`, level }
}
function genesis(c: Catalog): State {
  return { stateVersion: 1, tick: 0, cycles: c.startCycles, operations: '0', cyclesRemainder: 0, opsRemainder: 0, cores: 1, memory: 1, cooldownUntil: 0, researchLevel: 0, researchBonusBps: 0, unlocks: [] }
}
function evaluate(input: EvaluateInput): EvaluateResult {
  const { catalog: c, events, context } = input
  const s: State = structuredClone(input.state ?? genesis(c)), effects: Effect[] = []
  if (context.initialTick !== s.tick) throw new Fault('invalidState')
  const emit = (e: Omit<Effect, 'tick' | 'ordinal'>) => effects.push({ ...e, tick: s.tick, ordinal: effects.length })
  const milestones = () => {
    for (const [feature, threshold] of [[c.research.feature, c.research.unlock], ...c.milestones.map(m => [m.feature, m.operations])] as [string, string][]) {
      if (has(s, feature) || big(s.operations) < big(threshold)) continue
      s.unlocks.push({ feature, source: feature, catalogId: c.catalogId, tick: s.tick })
      emit({ sourceId: feature, kind: 'unlock', targetId: feature, level: 1 })
    }
  }
  const add = (whole: 'cycles' | 'operations', rest: 'cyclesRemainder' | 'opsRemainder', rate: bigint) => {
    const total = big(s[whole]) * 1000n + big(s[rest]) + rate
    if (total / 1000n >= LIMIT) throw new Fault('numericLimit')
    s[whole] = String(total / 1000n); s[rest] = Number(total % 1000n)
  }
  const second = (activity: 'active' | 'away') => {
    let paid = true
    if (activity === 'active') delete s.away
    else if (context.mode !== 'season') {
      s.away ??= { used: 0, allowance: c.awaySeconds }
      paid = s.away.used < s.away.allowance
      if (paid) s.away.used++
    }
    const rate = rates(s, c)
    if (paid) { add('operations', 'opsRemainder', rate.ops); add('cycles', 'cyclesRemainder', rate.cycles) }
    s.tick++
    if (s.boost && s.boost.endTick <= s.tick) { emit({ sourceId: s.boost.startId, kind: 'boostEnded', targetId: 'overclock', level: 0 }); delete s.boost }
    if (s.job && s.job.dueTick <= s.tick) {
      s.researchLevel = s.job.level; s.researchBonusBps += s.job.bonusBps
      emit({ sourceId: s.job.startId, kind: 'jobFinished', targetId: c.research.feature, level: s.job.level }); delete s.job
    }
    milestones()
    if (s.repeatCeiling !== undefined && !s.job && s.researchLevel < c.research.limit) {
      const cost = big(c.research.baseCost) * big(s.researchLevel + 1)
      if (cost <= big(s.repeatCeiling) && cost <= big(s.cycles)) emit(begin(s, c, `repeat.${c.research.feature}.${s.researchLevel + 1}`))
    }
  }
  milestones()
  for (const [index, e] of events.entries()) {
    for (let i = 0; i < e.deltaSeconds; i++) second(e.activity)
    const a = e.action
    if (a.kind === 'wait') continue
    const reason = refusal(s, c, a, true)
    if (reason) return { result: 'reject', index, reason }
    delete s.away
    if (a.kind === 'buy') {
      const cost = price(s, c, a), key = a.item === 'core' ? 'cores' : 'memory'
      s.cycles = String(big(s.cycles) - cost); s[key]++
      emit({ sourceId: e.eventId, kind: 'purchase', targetId: a.item, cyclesDelta: `-${cost}`, level: s[key] })
    } else if (a.kind === 'overclock') {
      s.boost = { startId: e.eventId, endTick: s.tick + c.boost.duration, cyclesFactor: c.boost.cyclesFactor, opsFactor: c.boost.opsFactor }
      s.cooldownUntil = s.tick + c.boost.cooldown
      emit({ sourceId: e.eventId, kind: 'boostStarted', targetId: 'overclock', level: 1 })
    } else if (a.kind === 'startResearch') emit(begin(s, c, e.eventId))
    else if (a.kind === 'repeatOn') s.repeatCeiling = a.ceiling
    else delete s.repeatCeiling
  }
  if (s.tick !== context.targetTick) throw new Fault('malformed')
  return { result: 'complete', state: s, effects, incomeIntervals: 0 }
}
/** The calculator of a rule version. Its `shape` refuses decisions that make no sense in any state. */
const rules = (c: { ruleVersion: number }): { shape(c: any, a: any, fail: machines.Fail): void } => c.ruleVersion === 2 ? machines : c.ruleVersion === 3 ? designs : c.ruleVersion === 4 ? skills : networks
const fail = (why: Cause): never => { throw new Fault(why) }
function answer(work: () => unknown): Uint8Array {
  try { return bytes(work()) } catch (e) { if (e instanceof Fault) return bytes({ result: 'fault', cause: e.why }); throw e }
}
export const referenceEngine: Engine = {
  describe: () => bytes({ abiMajor: 1, engineBuild: 'reference', stateVersions: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13], ruleVersions: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13], features: [], limits: { inputBytes: 1 << 20, outputBytes: 1 << 20 } }),
  evaluate: raw => answer(() => {
    const input = decode<EvaluateInput & { continuation?: { at: number; digest: string } }>(raw, v => {
      check(v.catalog, v.state, true)
      if (!Array.isArray(v.events) || v.events.some((e: any) => !(e.deltaSeconds >= 0))) throw new Fault('malformed')
      for (const e of v.events) if (v.catalog.ruleVersion > 1) rules(v.catalog).shape(v.catalog, e.action, fail); else if ('levels' in e.action || !['wait', 'buy', 'overclock', 'startResearch', 'repeatOn', 'repeatOff'].includes(e.action.kind) || (e.action.kind === 'buy' && !['core', 'memory'].includes(e.action.item))) fail('malformed')
    })
    const { continuation, ...rest } = input, digest = text(bytes(rest))
    if (continuation && continuation.digest !== digest) throw new Fault('malformed')
    const whole = input.catalog.ruleVersion >= 5 ? networks.evaluate(input as unknown as networks.Run, fail) : input.catalog.ruleVersion === 4 ? skills.evaluate(input as unknown as skills.Run, fail) : input.catalog.ruleVersion === 3 ? designs.evaluate(input as unknown as designs.Run, fail) : input.catalog.ruleVersion === 2 ? machines.evaluate(input as unknown as machines.Run, fail) : evaluate(input), from = continuation?.at ?? 0
    if (whole.result !== 'complete') return whole
    // The oracle always computes everything, then hands out effects in allowance-sized pieces.
    let to = from + input.context.eventAllowance
    // An automatic order is never divided.
    const orders = (i: number) => whole.effects[i]?.sourceId.startsWith('auto.orders.') ? whole.effects[i].sourceId : i
    while (to < whole.effects.length && orders(to) === orders(to - 1)) to++
    if (to < whole.effects.length) return { result: 'yield', continuation: { at: to, digest }, effects: whole.effects.slice(from, to) }
    return { ...whole, effects: whole.effects.slice(from) }
  }),
  quote: raw => answer(() => {
    const { state, catalog, action } = decode<QuoteInput>(raw, v => { check(v.catalog, v.state); if (v.catalog.ruleVersion > 1) rules(v.catalog).shape(v.catalog, v.action, fail) })
    if (catalog.ruleVersion >= 5) return networks.quote(state as any, catalog as any, action as any, fail)
    if (catalog.ruleVersion === 4) return skills.quote(state as any, catalog as any, action as any, fail)
    if (catalog.ruleVersion === 3) return designs.quote(state as any, catalog as any, action as any)
    if (catalog.ruleVersion === 2) return machines.quote(state as any, catalog as any, action as any)
    return quoteFoundation(state, catalog, action)
  })
}
function quoteFoundation(state: State, catalog: Catalog, action: Proposal): QuoteResult {
  const reason = refusal(state, catalog, action, false)
  if (reason) return { allowed: false, reason }
  const after = structuredClone(state)
  if (action.kind === 'buy') after[action.item === 'core' ? 'cores' : 'memory']++
  if (action.kind === 'overclock') after.boost = { startId: 'quote', endTick: state.tick + 1, cyclesFactor: catalog.boost.cyclesFactor, opsFactor: catalog.boost.opsFactor }
  if (action.kind === 'startResearch') after.researchBonusBps += catalog.research.bonusBps
  const r = rates(after, catalog), core = after.cores * catalog.coreRate, memory = after.memory * catalog.memoryRate
  return { allowed: true, price: String(price(state, catalog, action)), rates: { operationsMilli: String(r.ops), cyclesMilli: String(r.cycles) }, limiting: [...(core <= memory ? ['core' as const] : []), ...(memory <= core ? ['memory' as const] : [])] }
}
