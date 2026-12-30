import type { Engine, NetworkEffect, NetworkPart, NetworkRaises, NetworkSkill, NetworksAction, NetworksCatalog, NetworksEvent, NetworksResult, NetworksState, SkillsState } from '../src/contract'
import { players, type Player } from './simulator'

/** What makes one game of the scripted player of rule 5 different from that of the regular player. */
export interface NetworksSetup {
  engine: Engine
  /** The published catalog, byte for byte. */
  catalog: Uint8Array
  /** The machine to go on with, of rule 4 or 5. Without it the game begins with a new machine. */
  state?: NetworksState | SkillsState
  player?: Player
  /** Moves every visit of the calendar by so many hours. */
  shift?: number
  /** Seconds between two looks at the machine during a visit. */
  reaction?: number
  /** The game ends at this step, such as neuralNetwork.5, or on this day of the machine. */
  until: string; days: number
  /** One upgrade, design, project or skill that this player never takes. The Insights of a skill then stay unspent and the places below it stay open. `plan` leaves every project to be started by hand. */
  without?: string
  /** Skills to learn before going on as usual, and skills to take where a place offers two. */
  first?: string[]; prefer?: string[]
  /** Only jobs that pay this are started while one is on offer, or none at all. */
  jobs?: 'cycles' | 'labTime' | 'none'
  /** The Breakthrough to choose first, or none at all. */
  breakthrough?: string
}
/** What happened, in seconds of the machine. */
export interface NetworksJourney {
  state: NetworksState
  reached: Record<string, number>; steps: Record<string, number>; learned: Record<string, number>; breakthroughs: Record<string, number>
  /** Purchases of the player and of orders, and projects that started. */
  bought: Record<string, number[]>
  /** Every finished job, and those that the player started by hand. */
  tasks: { at: number; item: string }[]; byHand: number
}
type Owned = Record<string, number>
type Choice = { item: string; levels: string; price: bigint }
type Points = { raises: NetworkRaises; points: number }

const big = BigInt, NO_LIMIT = '9'.repeat(200), DAY = 86_400
const FIELD = { core: 'cores', memory: 'memory', supply: 'supplies', link: 'links' } as const
const SECONDS: NetworkRaises[] = ['awaySeconds', 'overclockSeconds'], OFF: NetworkRaises[] = ['partPrices', 'researchTime'], INTERVALS: NetworkRaises[] = ['orders', 'autoOverclock']
const compounded = (u: { bonus: number; compounds?: true }, levels: number, from = 0) => u.compounds ? (10_000 + from) * (1 + u.bonus / 10_000) ** levels - 10_000 : from + levels * u.bonus
/** A number of levels with seven digits, as an integer without exponent. */
const amount = (n: number) => n < 1e15 ? String(Math.max(1, Math.round(n))) : (zeros => `${Math.ceil(n / 10 ** zeros)}${'0'.repeat(zeros)}`)(Math.floor(Math.log10(n)) - 6)
const skillsOf = (c: NetworksCatalog) => c.tree.flatMap(b => b.places.flat())
/** The skills on the way to one, and itself. */
export function way(c: NetworksCatalog, item: string): string[] {
  const { places, after } = c.tree.find(b => b.places.some(p => p.some(s => s.item === item)))!, up = (i: number) => after ? after[i]! : i, found = [item]
  for (let i = up(places.findIndex(p => p.some(s => s.item === item))); i; i = up(i - 1)) found.unshift(places[i - 1]![0]!.item)
  return found
}
/** A save whose plan and running projects do without one project. */
function forgetting(s: NetworksState | undefined, without: string): NetworksState | undefined {
  if (!s) return s
  // Canonical JSON keeps its keys in order, so the copy changes in place.
  const copy = structuredClone(s), order = copy.plan?.order.filter(f => f !== without)
  copy.jobs = copy.jobs.filter(j => j.feature !== without)
  if (order?.length) copy.plan!.order = order; else delete copy.plan
  return copy
}
/** The catalog without one entry. The places after a skill that is gone hang from the place before it, and one that would only shorten its interval goes with it. */
function lacking(c: NetworksCatalog, without: string): { catalog: NetworksCatalog; left: NetworkSkill[] } {
  const catalog = structuredClone(c), intervals = (s?: NetworkSkill) => s?.effects.map(e => e.raises).filter(r => INTERVALS.includes(r)) ?? [], mine = skillsOf(c).find(s => s.item === without)
  catalog.upgrades = c.upgrades.filter(u => u.item !== without); catalog.designs = c.designs.filter(d => d.item !== without); catalog.research = c.research.filter(p => p.feature !== without)
  const left = !mine ? [] : skillsOf(c).filter(s => s === mine || way(c, s.item).includes(without) && intervals(s).some(r => intervals(mine).includes(r)))
  for (const b of catalog.tree) for (const { item } of left) {
    const i = b.places.findIndex(p => p.some(s => s.item === item)); if (i < 0) continue
    const after = b.after ?? b.places.map((_, k) => k), up = after[i]!
    b.places.splice(i, 1); b.after = after.filter((_, k) => k !== i).map(n => n === i + 1 ? up : n > i + 1 ? n - 1 : n)
  }
  if (left.some(s => s.item === c.planSkill)) delete catalog.planSkill
  return { catalog, left }
}

/** What the scripted player sees and wants. It only estimates. Prices are exact, or the engine would refuse them. */
class NetworksMind {
  readonly parts: NetworkPart[]
  constructor(readonly c: NetworksCatalog, readonly s: NetworksState, readonly player: Player) { this.parts = c.parts.filter(p => this.has(p.from)).map(p => p.item) }
  has(stage?: string) { return stage === undefined || this.s.unlocks.some(u => u.feature === stage) }
  get owned(): Owned {
    const { s } = this
    return { ...Object.fromEntries(Object.entries(FIELD).map(([part, field]) => [part, Number(s[field])])), ...Object.fromEntries([...s.upgrades.map(u => [u.item, u.level]), ...s.designs.map(d => [d.item, 1]), ...s.research.map(r => [r.feature, r.level])]) }
  }
  private grown({ grows }: NetworkEffect, bonus: number, own: Owned) {
    if (!grows) return bonus
    const count = (list: string[]) => 1 + list.reduce((sum, item) => sum + (own[item] ?? 0), 0), { c, s } = this
    const have = grows.with === 'research' ? count(c.research.map(p => p.feature)) : grows.with === 'designs' ? count(c.designs.map(d => d.item)) : grows.with === 'skills' ? s.skills.length : own[grows.with] ?? 0
    return Math.min(grows.most ?? Infinity, bonus * Math.floor(have / grows.every))
  }
  /** What learned skills and chosen Breakthroughs give. */
  taught(own: Owned): Points[] {
    const { c, s } = this
    return [...skillsOf(c).map(k => [k, s.skills.find(m => m.item === k.item)] as const), ...c.breakthroughs.map(b => [b, s.breakthroughs.find(m => m.item === b.item)] as const)]
      .flatMap(([{ effects }, mine]) => mine ? effects.map((e, i) => ({ raises: e.raises, points: this.grown(e, mine.bonuses[i]!, own) })) : [])
  }
  number(raises: NetworkRaises) { return this.taught({}).filter(t => t.raises === raises).reduce((sum, t) => sum + t.points, 0) }
  private factors(own: Owned) {
    const { c, s } = this, f = Object.fromEntries((['core', 'memory', 'supply', 'link', 'production', 'operations', 'cycles', 'away', 'overclock', 'overclockLength', 'partPrices', 'researchTime', 'levels', 'doublings', 'projects'] as const).map(r => [r, 1])) as Record<NetworkRaises, number>
    f.overclockSeconds = 0; f.awaySeconds = c.stages.filter(x => this.has(x.feature)).reduce((sum, x) => sum + (x.awaySeconds ?? 0), 0)
    const add = ({ raises, points }: Points, refined = 1) => {
      if (SECONDS.includes(raises)) f[raises] += points
      else if (raises in f) f[raises] *= OFF.includes(raises) ? 1 - points / 10_000 : 1 + points * refined / 10_000
    }
    this.taught(own).forEach(t => add(t))
    for (const d of c.designs) if (own[d.item]) d.effects.forEach((e, i) => add({ raises: e.raises, points: this.grown(e, s.designs.find(o => o.item === d.item)?.bonuses[i] ?? e.bonus, own) }))
    // A machine from an earlier catalog may have more than its levels would give now, and it keeps that.
    for (const u of c.upgrades) if (own[u.item]) { const has = s.upgrades.find(o => o.item === u.item); add({ raises: u.raises, points: compounded(u, own[u.item]! - (has?.level ?? 0), has?.bonus) }, f.levels) }
    for (const p of c.research) if (own[p.feature]) add({ raises: p.raises, points: own[p.feature]! * p.bonusBps }, f.projects)
    return f
  }
  /** Whether Overclock lasts longer than it does without any purchase. */
  lasting() { const f = this.factors(this.owned); return f.overclockSeconds > 0 || f.overclockLength > 1 }
  /** How good a machine is over a usual day, once for Operations and once for Cycles, both as logarithms. */
  private worth(own: Owned): [number, number] {
    const { c, player: { visits } } = this, f = this.factors(own), length = visits[0]![1], starts = 1 + Math.floor(length / c.boost.cooldown)
    const base = this.parts.reduce((sum, p) => sum + own[p]! * c.parts.find(x => x.item === p)!.rate * f[p] * (2 * f.doublings) ** c.milestones.filter(m => own[p]! >= Number(m)).length, 0) * f.production
    const absences = visits.map(([hour], i) => (i ? hour - visits[i - 1]![0] : 24 - visits.at(-1)![0] + hour) * 3600 - length), paid = absences.map(a => Math.min(a, c.awaySeconds + f.awaySeconds)), lasts = (c.boost.duration + f.overclockSeconds) * f.overclockLength
    const every = Math.min(...this.taught({}).filter(t => t.raises === 'autoOverclock').map(t => t.points)), hurried = (a: number) => Number.isFinite(every) ? Math.floor(a / every + 0.5) * Math.min(lasts, every) : 0
    const seconds = paid.reduce((sum, a) => sum + a, 0) * f.away + visits.length * length, boosted = visits.length * starts * lasts + paid.reduce((sum, a) => sum + hurried(a), 0) * f.away, extra = (factor: number) => Math.max(0, factor * f.overclock - 1) * boosted
    // What lowers prices helps later, so it counts for less than production itself.
    return [Math.log(base * f.operations * (seconds + extra(c.boost.opsFactor))), Math.log(base * f.cycles * (seconds + extra(c.boost.cyclesFactor))) - 0.6 * Math.log(f.partPrices) - 0.15 * Math.log(f.researchTime)]
  }
  /** The exact price of a purchase. */
  price(item: string, levels: string): bigint {
    const { c, s } = this, part = c.parts.find(p => p.item === item), upgrade = c.upgrades.find(u => u.item === item), level = big(s.priceLevel)
    if (upgrade) { const n = big(s.upgrades.find(u => u.item === item)?.level ?? 0); return big(upgrade.baseCost) * big(upgrade.growth) ** n / 10n ** n * level }
    if (!part) return big(c.designs.find(d => d.item === item)!.baseCost) * level
    const from = big(s[FIELD[part.item]]), to = from + big(levels), sum = (n: bigint) => (n - 1n) * n * (2n * n - 1n) / 6n
    const off = [
      ...c.upgrades.filter(u => u.raises === 'partPrices').flatMap(u => s.upgrades.filter(o => o.item === u.item).map(o => o.bonus)), ...c.research.filter(p => p.raises === 'partPrices').flatMap(p => s.research.filter(o => o.feature === p.feature).map(o => o.bonusBps)),
      ...c.designs.flatMap(d => s.designs.filter(o => o.item === d.item).flatMap(o => d.effects.flatMap((e, i) => e.raises === 'partPrices' ? [this.grown(e, o.bonuses[i]!, this.owned)] : []))), ...this.taught(this.owned).filter(t => t.raises === 'partPrices').map(t => t.points)
    ]
    const top = off.reduce((all, b) => all * big(10_000 - b), big(part.baseCost) * (sum(to) - sum(from)) * level), bottom = 10_000n ** big(off.length)
    return (top + bottom - 1n) / bottom
  }
  /** Whatever adds the most for its price, which the balance may not pay for yet: also the next doubling of a part, or a closed design with the parts it needs. */
  choice(): Choice | undefined {
    const { c, s } = this, own = this.owned, now = this.worth(own), level = Number(s.priceLevel), cheaper = this.factors(own).partPrices
    let best: { item: string; levels: number; each: number } | undefined
    const weigh = (item: string, levels: number, cost: number, more: Owned) => {
      const then = this.worth({ ...own, ...more }), gain = Math.max(then[0] - now[0], then[1] - now[1])
      if (gain > 0 && (!best || cost / gain < best.each)) best = { item, levels, each: cost / gain }
    }
    // Differences of cubes instead of exact sums: at these numbers a double cannot tell them apart.
    const squares = (n: number) => n < 1e5 ? (n - 1) * n * (2 * n - 1) / 6 : n ** 3 / 3, step = (n: number) => Math.max(1, Math.floor(n / 50))
    const cost = (part: NetworkPart, to: number) => Number(c.parts.find(p => p.item === part)!.baseCost) * (squares(to) - squares(own[part]!)) * level * cheaper
    for (const p of this.parts) {
      const n = own[p]!, next = c.milestones.map(Number).find(m => m > n)
      weigh(p, step(n), cost(p, n + step(n)), { [p]: n + step(n) })
      if (next !== undefined && next <= n * 1.6 + 12) weigh(p, Math.min(step(n), next - n), cost(p, next), { [p]: next })
    }
    for (const u of c.upgrades) { const n = own[u.item] ?? 0; if (this.has(u.from) && n < u.limit) weigh(u.item, 1, Number(u.baseCost) * (u.growth / 10) ** n * level, { [u.item]: n + 1 }) }
    for (const d of c.designs) {
      if (own[d.item] || !this.has(d.from)) continue
      const price = Number(d.baseCost) * level, missing = d.needs.filter(n => big(s[FIELD[n.item]]) < big(n.count)), first = missing[0]
      if (missing.some(n => !this.parts.includes(n.item) || Number(n.count) > own[n.item]! * 3 + 12)) continue
      if (first) weigh(first.item, Math.max(Math.min(step(own[first.item]!), Number(first.count) - own[first.item]!), own[first.item]! * 1e-9), price + missing.reduce((sum, n) => sum + cost(n.item, Number(n.count)), 0), { [d.item]: 1, ...Object.fromEntries(missing.map(n => [n.item, Number(n.count)])) })
      else weigh(d.item, 1, price, { [d.item]: 1 })
    }
    if (!best) return undefined
    const levels = best.item in FIELD ? amount(best.levels) : '1'
    return { item: best.item, levels, price: this.price(best.item, levels) }
  }
  /** Adds what was chosen to the copy of the state that this mind looks at. */
  take({ item, levels, price }: Choice) {
    const { c, s } = this, upgrade = c.upgrades.find(u => u.item === item), own = s.upgrades.find(u => u.item === item)
    s.cycles = String(big(s.cycles) - price)
    if (item in FIELD) { const field = FIELD[item as NetworkPart]; s[field] = String(big(s[field]) + big(levels)) }
    else if (own) { own.level++; own.bonus = compounded(upgrade!, 1, own.bonus) }
    else if (upgrade) s.upgrades.push({ item, level: 1, bonus: compounded(upgrade, 1) })
    else s.designs.push({ item, bonuses: c.designs.find(d => d.item === item)!.effects.map(e => e.bonus) })
  }
  studied(feature: string) { return (this.s.research.find(r => r.feature === feature)?.level ?? 0) + this.s.jobs.filter(j => j.feature === feature).length }
  /** The projects that can start now, in the order of the catalog. */
  projects() { return this.c.research.filter(p => this.has(p.from) && this.studied(p.feature) < p.limit) }
  studyPrice(p: NetworksCatalog['research'][number]) { return big(p.baseCost) * big(this.studied(p.feature) + 1) ** big(p.costPower) * big(this.s.priceLevel) }
  /** One kind of job of each length: the one done least often of those that do not run. */
  offers() {
    const { c, s } = this, done = (item: string) => s.tasks.finished.find(f => f.item === item)?.count ?? 0
    return !this.has(c.tasks.from) ? [] : c.tasks.lengths.flatMap(({ length, seconds }) => {
      const free = c.tasks.kinds.filter(k => k.length === length && !s.tasks.running.some(r => r.item === k.item)), least = free.reduce<(typeof free)[number] | undefined>((a, b) => a && done(a.item) <= done(b.item) ? a : b, undefined)
      return least ? [{ ...least, seconds }] : []
    }).sort((a, b) => a.seconds - b.seconds)
  }
}

/** Plays a rule 5 catalog through the engine with the scripted player of the economy design, under Checking the pace. */
// @spec ECO-PACE-014, ECO-PACE-015, ECO-PACE-016, ECO-PACE-017, ECO-PACE-018, ECO-PACE-019, ECO-PACE-020, ECO-PACE-021, ECO-PACE-022, ECO-PACE-023, ECO-PACE-024, ECO-PACE-025, ECO-PACE-026, ECO-PACE-027
export function playNetworks(setup: NetworksSetup): NetworksJourney {
  const { engine, catalog, shift = 0, reaction = 5, until, days, without, first = [], prefer = [], jobs, breakthrough } = setup, player = setup.player ?? players.regular
  const visits = player.visits.map(([hour, seconds]) => [hour + shift, seconds] as [number, number]), look = (s: NetworksState) => new NetworksMind(c, s, { ...player, visits })
  const log: Omit<NetworksJourney, 'state'> = { reached: {}, steps: {}, learned: {}, breakthroughs: {}, bought: {}, tasks: [], byHand: 0 }, whole = JSON.parse(new TextDecoder().decode(catalog)) as NetworksCatalog
  // Orders would buy what this player leaves out, and a skill opens the places below it. So a copy of the catalog lacks it.
  const { catalog: c, left } = without && without !== 'plan' ? lacking(whole, without) : { catalog: whole, left: [] }, published = c === whole ? new TextDecoder().decode(catalog) : JSON.stringify(c)
  const depth = Math.max(...whole.tree.map(b => b.places.length)), pick = (place: NetworkSkill[]) => place.find(s => prefer.includes(s.item)) ?? place[0]!, every = skillsOf(whole)
  const wanted = [...new Set([...first.map(item => every.find(s => s.item === item)!), ...Array.from({ length: depth }, (_, i) => whole.tree.flatMap(b => b.places[i] ? [pick(b.places[i])] : [])).flat()])]
  const noPlans = without === 'plan' || left.some(s => s.item === whole.planSkill), steps = new Map<string, string>(whole.stages.flatMap(s => [[`${s.feature}.1`, s.operations] as const, ...s.steps.map((x, i) => [`${s.feature}.${i + 2}`, x.operations] as const)]))
  let state = without ? forgetting(setup.state as NetworksState | undefined, without) : setup.state as NetworksState | undefined, count = 0, over = false
  const now = () => state?.tick ?? 0, event = (action: NetworksAction | { kind: 'wait' }, deltaSeconds = 0, activity: 'active' | 'away' = 'active'): NetworksEvent => ({ action, activity, deltaSeconds, eventId: `n${++count}` })
  function send(events: NetworksEvent[]) {
    const seconds = events.reduce((sum, e) => sum + e.deltaSeconds, 0), context = JSON.stringify({ eventAllowance: 1_000_000, initialTick: now(), mode: 'solo', targetTick: now() + seconds })
    // Canonical JSON with the published catalog as it is, so the engine reads the very bytes that players get.
    const sorted = events.map(({ action, ...rest }) => ({ action: Object.fromEntries(Object.entries(action).sort(([a], [b]) => a < b ? -1 : 1)), ...rest }))
    const answer = JSON.parse(new TextDecoder().decode(engine.evaluate(new TextEncoder().encode(`{"catalog":${published},"context":${context},"events":${JSON.stringify(sorted)}${state ? `,"state":${JSON.stringify(state)}` : ''}}`)))) as NetworksResult
    if (answer.result !== 'complete') throw new Error(`The engine did not accept the player's move: ${JSON.stringify(answer).slice(0, 300)}`)
    state = answer.state
    for (const e of answer.effects) {
      if (e.kind === 'step') log.steps[e.sourceId] = e.tick
      else if (e.kind === 'unlock') log.reached[e.targetId] = e.tick
      else if (e.kind === 'learned') log.learned[e.targetId] = e.tick
      else if (e.kind === 'breakthroughChosen') log.breakthroughs[e.targetId] = e.tick
      else if (e.kind === 'taskFinished') log.tasks.push({ at: e.tick, item: e.targetId })
      else if (e.kind === 'jobStarted' || e.sourceId.startsWith('auto.orders.')) (log.bought[e.targetId] ??= []).push(e.tick)
    }
    over ||= log.steps[until] !== undefined
  }
  /** Skills of the fixed order as soon as the Insights suffice, passing over a branch that is still closed. Insights of a skill that is left out are never spent. */
  function learn(s: NetworksState) {
    const known = s.skills.map(k => k.item), events: NetworksEvent[] = []
    let free = s.insights - s.skills.reduce((sum, k) => sum + k.cost, 0)
    for (const skill of wanted) {
      const branch = whole.tree.find(b => b.places.some(p => p.includes(skill)))!
      if (branch.places.find(p => p.includes(skill))!.some(k => known.includes(k.item)) || branch.from && big(s.operations) < big(steps.get(branch.from)!)) continue
      if (free < skill.cost) break
      free -= skill.cost
      if (left.some(k => k.item === skill.item)) continue
      events.push(event({ kind: 'learn', item: skill.item, quotedInsights: skill.cost })); known.push(skill.item)
    }
    return events
  }
  /** Everything the player decides at one look, before `absence` seconds without another. */
  function turn(absence: number): NetworksEvent[] {
    const skills = learn(state!), next = state!.challengesDone.length > state!.breakthroughs.length && breakthrough !== 'none' ? c.breakthroughs.filter(b => state!.challengesDone.includes(b.from) && !state!.breakthroughs.some(o => o.item === b.item)) : []
    if (next.length) skills.push(event({ kind: 'chooseBreakthrough', item: (next.find(b => b.item === breakthrough) ?? next[0]!).item }))
    if (skills.length) send(skills)
    if (jobs === 'none' && state!.tasks.auto && look(state!).number('autoTasks')) send([event({ kind: 'setAutoTasks', on: false })])
    // The longest job that ends before the next visit, or the shortest.
    if (jobs !== 'none') for (let free = 1 + look(state!).number('taskSlots') - state!.tasks.running.length; free > 0; free--) {
      const all = look(state!).offers(), fit = all.filter(k => k.seconds <= absence * 1.2), item = (fit.filter(k => k.pays === jobs).at(-1) ?? fit.at(-1) ?? all[0])?.item
      if (!item) break
      send([event({ kind: 'startTask', item })]); log.byHand++
    }
    const s = structuredClone(state!), events: NetworksEvent[] = [], start = look(s), planned = c.planSkill === undefined || s.skills.some(k => k.item === c.planSkill)
    if (noPlans || !planned && !s.plan) {
      for (let free = 1 + start.number('labs') - s.jobs.length; free > 0; free--) {
        const [p] = start.projects(), cost = p && start.studyPrice(p)
        if (!p || big(s.cycles) < cost!) break
        events.push(event({ kind: 'startResearch', item: p.feature, quotedCost: String(cost) })); s.cycles = String(big(s.cycles) - cost!); s.jobs.push({ startId: '', feature: p.feature, level: 0, dueTick: 0, paid: '0', bonusBps: 0 })
      }
    } else {
      // Plans with several projects open with a stage. Before it one project can repeat.
      const order = start.has(c.planFrom) ? c.research.map(p => p.feature) : start.projects().slice(0, 1).map(p => p.feature)
      if (order.length && order.join() !== s.plan?.order.join()) events.push(event({ kind: 'planOn', order, ceiling: NO_LIMIT }))
    }
    for (;;) {
      const next = start.choice()
      if (!next || big(s.cycles) < next.price) return events
      events.push(event({ kind: 'buy', item: next.item, levels: next.levels, quotedCost: String(next.price) }))
      start.take(next); (log.bought[next.item] ??= []).push(now())
    }
  }
  const end = days * DAY, wait = (seconds: number, activity: 'active' | 'away' = 'active') => event({ kind: 'wait' }, seconds, activity)
  function visit(seconds: number, absence: number) {
    for (const leave = Math.min(now() + seconds, end); now() < leave && !over;) {
      const events = turn(absence)
      if (now() >= state!.cooldownUntil) events.push(event({ kind: 'overclock' }))
      send([...events, wait(Math.min(reaction, leave - now()))])
    }
    if (over || now() >= end) return
    send([...turn(absence), wait(0)])
    // Once Overclock lasts longer it is worth staying a moment to start Overclock once more before leaving.
    const ready = Math.max(0, state!.cooldownUntil - now())
    if (look(state!).lasting() && ready <= 60 && now() + ready < end) send([...(ready ? [wait(ready)] : []), event({ kind: 'overclock' })])
  }
  const fresh = !state, calendar = Array.from({ length: days + 1 }, (_, day) => visits.map(([hour, seconds]) => ({ at: Math.round(day * DAY + hour * 3600), seconds }))).flat()
  send([wait(0)])
  if (fresh) visit(player.first, visits[0]![0] * 3600)
  for (const [i, { at, seconds }] of calendar.entries()) {
    if (at <= now() || over) continue
    send([wait(Math.min(at, end) - now(), 'away')])
    if (now() >= end || over) break
    visit(seconds, (calendar[i + 1]?.at ?? at + DAY / 2) - at - seconds)
  }
  return { ...log, state: state! }
}
