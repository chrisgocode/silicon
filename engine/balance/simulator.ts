import type { DesignsCatalog, DesignsResult, DesignsState, Engine, MachinesCatalog, MachinesResult, MachinesState, Part, Raises, Skill, SkillRaises, SkillsAction, SkillsCatalog, SkillsEvent, SkillsResult, SkillsState } from '../src/contract'

/** A first sitting in seconds, then visits on every day as [hour, seconds]. */
export interface Player { first: number; visits: [hour: number, seconds: number][] }
/** The players of the economy design, under Checking the pace. */
export const players = {
  light: { first: 600, visits: [8, 12.5, 18, 22].map(h => [h, 60]) },
  regular: { first: 1200, visits: [8, 10, 12.5, 15, 18, 20, 22].map(h => [h, 180]) },
  keen: { first: 3600, visits: [8, 9.5, 11, 12.5, 14, 15.5, 17, 18.5, 20, 21.5, 23].map(h => [h, 420]) }
} satisfies Record<string, Player>

/** The same player, who starts at this hour of the day instead of at midnight. */
export const startingAt = (p: Player, hour: number): Player => ({ first: p.first, visits: p.visits.map(([h, seconds]): [number, number] => [(h - hour + 24) % 24, seconds]).filter(([h]) => h * 3600 > p.first + 60).sort((a, b) => a[0] - b[0]) })

export interface Setup {
  engine: Engine
  /** The published catalog, byte for byte. */
  catalog: Uint8Array
  player: Player
  days: number
  /**
   * One choice this player never makes: the ID of an upgrade, design or project, `cooler`, or `plan`, which leaves every project to be started by hand.
   * Under rule 4 also the ID of a skill, whose Insights then stay unspent while the places below it stay open. A later skill that only shortens
   * the interval of this one is left out with it, because nothing would be left for it to speed up.
   */
  without?: string
  /** Rule 4: the branch that this player completes before going on as usual, the ID of a skill to prefer at a choice, and a later catalog that the machine moves to at a second of the game. */
  first?: string; prefer?: string; move?: { at: number; to: Uint8Array }
  /** Keeps the machine as it is after the first visit that ends at or after each of these seconds, and plays on after the last stage until the last day. */
  moments?: number[]
  /** Seconds between two looks at the machine during a visit. */
  reaction?: number
}
/** The second at which the machine reached each stage. A stage it did not reach is absent. */
export type Reached = Partial<Record<string, number>>

const big = BigInt, NO_LIMIT = '9'.repeat(60)
const FIELD = { core: 'cores', memory: 'memory', supply: 'supplies', cooler: 'coolers' } as const
/** What so many levels of an upgrade give, on top of the points that it has. */
const points = (u: { bonus: number; compounds?: true }, levels: number, from = 0) => u.compounds ? (10_000 + from) * (1 + u.bonus / 10_000) ** levels - 10_000 : from + levels * u.bonus
type Choice = { item: string; levels: number; price: bigint }

/** What the scripted player sees and wants. It only estimates. Prices are exact, or the engine would refuse them. */
abstract class Mind<C extends MachinesCatalog | DesignsCatalog, S extends MachinesState | DesignsState | SkillsState> {
  protected readonly parts: Part[]
  constructor(readonly c: C, readonly s: S, readonly without?: string) { this.parts = c.parts.filter(p => this.has(p.from)).map(p => p.item) }
  has(stage?: string) { return stage === undefined || this.s.unlocks.some(u => u.feature === stage) }
  studied(feature: string) { return this.s.research.find(r => r.feature === feature)?.level ?? 0 }
  /** Whatever adds the most for its price, which the balance may not pay for yet. */
  abstract choice(): Choice | undefined
  /** Whether Overclock lasts longer than it does without any purchase. */
  abstract lasting(): boolean
  /** Adds what was chosen to the copy of the state that this mind looks at. */
  take({ item, levels, price }: Choice) {
    const { s } = this, upgrade = this.c.upgrades.find(u => u.item === item), own = s.upgrades.find(u => u.item === item), field = item === 'core' ? 'cores' : item === 'memory' ? 'memory' : item === 'supply' ? 'supplies' : undefined
    s.cycles = String(big(s.cycles) - price)
    if (field) s[field] += levels
    else if (own) { own.level += levels; own.bonus = points(upgrade!, levels, own.bonus) }
    else if (upgrade) s.upgrades.push({ item, level: levels, bonus: points(upgrade, levels) })
    else if ('coolers' in s) s.coolers += levels
    else s.designs.push({ item, bonus: (this.c as DesignsCatalog).designs.find(d => d.item === item)!.bonus })
  }
  /** The next project of the catalog that this player wants. */
  project() { return this.c.research.find(p => p.feature !== this.without && this.has(p.from) && this.studied(p.feature) + this.running.filter(f => f === p.feature).length < p.limit) }
  /** The project of each slot that works. */
  get running(): string[] { return 'jobs' in this.s ? this.s.jobs.map(j => j.feature) : this.s.job ? [this.s.job.feature] : [] }
  /** How many projects can run at once. */
  get slots() { return 1 }
  /** Plans with several projects open with a stage. Before it one project can repeat. */
  plan(): string[] {
    const one = this.project()
    return this.has(this.c.planFrom) ? this.c.research.map(p => p.feature).filter(f => f !== this.without) : one ? [one.feature] : []
  }
  studyPrice(feature: string): bigint {
    const p = this.c.research.find(p => p.feature === feature)!
    return big(p.baseCost) * big(this.studied(feature) + this.running.filter(f => f === feature).length + 1) ** big(p.costPower) * big(this.s.priceLevel)
  }
}

/** The player of rule 2. */
class MachinesMind extends Mind<MachinesCatalog, MachinesState> {
  level(item: string): number { return item in FIELD ? this.s[FIELD[item as Part]] : this.s.upgrades.find(u => u.item === item)?.level ?? 0 }
  lasting() { return this.factor('overclock') > 1 }
  factor(raises: string) { return 1 + this.c.upgrades.filter(u => u.raises === raises).reduce((sum, u) => sum + (this.s.upgrades.find(o => o.item === u.item)?.bonus ?? 0), 0) / 10_000 }
  /** What one kind of part contributes. */
  contribution(part: Part) {
    const efficiency = part === 'supply' ? 1 + this.c.research.filter(p => p.raises === 'efficiency').reduce((sum, p) => sum + (this.s.research.find(r => r.feature === p.feature)?.bonusBps ?? 0), 0) / 10_000 : 1
    return this.level(part) * this.c.parts.find(p => p.item === part)!.rate * this.factor(part) * efficiency
  }
  price(item: string): bigint {
    const part = this.c.parts.find(p => p.item === item), upgrade = this.c.upgrades.find(u => u.item === item), n = this.level(item), level = big(this.s.priceLevel)
    if (part) return big(part.baseCost) * big(n) ** 2n * level
    return upgrade ? big(upgrade.baseCost) * big(n + 1) ** big(upgrade.costPower) * level : big(this.c.cooler.baseCost) * big(n + 1) ** 2n * level
  }
  /** The upgrades on sale that raise one thing. */
  private onSale(raises: string) { return this.c.upgrades.filter(u => u.raises === raises && u.item !== this.without && this.has(u.from) && this.level(u.item) < u.limit) }
  /** Whatever adds the most production for its price. */
  wish(): string {
    const { c } = this, total = this.parts.reduce((sum, p) => sum + this.contribution(p), 0), worth = (item: string, growth: number) => ({ item, each: Number(this.price(item)) / Math.log(1 + growth) })
    const options = [
      ...this.parts.map(p => worth(p, this.contribution(p) / this.level(p) / total)),
      ...this.parts.flatMap(p => this.onSale(p).map(u => worth(u.item, this.contribution(p) * u.bonus / 10_000 / this.factor(p) / total))),
      ...['operations', 'cycles'].flatMap(raises => this.onSale(raises).map(u => worth(u.item, u.bonus / 10_000 / this.factor(raises))))
    ]
    const best = options.reduce((a, b) => b.each < a.each ? b : a)
    let pick = best.item
    // Overclock pays for a typical absence. Its extra income is about 1.5 times normal for as long as it lasts.
    const paid = Math.min(9000, c.awaySeconds + this.s.coolers * c.cooler.seconds), seconds = (this.factor('overclock') - 1) * 10_000
    for (const u of this.onSale('overclock')) if (Number(this.price(u.item)) / Math.log((paid + 1.5 * (seconds + u.bonus)) / (paid + 1.5 * seconds)) < best.each) pick = u.item
    const cheapest = this.parts.map(p => this.price(p)).reduce((a, b) => b < a ? b : a)
    if (this.without !== 'cooler' && this.has(c.cooler.from) && this.s.coolers < c.cooler.limit && this.price('cooler') <= cheapest * 3n) pick = 'cooler'
    return pick
  }
  choice(): Choice { const item = this.wish(); return { item, levels: 1, price: this.price(item) } }
}

/** The bonuses of a rule 3 machine as plain factors. */
type Factors = Record<Raises | 'doublings' | 'projects', number>
/** What a rule 3 player owns, by ID. Projects are in it too. */
type Owned = Record<string, number>
/** The player of rule 3, who also saves for the next doubling of a part and for a design that is still closed. */
class DesignsMind<S extends DesignsState | SkillsState = DesignsState> extends Mind<DesignsCatalog, S> {
  constructor(c: DesignsCatalog, s: S, without?: string, private readonly player: Player = players.regular) { super(c, s, without) }
  /** The bonuses of learned skills. Rule 3 has none. */
  protected taught(_own: Owned): { raises: SkillRaises; points: number }[] { return [] }
  /** For how many seconds of an absence the machine keeps Overclock going by itself. */
  protected hurried(_absence: number, _length: number) { return 0 }
  private get owned(): Owned {
    const { s } = this
    return { core: s.cores, memory: s.memory, supply: s.supplies, ...Object.fromEntries([...s.upgrades.map(u => [u.item, u.level]), ...s.designs.map(d => [d.item, 1]), ...s.research.map(r => [r.feature, r.level])]) }
  }
  lasting() { const f = this.factors(this.owned); return f.overclockSeconds > 0 || f.overclockLength > 1 }
  private factors(own: Owned): Factors {
    const f: Factors = { core: 1, memory: 1, supply: 1, production: 1, operations: 1, cycles: 1, away: 1, awaySeconds: 0, overclock: 1, overclockSeconds: 0, overclockLength: 1, partPrices: 1, researchTime: 1, levels: 1, doublings: 1, projects: 1 }
    const finished = () => 1 + this.c.research.reduce((sum, p) => sum + (own[p.feature] ?? 0), 0)
    for (const d of this.c.designs) if (own[d.item]) f[d.raises] *= 1 + (d.raises === 'partPrices' || d.raises === 'researchTime' ? -1 : 1) * Math.min(d.grows?.most ?? Infinity, d.bonus * (d.grows ? Math.floor((d.grows.with === 'research' ? finished() : own[d.grows.with]!) / d.grows.every) : 1)) / 10_000
    const levels = (raises: Raises, points: number, refined: number) => {
      if (raises === 'awaySeconds' || raises === 'overclockSeconds') f[raises] += points
      else f[raises] *= raises === 'partPrices' || raises === 'researchTime' ? 1 - points / 10_000 : 1 + points * refined / 10_000
    }
    for (const { raises, points } of this.taught(own)) if (raises in f) levels(raises as Raises, points, 1)
    for (const u of this.c.upgrades) {
      // A machine from an earlier catalog may have more than its levels would give now, and it keeps that.
      const has = this.s.upgrades.find(o => o.item === u.item)
      if (own[u.item]) levels(u.raises, points(u, own[u.item]! - (has?.level ?? 0), has?.bonus), f.levels)
    }
    for (const p of this.c.research) if (own[p.feature]) levels(p.raises, own[p.feature]! * p.bonusBps, f.projects)
    return f
  }
  /** How good a machine is over a usual day, once for Operations and once for Cycles, both as logarithms. */
  private worth(own: Owned): [number, number] {
    const { c, player: { visits } } = this, f = this.factors(own), length = visits[0]![1], starts = 1 + Math.floor(length / c.boost.cooldown)
    const base = this.parts.reduce((sum, p) => sum + own[p]! * f[p] * (2 * f.doublings) ** c.milestones.filter(m => own[p]! >= m).length, 0) * f.production
    const absences = visits.map(([hour], i) => (i ? hour - visits[i - 1]![0] : 24 - visits.at(-1)![0] + hour) * 3600 - length)
    const paid = absences.map(a => Math.min(a, c.awaySeconds + f.awaySeconds)), lasts = (c.boost.duration + f.overclockSeconds) * f.overclockLength
    const seconds = paid.reduce((sum, a) => sum + a, 0) * f.away + visits.length * length
    const boosted = visits.length * starts * lasts + paid.reduce((sum, a) => sum + this.hurried(a, lasts), 0) * f.away, extra = (factor: number) => Math.max(0, factor * f.overclock - 1) * boosted
    // What lowers prices helps later, so it counts for less than production itself.
    return [Math.log(base * f.operations * (seconds + extra(c.boost.opsFactor))), Math.log(base * f.cycles * (seconds + extra(c.boost.cyclesFactor))) - 0.6 * Math.log(f.partPrices) - 0.15 * Math.log(f.researchTime)]
  }
  /** The exact price of a purchase. */
  price(item: string, levels: number): bigint {
    const { c, s } = this, part = c.parts.find(p => p.item === item), upgrade = c.upgrades.find(u => u.item === item), level = big(s.priceLevel)
    if (part) {
      const from = big(this.owned[item]!), to = from + big(levels), sum = (n: bigint) => (n - 1n) * n * (2n * n - 1n) / 6n
      const off = [...c.upgrades.filter(u => u.raises === 'partPrices').map(u => s.upgrades.find(o => o.item === u.item)?.bonus), ...c.designs.filter(d => d.raises === 'partPrices').map(d => s.designs.find(o => o.item === d.item)?.bonus), ...c.research.filter(p => p.raises === 'partPrices').map(p => s.research.find(o => o.feature === p.feature)?.bonusBps), ...this.taught(this.owned).filter(t => t.raises === 'partPrices').map(t => t.points)].filter(b => b !== undefined)
      const top = off.reduce((all, b) => all * big(10_000 - b), big(part.baseCost) * (sum(to) - sum(from)) * level), bottom = 10_000n ** big(off.length)
      return (top + bottom - 1n) / bottom
    }
    if (!upgrade) return big(c.designs.find(d => d.item === item)!.baseCost) * level
    const n = big(this.owned[item] ?? 0)
    return big(upgrade.baseCost) * big(upgrade.growth) ** n / 10n ** n * level
  }
  // @spec ECO-PACE-006
  choice(): Choice | undefined {
    const { c } = this, own = this.owned, now = this.worth(own), level = Number(this.s.priceLevel), cheaper = this.factors(own).partPrices
    let best: { item: string; levels: number; each: number } | undefined
    const weigh = (item: string, levels: number, cost: number, more: Owned) => {
      const then = this.worth({ ...own, ...more }), gain = Math.max(then[0] - now[0], then[1] - now[1])
      if (gain > 0 && (!best || cost / gain < best.each)) best = { item, levels, each: cost / gain }
    }
    const squares = (n: number) => (n - 1) * n * (2 * n - 1) / 6, step = (n: number) => Math.max(1, Math.floor(n / 50))
    const cost = (part: Part, to: number) => Number(c.parts.find(p => p.item === part)!.baseCost) * (squares(to) - squares(own[part]!)) * level * cheaper
    for (const p of this.parts) {
      const n = own[p]!, next = c.milestones.find(m => m > n)
      if (n + step(n) > c.parts.find(x => x.item === p)!.limit) continue
      weigh(p, step(n), cost(p, n + step(n)), { [p]: n + step(n) })
      if (next !== undefined && next <= n * 1.6 + 12) weigh(p, Math.min(step(n), next - n), cost(p, next), { [p]: next })
    }
    for (const u of c.upgrades) {
      const n = own[u.item] ?? 0
      if (u.item !== this.without && this.has(u.from) && n < u.limit) weigh(u.item, 1, Number(u.baseCost) * (u.growth / 10) ** n * level, { [u.item]: n + 1 })
    }
    for (const d of c.designs) {
      if (d.item === this.without || own[d.item] || !this.has(d.from)) continue
      const price = Number(d.baseCost) * level, missing = d.needs.filter(n => own[n.item]! < n.count)
      if (missing.some(n => !this.parts.includes(n.item) || n.count > own[n.item]! * 3 + 12)) continue
      const [first] = missing
      if (first) weigh(first.item, Math.min(step(own[first.item]!), first.count - own[first.item]!), price + missing.reduce((sum, n) => sum + cost(n.item, n.count), 0), { [d.item]: 1, ...Object.fromEntries(missing.map(n => [n.item, n.count])) })
      else weigh(d.item, 1, price, { [d.item]: 1 })
    }
    return best && { item: best.item, levels: best.levels, price: this.price(best.item, best.levels) }
  }
}

/** The player of rule 4, who learns the next skill of a fixed order as soon as the Insights suffice. */
class SkillsMind extends DesignsMind<SkillsState> {
  constructor(private readonly tree: SkillsCatalog, s: SkillsState, without?: string, player?: Player) { super(tree, s, without, player) }
  get slots() { return 1 + this.taught({}).filter(t => t.raises === 'labs').reduce((sum, t) => sum + t.points, 0) }
  protected taught(own: Owned) {
    const count = (list: { item?: string; feature?: string }[]) => 1 + list.reduce((sum, x) => sum + (own[x.item ?? x.feature!] ?? 0), 0)
    return this.tree.tree.flatMap(b => b.places.flat()).flatMap(({ item, effects }) => {
      const mine = this.s.skills.find(k => k.item === item)
      return mine ? effects.map(({ raises, grows }, i) => {
        const have = !grows ? 1 : grows.with === 'research' ? count(this.c.research) : grows.with === 'designs' ? count(this.c.designs) : grows.with === 'skills' ? this.s.skills.length : own[grows.with] ?? 0
        return { raises, points: Math.min(grows?.most ?? Infinity, mine.bonuses[i]! * Math.floor(have / (grows?.every ?? 1))) }
      }) : []
    })
  }
  protected hurried(absence: number, length: number) {
    const every = Math.min(...this.taught({}).filter(t => t.raises === 'autoOverclock').map(t => t.points))
    return Number.isFinite(every) ? Math.floor(absence / every + 0.5) * Math.min(length, every) : 0
  }
  /** Whether the balance pays for a single part, upgrade or design. */
  affords() {
    const { c, s } = this, own = (item: string) => s.upgrades.find(u => u.item === item)?.level ?? 0
    const sale = [...this.parts, ...c.upgrades.filter(u => this.has(u.from) && own(u.item) < u.limit).map(u => u.item), ...c.designs.filter(d => this.has(d.from) && !s.designs.some(o => o.item === d.item) && d.needs.every(n => s[FIELD_4[n.item]] >= n.count)).map(d => d.item)]
    return sale.some(item => this.price(item, 1) <= big(s.cycles))
  }
}
const FIELD_4 = { core: 'cores', memory: 'memory', supply: 'supplies' } as const
/** The order in which a player learns: one branch if it comes first, after the skill that opens research plans, then the lowest place of every branch, and one skill of each place. */
// @spec ECO-PACE-007
function path({ tree, planSkill }: SkillsCatalog, first?: string, prefer?: string): Skill[] {
  const pick = (place: Skill[]) => place.find(s => s.item === prefer) ?? place[0]!, depth = Math.max(...tree.map(b => b.places.length)), before = tree.filter(b => b.branch === first), after = tree.filter(b => b.branch !== first)
  const plans = first === undefined ? [] : tree.flatMap(b => b.places.flat()).filter(s => s.item === planSkill)
  return [...new Set([...plans, ...before.flatMap(b => b.places.map(pick)), ...Array.from({ length: depth }, (_, i) => after.flatMap(b => b.places[i] ? [pick(b.places[i])] : [])).flat()])]
}

/** What happened in a game: when each stage was reached, and the seconds at which each part, upgrade and design was bought. */
export interface Journey {
  reached: Reached
  /** What the machine ordered by itself counts too. */
  bought: Record<string, number[]>
  /** Rule 4: when each step was reached and each skill learned, and for every visit whether something was affordable on arrival. */
  steps: Record<string, number>; learned: Record<string, number>; visits: { at: number; affordable: boolean }[]
  /** The machine at each of the moments asked for. */
  states: AnyState[]
}
type AnyCatalog = MachinesCatalog | DesignsCatalog | SkillsCatalog
type AnyState = MachinesState | DesignsState | SkillsState
/** Plays a catalog through the engine with a scripted player who buys what adds the most for its price. Stops at the last stage. */
// @spec ECO-PACE-001, ECO-PACE-003, ECO-PACE-004, ECO-PACE-005, ECO-PACE-007, ECO-PACE-008, ECO-PACE-009, ECO-PACE-010, ECO-PACE-011, ECO-PACE-012, ECO-PACE-013
export function journey({ engine, catalog, player, days, without, first, prefer, move, moments, reaction = 5 }: Setup): Journey {
  const end = days * 86_400, bought: Journey['bought'] = {}, seen: Journey['steps'] = {}, learned: Journey['learned'] = {}, visits: Journey['visits'] = [], states: AnyState[] = []
  let published = '', c!: AnyCatalog, state: AnyState | undefined, count = 0, wanted: Skill[] = [], left: string[] = [], unspent = 0, noPlans = false
  function follow(bytes: Uint8Array) {
    published = new TextDecoder().decode(bytes); c = JSON.parse(published) as AnyCatalog
    if (!('tree' in c)) return
    const known = state && 'skills' in state ? state.skills.map(k => k.item) : []
    wanted = path(c, first, prefer).filter(k => !known.includes(k.item))
    if (without === undefined) return
    // Automatic orders would buy what this player leaves out, and a skill opens the place below it. So a copy of the catalog lacks it.
    c.upgrades = c.upgrades.filter(u => u.item !== without); c.designs = c.designs.filter(d => d.item !== without)
    const kinds = (s?: Skill) => s?.effects.map(e => e.raises).filter(r => r === 'orders' || r === 'autoOverclock') ?? [], at = wanted.findIndex(s => s.item === without)
    left = wanted.filter((s, i) => i === at || at >= 0 && i > at && kinds(s).some(r => kinds(wanted[at]).includes(r))).map(s => s.item)
    for (const b of c.tree) b.places = b.places.filter(place => !place.some(s => s.item === without || left.includes(s.item)))
    // Leaving out the skill that opens research plans leaves out the plans as well.
    if (without === c.planSkill) { delete c.planSkill; noPlans = true }
    published = JSON.stringify(c)
  }
  follow(catalog)
  const look = (s: AnyState) => 'coolers' in s ? new MachinesMind(c as MachinesCatalog, s, without) : 'jobs' in s ? new SkillsMind(c as SkillsCatalog, s, without, player) : new DesignsMind(c as DesignsCatalog, s, without, player)
  const now = () => state?.tick ?? 0
  const event = (action: SkillsAction | { kind: 'wait' }, deltaSeconds = 0, activity: 'active' | 'away' = 'active'): SkillsEvent => ({ action, activity, deltaSeconds, eventId: `s${++count}` })
  function send(events: SkillsEvent[]) {
    const seconds = events.reduce((sum, e) => sum + e.deltaSeconds, 0)
    // Canonical JSON with the published catalog as it is, so the engine reads the very bytes that players get.
    const context = JSON.stringify({ eventAllowance: 1_000_000, initialTick: now(), mode: 'solo', targetTick: now() + seconds })
    const sorted = events.map(({ action, ...rest }) => ({ action: Object.fromEntries(Object.entries(action).sort(([a], [b]) => a < b ? -1 : 1)), ...rest }))
    const input = `{"catalog":${published},"context":${context},"events":${JSON.stringify(sorted)}${state ? `,"state":${JSON.stringify(state)}` : ''}}`
    const answer = JSON.parse(new TextDecoder().decode(engine.evaluate(new TextEncoder().encode(input)))) as MachinesResult | DesignsResult | SkillsResult
    if (answer.result !== 'complete') throw new Error(`The engine did not accept the player's move: ${JSON.stringify(answer).slice(0, 300)}`)
    state = answer.state
    for (const e of answer.effects) {
      if (e.kind === 'step') seen[e.sourceId] = e.tick
      else if (e.kind === 'learned') learned[e.targetId] = e.tick
      else if (e.sourceId.startsWith('auto.orders.')) (bought[e.targetId] ??= []).push(e.tick)
    }
  }
  const over = () => now() >= end || !moments && state!.unlocks.some(u => u.feature === c.stages.at(-1)!.feature)
  /** Skills first, one after the other. Insights kept for a skill that is left out are never spent. */
  function learn(s: SkillsState) {
    const events: SkillsEvent[] = [], own = s.skills.reduce((sum, k) => sum + k.cost, 0)
    for (let spent = 0; wanted[0] && s.insights - own - unspent - spent >= wanted[0].cost;) {
      const { item, cost } = wanted.shift()!
      if (left.includes(item)) { unspent += cost; continue }
      events.push(event({ kind: 'learn', item, quotedInsights: cost })); spent += cost
    }
    return events
  }
  /** Research first, then everything the player can buy, decided on a copy and sent as one history. */
  function turn(): SkillsEvent[] {
    if ('jobs' in state!) { const skills = learn(state); if (skills.length) send(skills) }
    const s = structuredClone(state!), events: SkillsEvent[] = [], start = look(s)
    // Plans can need a skill. Until then this player starts every project by hand too.
    const byHand = without === 'plan' || noPlans || 'planSkill' in c && 'skills' in s && !s.plan && !s.skills.some(k => k.item === (c as SkillsCatalog).planSkill)
    if (byHand) {
      for (let free = start.slots - start.running.length; free > 0; free--) {
        const next = start.project(), cost = next && start.studyPrice(next.feature)
        if (!next || big(s.cycles) < cost!) break
        events.push(event({ kind: 'startResearch', item: next.feature, quotedCost: String(cost) })); s.cycles = String(big(s.cycles) - cost!)
        if ('jobs' in s) s.jobs.push({ startId: '', feature: next.feature, level: 0, dueTick: 0, paid: '0', bonusBps: 0 })
      }
    } else {
      const order = start.plan()
      if (order.length && order.join() !== s.plan?.order.join()) events.push(event({ kind: 'planOn', order, ceiling: NO_LIMIT }))
    }
    for (;;) {
      const mind = look(s), next = mind.choice()
      if (!next || big(s.cycles) < next.price) return events
      events.push(event({ kind: 'buy', item: next.item, levels: next.levels, quotedCost: String(next.price) }))
      mind.take(next); (bought[next.item] ??= []).push(now())
    }
  }
  const overclock = () => now() >= state!.cooldownUntil ? [event({ kind: 'overclock' })] : []
  const wait = (seconds: number, activity: 'active' | 'away' = 'active') => event({ kind: 'wait' }, seconds, activity)
  /** Lets time pass, and moves the machine to the later catalog on the way if its moment comes. */
  function pass(seconds: number, activity: 'active' | 'away') {
    if (move && now() + seconds >= move.at) {
      const { at, to } = move, before = Math.max(0, at - now())
      move = undefined
      send([wait(before, activity)]); follow(to); send([wait(0, activity)])
      seconds -= before
    }
    if (seconds > 0) send([wait(seconds, activity)])
  }
  function visit(seconds: number) {
    const mind = look(state!)
    if (mind instanceof SkillsMind) visits.push({ at: now(), affordable: mind.affords() })
    for (let left = Math.min(seconds, end - now()); left > 0 && !over(); left -= reaction) {
      const events = [...turn(), ...overclock()]
      if (move && now() + reaction >= move.at) { if (events.length) send(events); pass(Math.min(reaction, left), 'active') } else send([...events, wait(Math.min(reaction, left))])
    }
    if (over()) return
    send([...turn(), wait(0)])
    // Once Overclock lasts longer it is worth staying a moment to start Overclock once more before leaving.
    const ready = state!.cooldownUntil - now()
    if (look(state!).lasting() && ready <= 60 && now() + ready < end) send([...(ready > 0 ? [wait(ready)] : []), event({ kind: 'overclock' })])
  }
  send([wait(0)])
  visit(player.first)
  for (let day = 0; day < days; day++) for (const [hour, seconds] of player.visits) {
    const at = day * 86_400 + hour * 3600
    if (at <= now() || over()) continue
    pass(at - now(), 'away')
    visit(seconds)
    while (moments && states.length < moments.length && now() >= moments[states.length]!) states.push(structuredClone(state!))
  }
  return { reached: Object.fromEntries(state!.unlocks.map(u => [u.feature, u.tick])), bought, steps: seen, learned, visits, states }
}
/** The second at which a game reached each stage. */
export const simulate = (setup: Setup): Reached => journey(setup).reached
/** What the scripted player buys or saves for next on a rule 3 machine. */
export const wish = (catalog: DesignsCatalog, state: DesignsState) => new DesignsMind(catalog, state).choice()?.item
