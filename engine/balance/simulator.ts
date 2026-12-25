import type { DesignsCatalog, DesignsResult, DesignsState, Engine, MachinesAction, MachinesCatalog, MachinesEvent, MachinesResult, MachinesState, Part, Raises } from '../src/contract'

/** A first sitting in seconds, then visits on every day as [hour, seconds]. */
export interface Player { first: number; visits: [hour: number, seconds: number][] }
/** The players of the economy design, under Checking the pace. */
export const players = {
  light: { first: 600, visits: [8, 12.5, 18, 22].map(h => [h, 60]) },
  regular: { first: 1200, visits: [8, 10, 12.5, 15, 18, 20, 22].map(h => [h, 180]) },
  keen: { first: 3600, visits: [8, 9.5, 11, 12.5, 14, 15.5, 17, 18.5, 20, 21.5, 23].map(h => [h, 420]) }
} satisfies Record<string, Player>

export interface Setup {
  engine: Engine
  /** The published catalog, byte for byte. */
  catalog: Uint8Array
  player: Player
  days: number
  /** One choice this player never makes: the ID of an upgrade or project, `cooler`, or `plan`, which leaves every project to be started by hand. */
  without?: string
  /** Rule 4: the branch that this player completes before going on as usual, the ID of a skill to prefer at a choice, and a later catalog that the machine moves to at a second of the game. */
  first?: string; prefer?: string; move?: { at: number; to: Uint8Array }
}
/** The second at which the machine reached each stage. A stage it did not reach is absent. */
export type Reached = Partial<Record<string, number>>

const big = BigInt, REACTION = 5, NO_LIMIT = '9'.repeat(60)
const FIELD = { core: 'cores', memory: 'memory', supply: 'supplies', cooler: 'coolers' } as const
type Choice = { item: string; levels: number; price: bigint }

/** What the scripted player sees and wants. It only estimates. Prices are exact, or the engine would refuse them. */
abstract class Mind<C extends MachinesCatalog | DesignsCatalog, S extends MachinesState | DesignsState> {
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
    else if (own) { own.level += levels; own.bonus += levels * upgrade!.bonus }
    else if (upgrade) s.upgrades.push({ item, level: levels, bonus: levels * upgrade.bonus })
    else if ('coolers' in s) s.coolers += levels
    else s.designs.push({ item, bonus: (this.c as DesignsCatalog).designs.find(d => d.item === item)!.bonus })
  }
  /** The next project of the catalog that this player wants. */
  project() { return this.c.research.find(p => p.feature !== this.without && this.has(p.from) && this.studied(p.feature) + (this.s.job?.feature === p.feature ? 1 : 0) < p.limit) }
  /** Plans with several projects open with a stage. Before it one project can repeat. */
  plan(): string[] {
    const one = this.project()
    return this.has(this.c.planFrom) ? this.c.research.map(p => p.feature).filter(f => f !== this.without) : one ? [one.feature] : []
  }
  studyPrice(feature: string): bigint {
    const p = this.c.research.find(p => p.feature === feature)!
    return big(p.baseCost) * big(this.studied(feature) + 1) ** big(p.costPower) * big(this.s.priceLevel)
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
type Factors = Record<Raises, number>
/** What a rule 3 player owns, by ID. Projects are in it too. */
type Owned = Record<string, number>
/** The player of rule 3, who also saves for the next doubling of a part and for a design that is still closed. */
class DesignsMind extends Mind<DesignsCatalog, DesignsState> {
  constructor(c: DesignsCatalog, s: DesignsState, without?: string, private readonly player: Player = players.regular) { super(c, s, without) }
  private get owned(): Owned {
    const { s } = this
    return { core: s.cores, memory: s.memory, supply: s.supplies, ...Object.fromEntries([...s.upgrades.map(u => [u.item, u.level]), ...s.designs.map(d => [d.item, 1]), ...s.research.map(r => [r.feature, r.level])]) }
  }
  lasting() { const f = this.factors(this.owned); return f.overclockSeconds > 0 || f.overclockLength > 1 }
  private factors(own: Owned): Factors {
    const f: Factors = { core: 1, memory: 1, supply: 1, production: 1, operations: 1, cycles: 1, away: 1, awaySeconds: 0, overclock: 1, overclockSeconds: 0, overclockLength: 1, partPrices: 1, researchTime: 1, levels: 1 }
    const finished = () => 1 + this.c.research.reduce((sum, p) => sum + (own[p.feature] ?? 0), 0)
    for (const d of this.c.designs) if (own[d.item]) f[d.raises] *= 1 + (d.raises === 'partPrices' || d.raises === 'researchTime' ? -1 : 1) * Math.min(d.grows?.most ?? Infinity, d.bonus * (d.grows ? Math.floor((d.grows.with === 'research' ? finished() : own[d.grows.with]!) / d.grows.every) : 1)) / 10_000
    const levels = (raises: Raises, points: number, refined: number) => {
      if (raises === 'awaySeconds' || raises === 'overclockSeconds') f[raises] += points
      else f[raises] *= raises === 'partPrices' || raises === 'researchTime' ? 1 - points / 10_000 : 1 + points * refined / 10_000
    }
    for (const u of this.c.upgrades) if (own[u.item]) levels(u.raises, own[u.item]! * u.bonus, f.levels)
    for (const p of this.c.research) if (own[p.feature]) levels(p.raises, own[p.feature]! * p.bonusBps, 1)
    return f
  }
  /** How good a machine is over a usual day, once for Operations and once for Cycles, both as logarithms. */
  private worth(own: Owned): [number, number] {
    const { c, player: { visits } } = this, f = this.factors(own), length = visits[0]![1], starts = 1 + Math.floor(length / c.boost.cooldown)
    const base = this.parts.reduce((sum, p) => sum + own[p]! * f[p] * 2 ** c.milestones.filter(m => own[p]! >= m).length, 0) * f.production
    const absences = visits.map(([hour], i) => (i ? hour - visits[i - 1]![0] : 24 - visits.at(-1)![0] + hour) * 3600 - length)
    const seconds = absences.reduce((sum, a) => sum + Math.min(a, c.awaySeconds + f.awaySeconds), 0) * f.away + visits.length * length
    const boosted = visits.length * starts * (c.boost.duration + f.overclockSeconds) * f.overclockLength, extra = (factor: number) => Math.max(0, factor * f.overclock - 1) * boosted
    // What lowers prices helps later, so it counts for less than production itself.
    return [Math.log(base * f.operations * (seconds + extra(c.boost.opsFactor))), Math.log(base * f.cycles * (seconds + extra(c.boost.cyclesFactor))) - 0.6 * Math.log(f.partPrices) - 0.15 * Math.log(f.researchTime)]
  }
  /** The exact price of a purchase. */
  price(item: string, levels: number): bigint {
    const { c, s } = this, part = c.parts.find(p => p.item === item), upgrade = c.upgrades.find(u => u.item === item), level = big(s.priceLevel)
    if (part) {
      const from = big(this.owned[item]!), to = from + big(levels), sum = (n: bigint) => (n - 1n) * n * (2n * n - 1n) / 6n
      const off = [...c.upgrades.filter(u => u.raises === 'partPrices').map(u => s.upgrades.find(o => o.item === u.item)?.bonus), ...c.designs.filter(d => d.raises === 'partPrices').map(d => s.designs.find(o => o.item === d.item)?.bonus), ...c.research.filter(p => p.raises === 'partPrices').map(p => s.research.find(o => o.feature === p.feature)?.bonusBps)].filter(b => b !== undefined)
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

/** What happened in a game: when each stage was reached, and the seconds at which each part, upgrade and design was bought. */
export interface Journey {
  reached: Reached
  /** What the machine ordered by itself counts too. */
  bought: Record<string, number[]>
  /** Rule 4: when each step was reached and each skill learned, and for every visit whether something was affordable on arrival. */
  steps: Record<string, number>; learned: Record<string, number>; visits: { at: number; affordable: boolean }[]
}
/** Plays a catalog through the engine with a scripted player who buys what adds the most for its price. Stops at the last stage. */
// @spec ECO-PACE-001, ECO-PACE-003, ECO-PACE-004, ECO-PACE-005
export function journey({ engine, catalog, player, days, without }: Setup): Journey {
  const published = new TextDecoder().decode(catalog), c = JSON.parse(published) as MachinesCatalog | DesignsCatalog, end = days * 86_400, bought: Journey['bought'] = {}
  let state: MachinesState | DesignsState | undefined, count = 0
  const look = (s: MachinesState | DesignsState) => 'coolers' in s ? new MachinesMind(c as MachinesCatalog, s, without) : new DesignsMind(c as DesignsCatalog, s, without, player)
  const now = () => state?.tick ?? 0
  const event = (action: MachinesAction | { kind: 'wait' }, deltaSeconds = 0, activity: 'active' | 'away' = 'active'): MachinesEvent => ({ action, activity, deltaSeconds, eventId: `s${++count}` })
  function send(events: MachinesEvent[]) {
    const seconds = events.reduce((sum, e) => sum + e.deltaSeconds, 0)
    // Canonical JSON with the published catalog as it is, so the engine reads the very bytes that players get.
    const context = JSON.stringify({ eventAllowance: 1_000_000, initialTick: now(), mode: 'solo', targetTick: now() + seconds })
    const sorted = events.map(({ action, ...rest }) => ({ action: Object.fromEntries(Object.entries(action).sort(([a], [b]) => a < b ? -1 : 1)), ...rest }))
    const input = `{"catalog":${published},"context":${context},"events":${JSON.stringify(sorted)}${state ? `,"state":${JSON.stringify(state)}` : ''}}`
    const answer = JSON.parse(new TextDecoder().decode(engine.evaluate(new TextEncoder().encode(input)))) as MachinesResult | DesignsResult
    if (answer.result !== 'complete') throw new Error(`The engine did not accept the player's move: ${JSON.stringify(answer).slice(0, 300)}`)
    state = answer.state
  }
  const over = () => now() >= end || state!.unlocks.some(u => u.feature === c.stages.at(-1)!.feature)
  /** Research first, then everything the player can buy, decided on a copy and sent as one history. */
  function turn(): MachinesEvent[] {
    const s = structuredClone(state!), events: MachinesEvent[] = [], start = look(s)
    if (without === 'plan') {
      const next = s.job ? undefined : start.project(), cost = next && start.studyPrice(next.feature)
      if (next && big(s.cycles) >= cost!) { events.push(event({ kind: 'startResearch', item: next.feature, quotedCost: String(cost) })); s.cycles = String(big(s.cycles) - cost!) }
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
  function visit(seconds: number) {
    for (let left = Math.min(seconds, end - now()); left > 0 && !over(); left -= REACTION) send([...turn(), ...overclock(), wait(Math.min(REACTION, left))])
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
    send([wait(at - now(), 'away')])
    visit(seconds)
  }
  return { reached: Object.fromEntries(state!.unlocks.map(u => [u.feature, u.tick])), bought, steps: {}, learned: {}, visits: [] }
}
/** The second at which a game reached each stage. */
export const simulate = (setup: Setup): Reached => journey(setup).reached
/** What the scripted player buys or saves for next on a rule 3 machine. */
export const wish = (catalog: DesignsCatalog, state: DesignsState) => new DesignsMind(catalog, state).choice()?.item
