/**
 * The independent oracle for rule version 3. Like the other two it advances one second at a time, straight from the
 * economy requirements, and shares no code with the engine. Fractions are kept whole and rounded where the design says.
 */
import type { Cause, DesignsCatalog, DesignsOutput, DesignsQuote, DesignsState, MachinesAction, MachinesEffect, MachinesProposal, MachinesState, Part, Raises, Reason, State } from '../src/contract'
import { evaluate as evaluateMachines, type Fail } from './machines-reference'

type C = DesignsCatalog
type S = DesignsState
type A = MachinesAction | MachinesProposal
type Ratio = [bigint, bigint]
const big = BigInt, LIMIT = 10n ** 256n, ONE = 10_000n
const times = (a: Ratio, b: Ratio): Ratio => [a[0] * b[0], a[1] * b[1]], floor = ([n, d]: Ratio) => n / d, ceil = ([n, d]: Ratio) => (n + d - 1n) / d
const SECONDS: Raises[] = ['awaySeconds', 'overclockSeconds'], OFF: Raises[] = ['partPrices', 'researchTime']
const FIELD = { core: 'cores', memory: 'memory', supply: 'supplies' } as const

const has = (s: S, stage?: string) => stage === undefined || s.unlocks.some(u => u.feature === stage)
const count = (s: S, part: Part) => s[FIELD[part]]
const finished = (s: S) => s.research.reduce((n, r) => n + r.level, 0)
/** The bonus of a design as things stand. `bonus` is that of one step if it grows. */
function grown(s: S, d: C['designs'][number], bonus: number) {
  if (!d.grows) return big(bonus)
  const have = d.grows.with === 'research' ? finished(s) + 1 : count(s, d.grows.with), all = big(Math.floor(have / d.grows.every)) * big(bonus)
  return d.grows.most !== undefined && all > big(d.grows.most) ? big(d.grows.most) : all
}
/** Every owned entry that raises something, with its bonus. */
function owned(s: S, c: C, raises: Raises): Ratio[] {
  const refined = (): Ratio => raises === 'levels' ? [1n, 1n] : factor(s, c, 'levels'), plain = SECONDS.includes(raises) || OFF.includes(raises)
  return [
    ...c.upgrades.filter(u => u.raises === raises).flatMap(u => s.upgrades.filter(o => o.item === u.item)).map((o): Ratio => plain ? [big(o.bonus), 1n] : times([big(o.bonus), 1n], refined())),
    ...c.designs.filter(d => d.raises === raises).flatMap(d => s.designs.filter(o => o.item === d.item).map((o): Ratio => [grown(s, d, o.bonus), 1n])),
    ...c.research.filter(p => p.raises === raises).flatMap(p => s.research.filter(o => o.feature === p.feature)).map((o): Ratio => [big(o.bonusBps), 1n])
  ]
}
const factor = (s: S, c: C, raises: Raises): Ratio => owned(s, c, raises).reduce((all, [n, d]) => times(all, [OFF.includes(raises) ? ONE * d - n : ONE * d + n, ONE * d]), [1n, 1n] as Ratio)
const seconds = (s: S, c: C, raises: Raises) => owned(s, c, raises).reduce((sum, [n]) => sum + n, 0n)

const contribution = (s: S, c: C, part: Part): Ratio => {
  const doubled = 2n ** big(c.milestones.filter(m => count(s, part) >= m).length)
  return times([big(count(s, part)) * big(c.parts.find(p => p.item === part)!.rate) * doubled, 1n], factor(s, c, part))
}
const counted = (s: S, c: C) => c.parts.filter(p => has(s, p.from)).map(p => p.item)
const sum = (all: Ratio[]): Ratio => all.reduce(([a, b], [n, d]) => [a * d + n * b, b * d], [0n, 1n] as Ratio)
function rates(s: S, c: C, away: boolean, boosted = true) {
  const base = times(sum(counted(s, c).map(p => contribution(s, c, p))), [1000n * big(s.speed), 1n]), on = boosted && s.boost && s.tick < s.boost.endTick ? s.boost : { opsBps: 10_000, cyclesBps: 10_000 }
  const shared = times(times(base, factor(s, c, 'production')), away ? factor(s, c, 'away') : [1n, 1n]), rate = (raises: Raises, bps: number) => String(floor(times(times(shared, factor(s, c, raises)), [big(bps), ONE])))
  return { operationsMilli: rate('operations', on.opsBps), cyclesMilli: rate('cycles', on.cyclesBps) }
}
const allowance = (s: S, c: C) => c.awaySeconds + Number(seconds(s, c, 'awaySeconds'))
/** What an Overclock would be if it started now. */
const overclock = (s: S, c: C) => {
  const strength = factor(s, c, 'overclock'), bps = (n: number) => Number(floor(times([big(n) * ONE, 1n], strength)))
  return { seconds: Number(floor(times([big(c.boost.duration) + seconds(s, c, 'overclockSeconds'), 1n], factor(s, c, 'overclockLength')))), cyclesBps: bps(c.boost.cyclesFactor), opsBps: bps(c.boost.opsFactor) }
}
export function output(s: S, c: C): DesignsOutput {
  const parts = counted(s, c), each = parts.map(p => contribution(s, c, p)), [n, d] = sum(each), millionths = (raises: Raises) => Number(floor(times([1_000_000n, 1n], factor(s, c, raises))))
  return {
    rates: rates(s, c, false), shares: parts.map((item, i) => ({ item, bps: Number(each[i]![0] * d * ONE / (each[i]![1] * n)) })),
    away: { rates: rates(s, c, true, false), seconds: allowance(s, c) }, overclock: overclock(s, c), partPrices: millionths('partPrices'), researchTime: millionths('researchTime'),
    growing: c.designs.filter(d => d.grows).map(d => ({ item: d.item, bonus: Number(grown(s, d, s.designs.find(o => o.item === d.item)?.bonus ?? d.bonus)) }))
  }
}

const level = (s: S, c: C, item: string) => item in FIELD ? count(s, item as Part) : c.designs.some(d => d.item === item) ? Number(s.designs.some(o => o.item === item)) : s.upgrades.find(u => u.item === item)?.level ?? 0
/** The sum of (n − 1)² for the levels after `from` up to `to`, by the formula for a sum of squares. */
const squares = (from: bigint, to: bigint) => { const f = (n: bigint) => (n - 1n) * n * (2n * n - 1n) / 6n; return f(to) - f(from) }
function cost(s: S, c: C, item: string, levels: number): bigint {
  const part = c.parts.find(p => p.item === item), upgrade = c.upgrades.find(u => u.item === item), own = level(s, c, item), all = big(s.priceLevel)
  if (part) { const sum = squares(big(own), big(own) + big(levels)); return ceil(times([big(part.baseCost) * sum * all, 1n], factor(s, c, 'partPrices'))) }
  if (!upgrade) return big(c.designs.find(d => d.item === item)!.baseCost) * all
  let total = 0n
  for (let n = own; n < own + levels; n++) total += big(upgrade.baseCost) * big(upgrade.growth) ** big(n) / 10n ** big(n)
  return total * all
}
const limit = (c: C, item: string) => [...c.parts, ...c.upgrades].find(x => x.item === item)?.limit ?? 1
function most(s: S, c: C, item: string) {
  let low = 0, high = Math.max(0, limit(c, item) - level(s, c, item))
  while (low < high) { const middle = Math.floor((low + high + 1) / 2); if (cost(s, c, item, middle) <= big(s.cycles)) low = middle; else high = middle - 1 }
  return low
}
const project = (s: S, c: C, feature: string) => {
  const p = c.research.find(p => p.feature === feature)!, level = (s.research.find(r => r.feature === feature)?.level ?? 0) + 1
  return { p, level, cost: big(p.baseCost) * big(level) ** big(p.costPower) * big(s.priceLevel), seconds: Number(ceil(times([big(p.seconds) * big(level), 1n], factor(s, c, 'researchTime')))) }
}
const price = (s: S, c: C, a: A) => a.kind === 'startResearch' ? project(s, c, a.item).cost : a.kind === 'buy' ? cost(s, c, a.item, a.levels) : 0n

export function shape(c: C, a: A | { kind: 'wait' }, fail: Fail) {
  if (a.kind === 'buy' && (![...c.parts, ...c.upgrades, ...c.designs].some(x => x.item === a.item) || !Number.isSafeInteger(a.levels) || a.levels < 1)) fail('malformed')
  if (a.kind === 'startResearch' && !c.research.some(p => p.feature === a.item)) fail('malformed')
  if (a.kind === 'planOn' && (!a.order.length || new Set(a.order).size !== a.order.length || a.order.some(f => !c.research.some(p => p.feature === f)))) fail('malformed')
  if (!['wait', 'buy', 'overclock', 'startResearch', 'planOn', 'planOff'].includes(a.kind)) fail('malformed')
}
function refusal(s: S, c: C, a: A, checkQuote: boolean): Reason | undefined {
  if (a.kind === 'planOff') return undefined
  if (a.kind === 'planOn') return has(s, c.planFrom) || (a.order.length === 1 && has(s, project(s, c, a.order[0]!).p.from)) ? undefined : 'locked'
  if (a.kind === 'overclock') return s.tick < s.cooldownUntil ? 'cooling' : undefined
  if (a.kind === 'buy') {
    const d = c.designs.find(d => d.item === a.item), x = d ?? [...c.parts, ...c.upgrades].find(x => x.item === a.item)!, own = level(s, c, a.item)
    if (!(d && own) && (!has(s, x.from) || d?.needs.some(n => count(s, n.item) < n.count))) return 'locked'
    if (own + a.levels > limit(c, a.item)) return 'maxLevel'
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
const strictly = <T extends object>(o: T) => Object.fromEntries(Object.entries(o).filter(([, v]) => v !== undefined)) as T
function sort(s: S, c: C) {
  const place = (list: string[]) => (a: string, b: string) => list.indexOf(a) - list.indexOf(b)
  const upgrades = place(c.upgrades.map(u => u.item)), designs = place(c.designs.map(d => d.item)), research = place(c.research.map(p => p.feature))
  s.upgrades.sort((a, b) => upgrades(a.item, b.item)); s.designs.sort((a, b) => designs(a.item, b.item)); s.research.sort((a, b) => research(a.feature, b.feature))
}
/** Adds what was bought, without charging for it. */
function install(s: S, c: C, item: string, levels: number) {
  const upgrade = c.upgrades.find(u => u.item === item), design = c.designs.find(d => d.item === item), mine = s.upgrades.find(u => u.item === item)
  if (item in FIELD) s[FIELD[item as Part]] += levels
  else if (design) s.designs.push({ item, bonus: design.bonus })
  else if (mine) { mine.level += levels; mine.bonus += levels * upgrade!.bonus } else s.upgrades.push({ item, level: levels, bonus: levels * upgrade!.bonus })
  sort(s, c)
}
function learn(s: S, c: C, feature: string, level: number, bonusBps: number) {
  const mine = s.research.find(r => r.feature === feature)
  if (mine) { mine.level = level; mine.bonusBps += bonusBps } else s.research.push({ feature, level, bonusBps })
  sort(s, c)
}
/** A purchase or a finished project acts at once on a running Overclock and a running project. */
function change(s: S, c: C, apply: () => void) {
  const old = overclock(s, c), before = factor(s, c, 'researchTime')
  apply()
  const now = overclock(s, c), share = factor(s, c, 'researchTime')
  if (s.boost && s.tick < s.boost.endTick) {
    if (now.seconds > old.seconds) s.boost.endTick += now.seconds - old.seconds
    if (now.opsBps > old.opsBps) s.boost.opsBps = Math.max(s.boost.opsBps, now.opsBps)
    if (now.cyclesBps > old.cyclesBps) s.boost.cyclesBps = Math.max(s.boost.cyclesBps, now.cyclesBps)
  }
  if (s.job && before[0] * share[1] !== share[0] * before[1]) s.job.dueTick = s.tick + Number(ceil(times([big(s.job.dueTick - s.tick), 1n], times(share, [before[1], before[0]]))))
}
/** Bonuses that the catalog in force makes stronger are raised, and never lowered. */
function raise(s: S, c: C) {
  for (const o of s.upgrades) { const u = c.upgrades.find(u => u.item === o.item)!; o.bonus = Math.max(o.bonus, Math.min(o.level, u.limit) * u.bonus) }
  for (const o of s.designs) o.bonus = Math.max(o.bonus, c.designs.find(d => d.item === o.item)!.bonus)
  for (const o of s.research) { const p = c.research.find(p => p.feature === o.feature)!; o.bonusBps = Math.max(o.bonusBps, Math.min(o.level, p.limit) * p.bonusBps) }
  const running = c.research.find(p => p.feature === s.job?.feature)
  if (s.job && running && s.job.level <= running.limit) s.job.bonusBps = Math.max(s.job.bonusBps, running.bonusBps)
  sort(s, c)
}
/** A save of rule 2 in the shape of rule 3. */
function convert({ coolers, boost, plan, ...kept }: MachinesState): S {
  return strictly({
    ...kept, stateVersion: 3, designs: [], upgrades: [...kept.upgrades, ...(coolers ? [{ item: 'cooler', level: coolers, bonus: coolers * 900 }] : [])],
    boost: boost && { startId: boost.startId, endTick: boost.endTick, cyclesBps: boost.cyclesFactor * 10_000, opsBps: boost.opsFactor * 10_000 }
  }) as S
}
const genesis = (c: C): S => ({ stateVersion: 3, tick: 0, cycles: c.startCycles, operations: '0', cyclesRemainder: 0, opsRemainder: 0, speed: '1', priceLevel: '1', cores: 1, memory: 1, supplies: 0, upgrades: [], designs: [], cooldownUntil: 0, research: [], unlocks: [] })

export interface Run { context: { mode: string; initialTick: number; targetTick: number }; catalog: C; state?: S | MachinesState | State; events: { eventId: string; deltaSeconds: number; activity: 'active' | 'away'; action: MachinesAction | { kind: 'wait' } }[] }
export function evaluate({ catalog: c, events, context, state }: Run, fail: Fail) {
  let effects: MachinesEffect[] = [], s: S, now: Record<string, ReturnType<typeof rates>> = {}
  // Everything that changes a rate also has an effect, so rates are worked out again only then.
  const emit = (e: Omit<MachinesEffect, 'tick' | 'ordinal'>) => { now = {}; effects.push({ ...e, tick: s.tick, ordinal: effects.length }) }
  const balance = (whole: 'cycles' | 'operations', rest: 'cyclesRemainder' | 'opsRemainder', milli: bigint) => {
    if (milli / 1000n >= LIMIT) fail('numericLimit')
    s[whole] = String(milli / 1000n); s[rest] = Number(milli % 1000n)
  }
  const reach = () => {
    for (const stage of c.stages) if (!has(s, stage.feature) && big(s.operations) >= big(stage.operations)) {
      s.unlocks.push({ feature: stage.feature, source: stage.feature, catalogId: c.catalogId, tick: s.tick })
      emit({ sourceId: stage.feature, kind: 'unlock', targetId: stage.feature, level: 1 })
      s.speed = String(big(s.speed) * big(stage.speed)); s.priceLevel = String(big(s.priceLevel) * big(stage.prices))
      balance('cycles', 'cyclesRemainder', (big(s.cycles) * 1000n + big(s.cyclesRemainder)) * big(stage.prices))
      if (s.plan) s.plan = { ...s.plan, ceiling: String(big(s.plan.ceiling) * big(stage.prices)) }
      if (c.parts.find(p => p.item === 'supply')!.from === stage.feature && s.cores > s.supplies) { s.supplies = s.cores; emit({ sourceId: stage.feature, kind: 'grant', targetId: 'supply', level: s.supplies }) }
    }
  }
  if (state?.stateVersion === 1) {
    // The older calculator moves it to rule 2. It needs only the stages, the parts and names for the rest.
    const old = { ...c, ruleVersion: 2, stateVersion: 2, cooler: { baseCost: '1', seconds: 900, limit: 1 }, upgrades: [] } as any
    const moved = evaluateMachines({ catalog: old, context: { ...context, targetTick: context.initialTick }, state: state as State, events: [] }, fail)
    if (moved.result !== 'complete') throw new Error('a history without decisions is never refused')
    s = convert(moved.state); effects = moved.effects
  } else s = state?.stateVersion === 2 ? convert(structuredClone(state) as MachinesState) : structuredClone((state as S | undefined) ?? genesis(c))
  raise(s, c)
  if (context.initialTick !== s.tick) fail('invalidState')

  const begin = (feature: string, startId: string) => {
    const { p, level, cost, seconds } = project(s, c, feature)
    s.cycles = String(big(s.cycles) - cost)
    s.job = { startId, feature, level, dueTick: s.tick + seconds, paid: String(cost), bonusBps: p.bonusBps }
    emit({ sourceId: startId, kind: 'jobStarted', targetId: feature, cyclesDelta: `-${cost}`, level })
  }
  const second = (activity: 'active' | 'away') => {
    let paid = true
    if (activity === 'active') delete s.away
    else if (context.mode !== 'season') {
      s.away ??= { used: 0, allowance: allowance(s, c) }
      paid = s.away.used < s.away.allowance
      if (paid) s.away.used++
    }
    if (paid) {
      const { operationsMilli, cyclesMilli } = now[activity] ??= rates(s, c, activity === 'away' && context.mode !== 'season')
      balance('operations', 'opsRemainder', big(s.operations) * 1000n + big(s.opsRemainder) + big(operationsMilli))
      balance('cycles', 'cyclesRemainder', big(s.cycles) * 1000n + big(s.cyclesRemainder) + big(cyclesMilli))
    }
    s.tick++
    if (s.boost && s.boost.endTick <= s.tick) { emit({ sourceId: s.boost.startId, kind: 'boostEnded', targetId: 'overclock', level: 0 }); delete s.boost }
    if (s.job && s.job.dueTick <= s.tick) {
      const { feature, level, bonusBps, startId } = s.job
      delete s.job
      change(s, c, () => learn(s, c, feature, level, bonusBps))
      emit({ sourceId: startId, kind: 'jobFinished', targetId: feature, level })
    }
    reach()
    if (!s.plan || s.job) return
    const next = s.plan.order.map(f => project(s, c, f)).find(x => has(s, x.p.from) && x.level <= x.p.limit && x.cost <= big(s.plan!.ceiling))
    if (next && next.cost <= big(s.cycles)) begin(next.p.feature, `repeat.${next.p.feature}.${next.level}`)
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
      const paid = price(s, c, a)
      s.cycles = String(big(s.cycles) - paid)
      change(s, c, () => install(s, c, a.item, a.levels))
      emit({ sourceId: e.eventId, kind: 'purchase', targetId: a.item, cyclesDelta: `-${paid}`, level: level(s, c, a.item) })
    } else if (a.kind === 'overclock') {
      const fresh = overclock(s, c), on = s.boost
      s.boost = { startId: e.eventId, endTick: Math.max(s.tick + fresh.seconds, on?.endTick ?? 0), cyclesBps: Math.max(fresh.cyclesBps, on?.cyclesBps ?? 0), opsBps: Math.max(fresh.opsBps, on?.opsBps ?? 0) }
      s.cooldownUntil = s.tick + c.boost.cooldown
      emit({ sourceId: e.eventId, kind: 'boostStarted', targetId: 'overclock', level: 1 })
    } else if (a.kind === 'startResearch') begin(a.item, e.eventId)
    else if (a.kind === 'planOn') s.plan = { order: a.order, ceiling: a.ceiling }
    else delete s.plan
  }
  if (s.tick !== context.targetTick) fail('malformed')
  return { result: 'complete' as const, state: s, effects, incomeIntervals: 0 }
}

export function quote(given: S, c: C, a: MachinesProposal): DesignsQuote {
  const s = structuredClone(given)
  raise(s, c)
  const reason = refusal(s, c, a, false)
  if (reason) return { allowed: false, reason }
  const next = structuredClone(s), paid = String(price(s, c, a)), present = output(s, c)
  if (a.kind === 'overclock') { const { seconds: _, ...strength } = overclock(s, c); next.boost = { startId: 'quote', endTick: s.tick + 1, cyclesBps: Math.max(strength.cyclesBps, runs(s)?.cyclesBps ?? 0), opsBps: Math.max(strength.opsBps, runs(s)?.opsBps ?? 0) } }
  if (a.kind === 'startResearch') { const { p, level, seconds } = project(s, c, a.item); change(next, c, () => learn(next, c, a.item, level, p.bonusBps)); return { allowed: true, price: paid, present, seconds, ...output(next, c) } }
  if (a.kind !== 'buy') return { allowed: true, price: paid, present, ...output(next, c) }
  change(next, c, () => install(next, c, a.item, a.levels))
  return { allowed: true, price: paid, present, most: most(s, c, a.item), ...output(next, c) }
}
const runs = (s: S) => s.boost && s.tick < s.boost.endTick ? s.boost : undefined
