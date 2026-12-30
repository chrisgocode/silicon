/**
 * The independent oracle for rule version 4. Like the others it advances one second at a time, straight from the economy
 * requirements, and shares no code with the engine. Fractions are kept whole and rounded where the design says.
 */
import type { Cause, DesignsState, MachinesState, Part, Reason, SkillEffect, SkillRaises, SkillsAction, SkillsCatalog, SkillsEffect, SkillsEvent, SkillsOutput, SkillsProposal, SkillsQuote, SkillsReason, SkillsState, State } from '../src/contract'
import { evaluate as evaluateDesigns } from './designs-reference'
import type { Fail } from './machines-reference'

type C = SkillsCatalog
type S = SkillsState
type A = SkillsAction | SkillsProposal
type Ratio = [bigint, bigint]
const big = BigInt, LIMIT = 10n ** 256n, ONE = 10_000n
const times = (a: Ratio, b: Ratio): Ratio => [a[0] * b[0], a[1] * b[1]], floor = ([n, d]: Ratio) => n / d, ceil = ([n, d]: Ratio) => (n + d - 1n) / d
const SECONDS: SkillRaises[] = ['awaySeconds', 'overclockSeconds'], OFF: SkillRaises[] = ['partPrices', 'researchTime'], INTERVALS: SkillRaises[] = ['orders', 'autoOverclock']
const FIELD = { core: 'cores', memory: 'memory', supply: 'supplies' } as const

const has = (s: S, stage?: string) => stage === undefined || s.unlocks.some(u => u.feature === stage)
const count = (s: S, part: Part) => s[FIELD[part]]
const finished = (s: S) => s.research.reduce((n, r) => n + r.level, 0)
const listed = (c: C) => c.tree.flatMap(b => b.places.flat())
const learnt = (s: S, item: string) => s.skills.find(k => k.item === item)

/** The bonus of something that grows as things stand. `bonus` is that of one step. */
function grown(s: S, grows: SkillEffect['grows'], bonus: number, item?: string) {
  if (!grows) return big(bonus)
  const have = grows.with === 'research' ? finished(s) + 1 : grows.with === 'designs' ? s.designs.length + 1 : grows.with === 'skills' ? s.skills.length + Number(!learnt(s, item!)) : count(s, grows.with)
  const all = big(Math.floor(have / grows.every)) * big(bonus)
  return grows.most !== undefined && all > big(grows.most) ? big(grows.most) : all
}
/** What the learned skills give to one kind of bonus, one entry for each effect. */
const taught = (s: S, c: C, raises: SkillRaises) => listed(c).flatMap(k => { const mine = learnt(s, k.item); return mine ? k.effects.flatMap((e, i) => e.raises === raises ? [grown(s, e.grows, mine.bonuses[i]!, k.item)] : []) : [] })
/** Every owned entry that raises something, with its bonus. */
function owned(s: S, c: C, raises: SkillRaises): Ratio[] {
  const plain = SECONDS.includes(raises) || OFF.includes(raises), refined = (): Ratio => raises === 'levels' ? [1n, 1n] : factor(s, c, 'levels'), studied = (): Ratio => raises === 'projects' ? [1n, 1n] : factor(s, c, 'projects')
  return [
    ...c.upgrades.filter(u => u.raises === raises).flatMap(u => s.upgrades.filter(o => o.item === u.item)).map((o): Ratio => plain ? [big(o.bonus), 1n] : times([big(o.bonus), 1n], refined())),
    ...c.designs.filter(d => d.raises === raises).flatMap(d => s.designs.filter(o => o.item === d.item).map((o): Ratio => [grown(s, d.grows, o.bonus), 1n])),
    ...c.research.filter(p => p.raises === raises).flatMap(p => s.research.filter(o => o.feature === p.feature)).map((o): Ratio => OFF.includes(raises) ? [big(o.bonusBps), 1n] : times([big(o.bonusBps), 1n], studied())),
    ...taught(s, c, raises).map((b): Ratio => [b, 1n])
  ]
}
const factor = (s: S, c: C, raises: SkillRaises): Ratio => owned(s, c, raises).reduce((all, [n, d]) => times(all, [OFF.includes(raises) ? ONE * d - n : ONE * d + n, ONE * d]), [1n, 1n] as Ratio)
const seconds = (s: S, c: C, raises: SkillRaises) => owned(s, c, raises).reduce((sum, [n]) => sum + n, 0n)

const milestones = (s: S, c: C, part: Part) => c.milestones.filter(m => count(s, part) >= m).length
const contribution = (s: S, c: C, part: Part): Ratio => {
  const [n, d] = factor(s, c, 'doublings'), m = big(milestones(s, c, part))
  return times([big(count(s, part)) * big(c.parts.find(p => p.item === part)!.rate) * (2n * n) ** m, d ** m], factor(s, c, part))
}
const counted = (s: S, c: C) => c.parts.filter(p => has(s, p.from)).map(p => p.item)
const sum = (all: Ratio[]): Ratio => all.reduce(([a, b], [n, d]) => [a * d + n * b, b * d], [0n, 1n] as Ratio)
function rates(s: S, c: C, away: boolean, boosted = true) {
  const base = times(sum(counted(s, c).map(p => contribution(s, c, p))), [1000n * big(s.speed), 1n]), on = boosted && s.boost && s.tick < s.boost.endTick ? s.boost : { opsBps: 10_000, cyclesBps: 10_000 }
  const shared = times(times(base, factor(s, c, 'production')), away ? factor(s, c, 'away') : [1n, 1n]), rate = (raises: SkillRaises, bps: number) => String(floor(times(times(shared, factor(s, c, raises)), [big(bps), ONE])))
  return { operationsMilli: rate('operations', on.opsBps), cyclesMilli: rate('cycles', on.cyclesBps) }
}
const allowance = (s: S, c: C) => c.awaySeconds + Number(seconds(s, c, 'awaySeconds'))
const slots = (s: S, c: C) => 1 + Number(taught(s, c, 'labs').reduce((a, b) => a + b, 0n))
const interval = (s: S, c: C, kind: 'orders' | 'autoOverclock') => { const all = taught(s, c, kind).map(Number); return all.length ? Math.min(...all) : undefined }
/** What an Overclock would be if it started now. */
const overclock = (s: S, c: C) => {
  const strength = factor(s, c, 'overclock'), bps = (n: number) => Number(floor(times([big(n) * ONE, 1n], strength)))
  return { seconds: Number(floor(times([big(c.boost.duration) + seconds(s, c, 'overclockSeconds'), 1n], factor(s, c, 'overclockLength')))), cyclesBps: bps(c.boost.cyclesFactor), opsBps: bps(c.boost.opsFactor) }
}
export function output(s: S, c: C): SkillsOutput {
  const parts = counted(s, c), each = parts.map(p => contribution(s, c, p)), [n, d] = sum(each), millionths = (raises: SkillRaises) => Number(floor(times([1_000_000n, 1n], factor(s, c, raises))))
  return {
    rates: rates(s, c, false), shares: parts.map((item, i) => ({ item, bps: Number(each[i]![0] * d * ONE / (each[i]![1] * n)) })),
    away: { rates: rates(s, c, true, false), seconds: allowance(s, c) }, overclock: overclock(s, c), partPrices: millionths('partPrices'), researchTime: millionths('researchTime'),
    growing: c.designs.filter(d => d.grows).map(d => ({ item: d.item, bonus: Number(grown(s, d.grows, s.designs.find(o => o.item === d.item)?.bonus ?? d.bonus)) })), labs: slots(s, c),
    growingSkills: listed(c).filter(k => k.effects.some(e => e.grows)).map(k => ({ item: k.item, bonuses: k.effects.map((e, i) => Number(grown(s, e.grows, learnt(s, k.item)?.bonuses[i] ?? e.bonus, k.item))) }))
  }
}

const level = (s: S, c: C, item: string) => item in FIELD ? count(s, item as Part) : c.designs.some(d => d.item === item) ? Number(s.designs.some(o => o.item === item)) : s.upgrades.find(u => u.item === item)?.level ?? 0
const squares = (from: bigint, to: bigint) => { const f = (n: bigint) => (n - 1n) * n * (2n * n - 1n) / 6n; return f(to) - f(from) }
function cost(s: S, c: C, item: string, levels: number): bigint {
  const part = c.parts.find(p => p.item === item), upgrade = c.upgrades.find(u => u.item === item), own = level(s, c, item), all = big(s.priceLevel)
  if (part) return ceil(times([big(part.baseCost) * squares(big(own), big(own) + big(levels)) * all, 1n], factor(s, c, 'partPrices')))
  if (!upgrade) return big(c.designs.find(d => d.item === item)!.baseCost) * all
  let total = 0n
  for (let n = own; n < own + levels; n++) total += big(upgrade.baseCost) * big(upgrade.growth) ** big(n) / 10n ** big(n)
  return total * all
}
const limit = (c: C, item: string) => [...c.parts, ...c.upgrades].find(x => x.item === item)?.limit ?? 1
function most(s: S, c: C, item: string, money = big(s.cycles)) {
  let low = 0, high = Math.max(0, limit(c, item) - level(s, c, item))
  while (low < high) { const middle = Math.floor((low + high + 1) / 2); if (cost(s, c, item, middle) <= money) low = middle; else high = middle - 1 }
  return low
}
/** The first level of a project that is neither finished nor running. */
const project = (s: S, c: C, feature: string) => {
  const p = c.research.find(p => p.feature === feature)!, running = s.jobs.filter(j => j.feature === feature), level = (s.research.find(r => r.feature === feature)?.level ?? 0) + running.length + 1
  const own = Number(ceil(times([big(p.seconds) * big(level), 1n], factor(s, c, 'researchTime'))))
  // A level never finishes before the one below it, also when a later catalog made research faster in between.
  return { p, level, cost: big(p.baseCost) * big(level) ** big(p.costPower) * big(s.priceLevel), seconds: Math.max(own, ...running.map(j => j.dueTick - s.tick)) }
}
const price = (s: S, c: C, a: A) => a.kind === 'startResearch' ? project(s, c, a.item).cost : a.kind === 'buy' ? cost(s, c, a.item, a.levels) : 0n
/** What a skill costs now: what is held for it, or what the catalog asks. */
const held = (s: S, c: C, item: string) => learnt(s, item)?.cost ?? listed(c).find(k => k.item === item)!.cost

export function shape(c: C, a: A | { kind: 'wait' }, fail: Fail) {
  if (a.kind === 'buy' && (![...c.parts, ...c.upgrades, ...c.designs].some(x => x.item === a.item) || !Number.isSafeInteger(a.levels) || a.levels < 1)) fail('malformed')
  if (a.kind === 'startResearch' && !c.research.some(p => p.feature === a.item)) fail('malformed')
  if (a.kind === 'planOn' && (!a.order.length || new Set(a.order).size !== a.order.length || a.order.some(f => !c.research.some(p => p.feature === f)))) fail('malformed')
  const known = (item: string) => listed(c).some(k => k.item === item)
  if (c.planSkill !== undefined && !known(c.planSkill)) fail('malformed')
  if (a.kind === 'learn' && !known(a.item)) fail('malformed')
  if (a.kind === 'rebuild' && (new Set(a.skills).size !== a.skills.length || !a.skills.every(known))) fail('malformed')
  if (a.kind === 'setOrders' && !(a.orders.reserveBps >= 0 && a.orders.reserveBps <= 9000)) fail('malformed')
  if (!['wait', 'buy', 'overclock', 'startResearch', 'planOn', 'planOff', 'learn', 'rebuild', 'setOrders'].includes(a.kind)) fail('malformed')
}
/** Whether the places allow a skill next to those named, and the machine has something for it to act on. */
function open(s: S, c: C, item: string, named: string[]) {
  if (!s.insights) return false
  for (const { places } of c.tree) for (const [depth, place] of places.entries()) {
    if (!place.some(k => k.item === item)) continue
    if (depth && !places[depth - 1]!.some(k => named.includes(k.item))) return false
    if (place.some(k => k.item !== item && named.includes(k.item))) return false
  }
  return listed(c).find(k => k.item === item)!.effects.every(({ raises }) => {
    if (raises === 'doublings') return counted(s, c).some(p => milestones(s, c, p) > 0)
    if (raises === 'projects') return s.research.some(r => r.level > 0 && !OFF.includes(c.research.find(p => p.feature === r.feature)!.raises))
    if (raises === 'levels') return s.upgrades.some(o => o.level > 0 && ![...SECONDS, ...OFF].includes(c.upgrades.find(u => u.item === o.item)!.raises))
    return raises !== 'supply' || has(s, c.parts.find(p => p.item === 'supply')!.from)
  })
}
function refusal(s: S, c: C, a: A, checkQuote: boolean): SkillsReason | undefined {
  if (a.kind === 'planOff') return undefined
  if (a.kind === 'planOn' && !s.plan && c.planSkill !== undefined && !learnt(s, c.planSkill)) return 'locked'
  if (a.kind === 'planOn') return has(s, c.planFrom) || (a.order.length === 1 && has(s, project(s, c, a.order[0]!).p.from)) ? undefined : 'locked'
  if (a.kind === 'overclock') return s.tick < s.cooldownUntil ? 'cooling' : undefined
  if (a.kind === 'setOrders') return interval(s, c, 'orders') === undefined ? 'locked' : undefined
  if (a.kind === 'learn') {
    if (learnt(s, a.item)) return 'maxLevel'
    if (!open(s, c, a.item, s.skills.map(k => k.item))) return 'locked'
    const cost = held(s, c, a.item)
    if (checkQuote && 'quotedInsights' in a && a.quotedInsights !== cost) return 'priceChanged'
    return s.insights - s.skills.reduce((n, k) => n + k.cost, 0) < cost ? 'insufficientInsights' : undefined
  }
  if (a.kind === 'rebuild') {
    if (!s.rebuild || !a.skills.every(item => open(s, c, item, a.skills))) return 'locked'
    const cost = a.skills.reduce((n, item) => n + held(s, c, item), 0)
    if (checkQuote && 'quotedInsights' in a && a.quotedInsights !== cost) return 'priceChanged'
    return s.insights < cost ? 'insufficientInsights' : undefined
  }
  if (a.kind === 'buy') {
    const d = c.designs.find(d => d.item === a.item), x = d ?? [...c.parts, ...c.upgrades].find(x => x.item === a.item)!, own = level(s, c, a.item)
    if (!(d && own) && (!has(s, x.from) || d?.needs.some(n => count(s, n.item) < n.count))) return 'locked'
    if (own + a.levels > limit(c, a.item)) return 'maxLevel'
  } else {
    const { p, level } = project(s, c, a.item)
    if (!has(s, p.from)) return 'locked'
    if (level > p.limit) return 'maxLevel'
    if (s.jobs.length >= slots(s, c)) return 'slotBusy'
  }
  const cost = price(s, c, a)
  if (checkQuote && 'quotedCost' in a && big(a.quotedCost) !== cost) return 'priceChanged' satisfies Reason
  return big(s.cycles) < cost ? 'insufficientCycles' : undefined
}
function sort(s: S, c: C) {
  const place = (list: string[]) => (a: string, b: string) => list.indexOf(a) - list.indexOf(b)
  const upgrades = place(c.upgrades.map(u => u.item)), designs = place(c.designs.map(d => d.item)), research = place(c.research.map(p => p.feature)), skills = place(listed(c).map(k => k.item))
  s.upgrades.sort((a, b) => upgrades(a.item, b.item)); s.designs.sort((a, b) => designs(a.item, b.item)); s.research.sort((a, b) => research(a.feature, b.feature)); s.skills.sort((a, b) => skills(a.item, b.item))
}
/** The points of an upgrade after further levels. */
function after(u: C['upgrades'][number], points: number, levels: number) {
  if (!u.compounds) return points + levels * u.bonus
  let factor = 10_000n + big(points)
  for (let i = 0; i < levels; i++) factor = factor * big(10_000 + u.bonus) / 10_000n
  return Number(factor - 10_000n)
}
/** Adds what was bought, without charging for it. */
function install(s: S, c: C, item: string, levels: number) {
  const upgrade = c.upgrades.find(u => u.item === item), design = c.designs.find(d => d.item === item), mine = s.upgrades.find(u => u.item === item)
  if (item in FIELD) s[FIELD[item as Part]] += levels
  else if (design) s.designs.push({ item, bonus: design.bonus })
  else if (mine) { mine.level += levels; mine.bonus = after(upgrade!, mine.bonus, levels) } else s.upgrades.push({ item, level: levels, bonus: after(upgrade!, 0, levels) })
  sort(s, c)
}
function study(s: S, c: C, feature: string, level: number, bonusBps: number) {
  const mine = s.research.find(r => r.feature === feature)
  if (mine) { mine.level = level; mine.bonusBps += bonusBps } else s.research.push({ feature, level, bonusBps })
  sort(s, c)
}
/** The whole tree afterwards. What was learned before keeps what it holds. */
function plant(s: S, c: C, items: string[]) {
  s.skills = items.map(item => learnt(s, item) ?? { item, cost: held(s, c, item), bonuses: listed(c).find(k => k.item === item)!.effects.map(e => e.bonus) })
  sort(s, c)
}
/** Whatever changes the machine acts at once on a running Overclock and on running projects, and never against them. */
function change(s: S, c: C, apply: () => void) {
  const old = overclock(s, c), before = factor(s, c, 'researchTime')
  apply()
  const now = overclock(s, c), share = factor(s, c, 'researchTime')
  if (s.boost && s.tick < s.boost.endTick) {
    if (now.seconds > old.seconds) s.boost.endTick += now.seconds - old.seconds
    if (now.opsBps > old.opsBps) s.boost.opsBps = Math.max(s.boost.opsBps, now.opsBps)
    if (now.cyclesBps > old.cyclesBps) s.boost.cyclesBps = Math.max(s.boost.cyclesBps, now.cyclesBps)
  }
  if (share[0] * before[1] < before[0] * share[1]) for (const job of s.jobs) job.dueTick = s.tick + Number(ceil(times([big(job.dueTick - s.tick), 1n], times(share, [before[1], before[0]]))))
}
/** All steps in one list, every stage first among its own. */
const ladder = (c: C) => c.stages.flatMap(stage => [{ stage: stage.feature, number: 1, operations: stage.operations, insights: stage.insights }, ...stage.steps.map((x, i) => ({ stage: stage.feature, number: i + 2, ...x }))])
/** Bonuses that the catalog in force makes better are improved, and never made worse. */
function raise(s: S, c: C) {
  for (const o of s.upgrades) {
    const u = c.upgrades.find(u => u.item === o.item)!
    if (u.compounds) while (o.level < u.limit && after(u, 0, o.level) < o.bonus) o.level++
    o.bonus = Math.max(o.bonus, after(u, 0, Math.min(o.level, u.limit)))
  }
  for (const o of s.designs) o.bonus = Math.max(o.bonus, c.designs.find(d => d.item === o.item)!.bonus)
  for (const o of s.research) { const p = c.research.find(p => p.feature === o.feature)!; o.bonusBps = Math.max(o.bonusBps, Math.min(o.level, p.limit) * p.bonusBps) }
  for (const j of s.jobs) { const p = c.research.find(p => p.feature === j.feature)!; if (j.level <= p.limit) j.bonusBps = Math.max(j.bonusBps, p.bonusBps) }
  for (const o of s.skills) {
    const k = listed(c).find(k => k.item === o.item)!
    o.cost = Math.min(o.cost, k.cost)
    o.bonuses = o.bonuses.map((b, i) => INTERVALS.includes(k.effects[i]!.raises) ? Math.min(b, k.effects[i]!.bonus) : Math.max(b, k.effects[i]!.bonus))
  }
  s.insights = Math.max(s.insights, ladder(c).slice(0, s.steps).reduce((n, x) => n + x.insights, 0))
  sort(s, c)
}
const threshold = (c: C, feature: string) => c.stages.find(x => x.feature === feature)!.operations
const heading = (s: S, c: C) => (c.stages.find(x => !has(s, x.feature)) ?? c.stages.at(-1)!).feature
/** Takes the goals of the catalog. A higher one multiplies the machine, and the factor is returned. */
function moveGoal(s: S, c: C, fail: Fail) {
  const next = big(threshold(c, s.goal.feature)), kept = big(s.goal.operations), by = next > kept ? ceil([next, kept]) : 1n
  s.goal = { feature: s.goal.feature, operations: String(next) }
  if (by === 1n) return 1
  for (const [whole, rest] of [['operations', 'opsRemainder'], ['cycles', 'cyclesRemainder']] as const) {
    const milli = (big(s[whole]) * 1000n + big(s[rest])) * by
    if (milli / 1000n >= LIMIT) fail('numericLimit')
    s[whole] = String(milli / 1000n); s[rest] = Number(milli % 1000n)
  }
  s.speed = String(big(s.speed) * by); s.priceLevel = String(big(s.priceLevel) * by)
  if (s.plan) s.plan = { ...s.plan, ceiling: String(big(s.plan.ceiling) * by) }
  return Number(by)
}
const FIRST = () => ({ parts: true, upgrades: true, designs: true, reserveBps: 5000 })
const strictly = <T extends object>(o: T) => Object.fromEntries(Object.entries(o).filter(([, v]) => v !== undefined)) as T
/** The stages that rule 3 had, with its goals. A stage that came later is not listed. */
const earlier = (c: C) => c.stages.flatMap(({ feature, speed, prices }) => { const g = c.earlierGoals.find(g => g.feature === feature); return g ? [{ feature, speed, prices, operations: g.operations }] : [] })
/** A save of rule 3 in the shape of rule 4, before it moves with its goal. */
function convert({ job, plan: _, ...kept }: DesignsState, c: C): S {
  const s = strictly({ ...kept, stateVersion: 4, jobs: job ? [job] : [], steps: 0, insights: 0, skills: [], rebuild: true, orders: FIRST(), goal: { feature: '', operations: '0' } }) as S
  // Only stages that rule 3 had can have been a goal.
  const known = earlier(c), next = known.find(x => !has(s, x.feature)) ?? known.at(-1)!
  s.goal = { feature: next.feature, operations: next.operations }
  return s
}
const genesis = (c: C): S => ({
  stateVersion: 4, tick: 0, cycles: c.startCycles, operations: '0', cyclesRemainder: 0, opsRemainder: 0, speed: '1', priceLevel: '1', cores: 1, memory: 1, supplies: 0, upgrades: [], designs: [], cooldownUntil: 0, research: [], unlocks: [],
  jobs: [], steps: 0, insights: 0, skills: [], rebuild: false, orders: FIRST(), goal: { feature: c.stages[0]!.feature, operations: c.stages[0]!.operations }
})

/** Brings any older save to the shape of rule 4 at the same tick, before goals and bonuses are compared. */
export function enter(state: S | { stateVersion: number }, c: C, context: { mode: string; initialTick: number }, fail: Fail): { state: S; effects: SkillsEffect[] } {
  if (state.stateVersion === 4) return { state: structuredClone(state as S), effects: [] }
  if (state.stateVersion === 3) return { state: convert(structuredClone(state) as DesignsState, c), effects: [] }
  // The older calculator moves it to rule 3 with the goals of that rule.
  const moved = evaluateDesigns({ catalog: { ...c, ruleVersion: 3, stateVersion: 3, stages: earlier(c) }, context: { ...context, targetTick: context.initialTick }, state: structuredClone(state) as State, events: [] }, fail)
  if (moved.result !== 'complete') throw new Error('a history without decisions is never refused')
  return { state: convert(moved.state, c), effects: moved.effects }
}
export interface Run { context: { mode: string; initialTick: number; targetTick: number }; catalog: C; state?: S | DesignsState | MachinesState | State; events: SkillsEvent[] }
export function evaluate({ catalog: c, events, context, state }: Run, fail: Fail) {
  let effects: SkillsEffect[] = [], s: S, now: Record<string, ReturnType<typeof rates>> = {}
  const entering = !!state && state.stateVersion < 4, solo = context.mode !== 'season'
  // Everything that changes a rate also has an effect, so rates are worked out again only then.
  const emit = (e: Omit<SkillsEffect, 'tick' | 'ordinal'>) => { now = {}; effects.push({ ...e, tick: s.tick, ordinal: effects.length }) }
  const balance = (whole: 'cycles' | 'operations', rest: 'cyclesRemainder' | 'opsRemainder', milli: bigint) => {
    if (milli / 1000n >= LIMIT) fail('numericLimit')
    s[whole] = String(milli / 1000n); s[rest] = Number(milli % 1000n)
  }
  const supply = c.parts.find(p => p.item === 'supply')!.from
  const reach = (moving = false) => {
    for (const [index, stage] of c.stages.entries()) if (!has(s, stage.feature) && big(s.operations) >= big(stage.operations)) {
      s.unlocks.push({ feature: stage.feature, source: stage.feature, catalogId: c.catalogId, tick: s.tick })
      emit({ sourceId: stage.feature, kind: 'unlock', targetId: stage.feature, level: 1 })
      s.speed = String(big(s.speed) * big(stage.speed)); s.priceLevel = String(big(s.priceLevel) * big(stage.prices))
      balance('cycles', 'cyclesRemainder', (big(s.cycles) * 1000n + big(s.cyclesRemainder)) * big(stage.prices))
      if (s.plan) s.plan = { ...s.plan, ceiling: String(big(s.plan.ceiling) * big(stage.prices)) }
      if (supply === stage.feature && s.cores > s.supplies) { s.supplies = s.cores; emit({ sourceId: stage.feature, kind: 'grant', targetId: 'supply', level: s.supplies }) }
      // Rebuilds come with the stage that opens power and every later one: "from Adder on".
      if (index >= c.stages.findIndex(x => x.feature === supply)) s.rebuild = true
    }
    s.goal = goalOf(heading(s, c))
    const all = ladder(c), last = all.findLastIndex(x => x.number === 1 && has(s, x.stage)), met = all.findLastIndex(x => big(s.operations) >= big(x.operations)), to = Math.max(s.steps, last + 1, met + 1), from = s.steps
    for (const step of all.slice(from, to)) {
      s.steps++; s.insights += step.insights
      if (!moving) emit({ sourceId: `${step.stage}.${step.number}`, kind: 'step', targetId: step.stage, level: step.number, insights: step.insights })
    }
    if (moving && to > from) { const top = all[to - 1]!; emit({ sourceId: `${top.stage}.${top.number}`, kind: 'steps', targetId: top.stage, level: to, insights: s.insights }) }
  }
  const goalOf = (feature: string) => ({ feature, operations: threshold(c, feature) })
  if (!state) s = genesis(c)
  else { const entered = enter(state, c, context, fail); s = entered.state; effects = entered.effects }
  if (context.initialTick !== s.tick) fail('invalidState')
  const by = moveGoal(s, c, fail)
  if (by > 1) emit({ sourceId: s.goal.feature, kind: 'goal', targetId: s.goal.feature, level: by })
  raise(s, c)

  const begin = (feature: string, startId: string) => {
    const { p, level, cost, seconds } = project(s, c, feature)
    s.cycles = String(big(s.cycles) - cost)
    s.jobs.push({ startId, feature, level, dueTick: s.tick + seconds, paid: String(cost), bonusBps: p.bonusBps })
    emit({ sourceId: startId, kind: 'jobStarted', targetId: feature, cyclesDelta: `-${cost}`, level })
  }
  const hurry = (startId: string) => {
    const fresh = overclock(s, c), on = s.boost
    s.boost = { startId, endTick: Math.max(s.tick + fresh.seconds, on?.endTick ?? 0), cyclesBps: Math.max(fresh.cyclesBps, on?.cyclesBps ?? 0), opsBps: Math.max(fresh.opsBps, on?.opsBps ?? 0) }
    s.cooldownUntil = s.tick + c.boost.cooldown
    emit({ sourceId: startId, kind: 'boostStarted', targetId: 'overclock', level: 1 })
  }
  function order() {
    let rest = big(s.cycles) - ceil([big(s.cycles) * big(s.orders.reserveBps), ONE])
    const sourceId = `auto.orders.${s.tick}`, bought = new Map<string, { levels: number; paid: bigint }>()
    const buy = (item: string, levels: number) => {
      const paid = cost(s, c, item, levels), line = bought.get(item) ?? { levels: 0, paid: 0n }
      s.cycles = String(big(s.cycles) - paid); rest -= paid
      change(s, c, () => install(s, c, item, levels))
      bought.set(item, { levels: line.levels + levels, paid: line.paid + paid })
    }
    if (s.orders.designs) for (const d of c.designs) if (!refusal({ ...s, cycles: String(rest) }, c, { kind: 'buy', item: d.item, levels: 1 }, false)) buy(d.item, 1)
    if (s.orders.upgrades) for (let n = 0; n < 100; n++) {
      const sale = c.upgrades.filter(u => has(s, u.from) && level(s, c, u.item) < u.limit).map(u => ({ item: u.item, cost: cost(s, c, u.item, 1) })), cheapest = sale.reduce<typeof sale[number] | undefined>((a, b) => a && a.cost <= b.cost ? a : b, undefined)
      if (!cheapest || cheapest.cost * 3n > rest) break
      buy(cheapest.item, 1)
    }
    if (s.orders.parts) {
      const sale = c.parts.filter(p => has(s, p.from) && level(s, c, p.item) < p.limit), share = sale.length ? rest / big(sale.length) : 0n
      for (const { item } of sale) { const levels = most(s, c, item, share); if (levels) buy(item, levels) }
    }
    const place = [...c.designs, ...c.upgrades, ...c.parts].map(x => x.item)
    for (const [targetId, { levels, paid }] of [...bought].sort(([a], [b]) => place.indexOf(a) - place.indexOf(b))) emit({ sourceId, kind: 'purchase', targetId, cyclesDelta: `-${paid}`, level: level(s, c, targetId), levels })
  }
  const second = (activity: 'active' | 'away') => {
    let paid = true
    if (activity === 'active') delete s.away
    else if (solo) {
      s.away ??= { used: 0, allowance: allowance(s, c) }
      paid = s.away.used < s.away.allowance
      if (paid) s.away.used++
    }
    if (paid) {
      const { operationsMilli, cyclesMilli } = now[activity] ??= rates(s, c, activity === 'away' && solo)
      balance('operations', 'opsRemainder', big(s.operations) * 1000n + big(s.opsRemainder) + big(operationsMilli))
      balance('cycles', 'cyclesRemainder', big(s.cycles) * 1000n + big(s.cyclesRemainder) + big(cyclesMilli))
    }
    s.tick++
    if (s.boost && s.boost.endTick <= s.tick) { emit({ sourceId: s.boost.startId, kind: 'boostEnded', targetId: 'overclock', level: 0 }); delete s.boost }
    for (;;) {
      const i = s.jobs.findIndex(j => j.dueTick <= s.tick)
      if (i < 0) break
      const [{ feature, level, bonusBps, startId }] = s.jobs.splice(i, 1) as [S['jobs'][number]]
      change(s, c, () => study(s, c, feature, level, bonusBps))
      emit({ sourceId: startId, kind: 'jobFinished', targetId: feature, level })
    }
    reach()
    if (s.plan && s.jobs.length < slots(s, c)) {
      const next = s.plan.order.map(f => project(s, c, f)).find(x => has(s, x.p.from) && x.level <= x.p.limit && x.cost <= big(s.plan!.ceiling))
      if (next && next.cost <= big(s.cycles)) begin(next.p.feature, `repeat.${next.p.feature}.${next.level}`)
    }
    if (activity === 'active' || !solo || !paid) return
    const { used, allowance: all } = s.away!, fast = interval(s, c, 'autoOverclock'), often = interval(s, c, 'orders'), half = fast && Math.floor(fast / 2)
    if (fast && used >= half! && (used - half!) % fast === 0 && used < all && s.tick >= s.cooldownUntil) hurry(`auto.overclock.${s.tick}`)
    if (often && used % often === 0) order()
  }
  reach(entering)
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
    } else if (a.kind === 'overclock') hurry(e.eventId)
    else if (a.kind === 'startResearch') begin(a.item, e.eventId)
    else if (a.kind === 'learn') {
      change(s, c, () => plant(s, c, [...s.skills.map(k => k.item), a.item]))
      emit({ sourceId: e.eventId, kind: 'learned', targetId: a.item, level: 1 })
    } else if (a.kind === 'rebuild') {
      const drops = s.skills.some(k => !a.skills.includes(k.item)), planned = () => c.planSkill !== undefined && !!learnt(s, c.planSkill), had = planned()
      change(s, c, () => plant(s, c, a.skills))
      if (drops) s.rebuild = false
      if (had && !planned()) delete s.plan
      emit({ sourceId: e.eventId, kind: 'rebuilt', targetId: 'skills', level: a.skills.length })
    } else if (a.kind === 'setOrders') s.orders = { ...a.orders }
    else if (a.kind === 'planOn') s.plan = { order: a.order, ceiling: a.ceiling }
    else delete s.plan
  }
  if (s.tick !== context.targetTick) fail('malformed')
  return { result: 'complete' as const, state: s, effects, incomeIntervals: 0 }
}

export function quote(given: S, c: C, a: SkillsProposal, fail: Fail): SkillsQuote {
  const s = structuredClone(given)
  moveGoal(s, c, fail)
  raise(s, c)
  const reason = refusal(s, c, a, false)
  if (reason) return { allowed: false, reason }
  const next = structuredClone(s), present = output(s, c)
  if (a.kind === 'learn' || a.kind === 'rebuild') {
    const items = a.kind === 'rebuild' ? a.skills : [...s.skills.map(k => k.item), a.item], insights = a.kind === 'rebuild' ? items.reduce((n, item) => n + held(s, c, item), 0) : held(s, c, a.item)
    change(next, c, () => plant(next, c, items))
    return { allowed: true, insights, present, ...output(next, c) }
  }
  const paid = String(price(s, c, a)), on = s.boost && s.tick < s.boost.endTick ? s.boost : undefined
  if (a.kind === 'overclock') { const { seconds: _, ...strength } = overclock(s, c); next.boost = { startId: 'quote', endTick: s.tick + 1, cyclesBps: Math.max(strength.cyclesBps, on?.cyclesBps ?? 0), opsBps: Math.max(strength.opsBps, on?.opsBps ?? 0) } }
  if (a.kind === 'startResearch') {
    const { p, seconds } = project(s, c, a.item), done = s.research.find(r => r.feature === a.item)?.level ?? 0
    // As if this level alone had finished, whatever else runs.
    change(next, c, () => study(next, c, a.item, done + 1, p.bonusBps))
    return { allowed: true, price: paid, present, seconds, ...output(next, c) }
  }
  if (a.kind !== 'buy') return { allowed: true, price: paid, present, ...output(next, c) }
  change(next, c, () => install(next, c, a.item, a.levels))
  return { allowed: true, price: paid, present, most: most(s, c, a.item), ...output(next, c) }
}
