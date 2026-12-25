/**
 * The independent oracle for rule version 2. Like `reference.ts` it advances one second at a time, straight from the
 * economy requirements, and shares no code with the engine.
 */
import type { Cause, MachinesAction, MachinesCatalog, MachinesEffect, MachinesProposal, MachinesQuote, MachinesState, Output, Part, Reason, State } from '../src/contract'

const big = BigInt, LIMIT = 10n ** 256n, ONE = 10_000n
type C = MachinesCatalog
type S = MachinesState
type A = MachinesAction | MachinesProposal
export type Fail = (why: Cause) => never

const has = (s: S, stage?: string) => stage === undefined || s.unlocks.some(u => u.feature === stage)
const owned = (s: S, item: string) => item === 'core' ? s.cores : item === 'memory' ? s.memory : item === 'supply' ? s.supplies : item === 'cooler' ? s.coolers : s.upgrades.find(u => u.item === item)?.level ?? 0
const upgradePoints = (s: S, c: C, raises: string) => c.upgrades.filter(u => u.raises === raises).reduce((sum, u) => sum + big(s.upgrades.find(x => x.item === u.item)?.bonus ?? 0), 0n)
const researchPoints = (s: S, c: C, raises: string) => c.research.filter(p => p.raises === raises).reduce((sum, p) => sum + big(s.research.find(x => x.feature === p.feature)?.bonusBps ?? 0), 0n)
/** What one part contributes, in units of 1/10^8, so nothing is rounded. */
const single = (s: S, c: C, item: Part) => big(c.parts.find(p => p.item === item)!.rate) * (ONE + upgradePoints(s, c, item)) * (item === 'supply' ? ONE + researchPoints(s, c, 'efficiency') : ONE)
const contribution = (s: S, c: C, item: Part) => big(owned(s, item)) * single(s, c, item)
const counted = (s: S, c: C) => c.parts.filter(p => has(s, p.from)).map(p => p.item)

export function output(s: S, c: C): Output {
  const items = counted(s, c), base = items.reduce((sum, i) => sum + contribution(s, c, i), 0n), boost = s.boost && s.tick < s.boost.endTick ? s.boost : { opsFactor: 1, cyclesFactor: 1 }
  const milli = (points: bigint, factor: number) => String(base * 1000n * (ONE + researchPoints(s, c, 'production')) * (ONE + points) * big(s.speed) * big(factor) / ONE ** 4n)
  return { shares: items.map(item => ({ item, bps: Number(contribution(s, c, item) * ONE / base) })), rates: { operationsMilli: milli(upgradePoints(s, c, 'operations'), boost.opsFactor), cyclesMilli: milli(upgradePoints(s, c, 'cycles'), boost.cyclesFactor) } }
}

/** What one level more costs, how many levels exist and which stage opens it. */
function offer(s: S, c: C, item: string) {
  const part = c.parts.find(p => p.item === item), upgrade = c.upgrades.find(u => u.item === item), level = owned(s, item)
  if (part) return { from: part.from, limit: part.limit, cost: (n: number) => big(part.baseCost) * big(level + n - 1) ** 2n * big(s.priceLevel) }
  if (item === 'cooler') return { from: c.cooler.from, limit: c.cooler.limit, cost: (n: number) => big(c.cooler.baseCost) * big(level + n) ** 2n * big(s.priceLevel) }
  return upgrade && { from: upgrade.from, limit: upgrade.limit, cost: (n: number) => big(upgrade.baseCost) * big(level + n) ** big(upgrade.costPower) * big(s.priceLevel) }
}
const project = (s: S, c: C, feature: string) => {
  const p = c.research.find(p => p.feature === feature)!, level = (s.research.find(r => r.feature === feature)?.level ?? 0) + 1
  return { p, level, cost: big(p.baseCost) * big(level) ** big(p.costPower) * big(s.priceLevel) }
}
function price(s: S, c: C, a: A): bigint {
  if (a.kind === 'startResearch') return project(s, c, a.item).cost
  if (a.kind !== 'buy') return 0n
  let sum = 0n
  for (let n = 1; n <= a.levels; n++) sum += offer(s, c, a.item)!.cost(n)
  return sum
}
export function shape(c: C, a: A | { kind: 'wait' }, fail: Fail) {
  if (a.kind === 'buy' && (!offer({ upgrades: [], cores: 1, memory: 1 } as unknown as S, c, a.item) || !Number.isInteger(a.levels) || a.levels < 1 || a.levels > 1000)) fail('malformed')
  if (a.kind === 'startResearch' && !c.research.some(p => p.feature === a.item)) fail('malformed')
  if (a.kind === 'planOn' && (!a.order.length || new Set(a.order).size !== a.order.length || a.order.some(f => !c.research.some(p => p.feature === f)))) fail('malformed')
  if (!['wait', 'buy', 'overclock', 'startResearch', 'planOn', 'planOff'].includes(a.kind)) fail('malformed')
}
function refusal(s: S, c: C, a: A, checkQuote: boolean): Reason | undefined {
  if (a.kind === 'planOff') return undefined
  if (a.kind === 'planOn') return has(s, c.planFrom) || (a.order.length === 1 && has(s, project(s, c, a.order[0]!).p.from)) ? undefined : 'locked'
  if (a.kind === 'overclock') return s.tick < s.cooldownUntil ? 'cooling' : undefined
  if (a.kind === 'buy') {
    const o = offer(s, c, a.item)!
    if (!has(s, o.from)) return 'locked'
    if (owned(s, a.item) + a.levels > o.limit) return 'maxLevel'
  } else {
    const { p, level } = project(s, c, a.item)
    if (!has(s, p.from)) return 'locked'
    if (level + (s.job?.feature === a.item ? 1 : 0) > p.limit) return 'maxLevel'
    if (s.job) return 'slotBusy'
  }
  const cost = price(s, c, a)
  if (checkQuote && 'quotedCost' in a && big(a.quotedCost) !== cost) return 'priceChanged'
  return big(s.cycles) < cost ? 'insufficientCycles' : undefined
}
const catalogOrder = <T>(list: T[], entry: T, key: (x: T) => string, order: string[]) => [...list.filter(x => key(x) !== key(entry)), entry].sort((a, b) => order.indexOf(key(a)) - order.indexOf(key(b)))
const strictly = <T extends object>(o: T) => Object.fromEntries(Object.entries(o).filter(([, v]) => v !== undefined)) as T

function begin(s: S, c: C, feature: string, startId: string) {
  const { p, level, cost } = project(s, c, feature)
  s.cycles = String(big(s.cycles) - cost)
  s.job = { startId, feature, level, dueTick: s.tick + p.seconds * level, paid: String(cost), bonusBps: p.bonusBps }
  return { sourceId: startId, kind: 'jobStarted' as const, targetId: feature, cyclesDelta: `-${cost}`, level }
}
const genesis = (c: C): S => ({ stateVersion: 2, tick: 0, cycles: c.startCycles, operations: '0', cyclesRemainder: 0, opsRemainder: 0, speed: '1', priceLevel: '1', cores: 1, memory: 1, supplies: 0, coolers: 0, upgrades: [], cooldownUntil: 0, research: [], unlocks: [] })

export interface Run { context: { mode: string; initialTick: number; targetTick: number }; catalog: C; state?: S | State; events: { eventId: string; deltaSeconds: number; activity: 'active' | 'away'; action: MachinesAction | { kind: 'wait' } }[] }
export function evaluate({ catalog: c, events, context, state }: Run, fail: Fail) {
  const effects: MachinesEffect[] = []
  let now: Output['rates'] | undefined
  // Everything that changes a rate also has an effect, so rates are worked out again only then.
  const emit = (e: Omit<MachinesEffect, 'tick' | 'ordinal'>) => { now = undefined; effects.push({ ...e, tick: s.tick, ordinal: effects.length }) }
  const arrive = (stage: C['stages'][number], known: boolean) => {
    if (!known) s.unlocks.push({ feature: stage.feature, source: stage.feature, catalogId: c.catalogId, tick: s.tick })
    emit({ sourceId: stage.feature, kind: known ? 'advance' : 'unlock', targetId: stage.feature, level: 1 })
    s.speed = String(big(s.speed) * big(stage.speed)); s.priceLevel = String(big(s.priceLevel) * big(stage.prices))
    const milli = (big(s.cycles) * 1000n + big(s.cyclesRemainder)) * big(stage.prices)
    if (milli / 1000n >= LIMIT) fail('numericLimit')
    s.cycles = String(milli / 1000n); s.cyclesRemainder = Number(milli % 1000n)
    if (s.plan) s.plan = { ...s.plan, ceiling: String(big(s.plan.ceiling) * big(stage.prices)) }
    if (c.parts.find(p => p.item === 'supply')!.from !== stage.feature) return
    if (s.cores > s.supplies) { s.supplies = s.cores; emit({ sourceId: stage.feature, kind: 'grant', targetId: 'supply', level: s.supplies }) }
  }
  const reach = () => { for (const stage of c.stages) if (!has(s, stage.feature) && big(s.operations) >= big(stage.operations)) arrive(stage, false) }

  let s: S
  if (state && state.stateVersion === 1) {
    const { researchLevel, researchBonusBps, repeatCeiling, job, ...kept } = structuredClone(state) as State
    s = strictly({ ...kept, stateVersion: 2, speed: '1', priceLevel: '1', supplies: 0, coolers: 0, upgrades: [], research: researchLevel ? [{ feature: 'parallelism', level: researchLevel, bonusBps: researchBonusBps }] : [], job: job && { ...job, feature: 'parallelism' } } as S)
    for (const stage of c.stages) if (has(s, stage.feature)) arrive(stage, true)
  } else s = structuredClone((state as S | undefined) ?? genesis(c))
  if (context.initialTick !== s.tick) fail('invalidState')

  const add = (whole: 'cycles' | 'operations', rest: 'cyclesRemainder' | 'opsRemainder', rate: bigint) => {
    const total = big(s[whole]) * 1000n + big(s[rest]) + rate
    if (total / 1000n >= LIMIT) fail('numericLimit')
    s[whole] = String(total / 1000n); s[rest] = Number(total % 1000n)
  }
  const second = (activity: 'active' | 'away') => {
    let paid = true
    if (activity === 'active') delete s.away
    else if (context.mode !== 'season') {
      s.away ??= { used: 0, allowance: c.awaySeconds + s.coolers * c.cooler.seconds }
      paid = s.away.used < s.away.allowance
      if (paid) s.away.used++
    }
    const rates = now ??= output(s, c).rates
    if (paid) { add('operations', 'opsRemainder', big(rates.operationsMilli)); add('cycles', 'cyclesRemainder', big(rates.cyclesMilli)) }
    s.tick++
    if (s.boost && s.boost.endTick <= s.tick) { emit({ sourceId: s.boost.startId, kind: 'boostEnded', targetId: 'overclock', level: 0 }); delete s.boost }
    if (s.job && s.job.dueTick <= s.tick) {
      const { feature, level, bonusBps, startId } = s.job, before = s.research.find(r => r.feature === feature)?.bonusBps ?? 0
      s.research = catalogOrder(s.research, { feature, level, bonusBps: before + bonusBps }, r => r.feature, c.research.map(p => p.feature))
      emit({ sourceId: startId, kind: 'jobFinished', targetId: feature, level }); delete s.job
    }
    reach()
    if (!s.plan || s.job) return
    const next = s.plan.order.map(f => project(s, c, f)).find(x => has(s, x.p.from) && x.level <= x.p.limit && x.cost <= big(s.plan!.ceiling))
    if (next && next.cost <= big(s.cycles)) emit(begin(s, c, next.p.feature, `repeat.${next.p.feature}.${next.level}`))
  }
  reach()
  for (const [index, e] of events.entries()) {
    for (let i = 0; i < e.deltaSeconds; i++) second(e.activity)
    const a = e.action
    if (a.kind === 'wait') continue
    const reason = refusal(s, c, a, true)
    if (reason) return { result: 'reject' as const, index, reason }
    delete s.away
    if (a.kind === 'buy') {
      const cost = price(s, c, a), level = owned(s, a.item) + a.levels, upgrade = c.upgrades.find(u => u.item === a.item)
      s.cycles = String(big(s.cycles) - cost)
      if (upgrade) s.upgrades = catalogOrder(s.upgrades, { item: a.item, level, bonus: (s.upgrades.find(u => u.item === a.item)?.bonus ?? 0) + a.levels * upgrade.bonus }, u => u.item, c.upgrades.map(u => u.item))
      else s[({ core: 'cores', memory: 'memory', supply: 'supplies', cooler: 'coolers' } as const)[a.item as Part | 'cooler']] = level
      if (upgrade?.raises === 'overclock' && s.boost) s.boost.endTick += a.levels * upgrade.bonus
      emit({ sourceId: e.eventId, kind: 'purchase', targetId: a.item, cyclesDelta: `-${cost}`, level })
    } else if (a.kind === 'overclock') {
      const end = s.tick + c.boost.duration + Number(upgradePoints(s, c, 'overclock'))
      s.boost = { startId: e.eventId, endTick: Math.max(end, s.boost?.endTick ?? 0), cyclesFactor: c.boost.cyclesFactor, opsFactor: c.boost.opsFactor }
      s.cooldownUntil = s.tick + c.boost.cooldown
      emit({ sourceId: e.eventId, kind: 'boostStarted', targetId: 'overclock', level: 1 })
    } else if (a.kind === 'startResearch') emit(begin(s, c, a.item, e.eventId))
    else if (a.kind === 'planOn') s.plan = { order: a.order, ceiling: a.ceiling }
    else delete s.plan
  }
  if (s.tick !== context.targetTick) fail('malformed')
  return { result: 'complete' as const, state: s, effects, incomeIntervals: 0 }
}

export function quote(s: S, c: C, a: MachinesProposal): MachinesQuote {
  const reason = refusal(s, c, a, false)
  if (reason) return { allowed: false, reason }
  const after = structuredClone(s), cost = price(s, c, a)
  if (a.kind === 'overclock') after.boost = { startId: 'quote', endTick: s.tick + 1, cyclesFactor: c.boost.cyclesFactor, opsFactor: c.boost.opsFactor }
  if (a.kind === 'startResearch') {
    const { p, level } = project(s, c, a.item)
    after.research = [...s.research.filter(r => r.feature !== a.item), { feature: a.item, level, bonusBps: (s.research.find(r => r.feature === a.item)?.bonusBps ?? 0) + p.bonusBps }]
  }
  if (a.kind !== 'buy') return { allowed: true, price: String(cost), present: output(s, c), ...output(after, c) }
  const upgrade = c.upgrades.find(u => u.item === a.item), level = owned(s, a.item) + a.levels, o = offer(s, c, a.item)!
  if (upgrade) after.upgrades = [...s.upgrades.filter(u => u.item !== a.item), { item: a.item, level, bonus: (s.upgrades.find(u => u.item === a.item)?.bonus ?? 0) + a.levels * upgrade.bonus }]
  else after[({ core: 'cores', memory: 'memory', supply: 'supplies', cooler: 'coolers' } as const)[a.item as Part | 'cooler']] = level
  let most = 0, sum = 0n
  while (most < 1000 && owned(s, a.item) + most < o.limit && (sum += o.cost(most + 1)) <= big(s.cycles)) most++
  return { allowed: true, price: String(cost), present: output(s, c), most, ...output(after, c) }
}
