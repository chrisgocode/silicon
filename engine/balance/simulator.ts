import type { DesignsCatalog, DesignsState, Engine, MachinesAction, MachinesCatalog, MachinesEvent, MachinesResult, MachinesState, Part } from '../src/contract'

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
}
/** The second at which the machine reached each stage. A stage it did not reach is absent. */
export type Reached = Partial<Record<string, number>>

const big = BigInt, REACTION = 5, NO_LIMIT = '9'.repeat(60)
const FIELD = { core: 'cores', memory: 'memory', supply: 'supplies', cooler: 'coolers' } as const
type Catalog = MachinesCatalog
type State = MachinesState

/** What the scripted player sees and wants. It only estimates. Prices are exact, or the engine would refuse them. */
class Mind {
  private readonly parts: Part[]
  constructor(readonly c: Catalog, readonly s: State, readonly without?: string) { this.parts = c.parts.filter(p => this.has(p.from)).map(p => p.item) }
  has(stage?: string) { return stage === undefined || this.s.unlocks.some(u => u.feature === stage) }
  level(item: string): number { return item in FIELD ? this.s[FIELD[item as Part]] : this.s.upgrades.find(u => u.item === item)?.level ?? 0 }
  studied(feature: string) { return this.s.research.find(r => r.feature === feature)?.level ?? 0 }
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

/** Plays a catalog through the engine with a scripted player who buys what adds the most for its price. Stops at the last stage. */
// @spec ECO-PACE-001
export function simulate({ engine, catalog, player, days, without }: Setup): Reached {
  const published = new TextDecoder().decode(catalog), c = JSON.parse(published) as Catalog, end = days * 86_400
  let state: State | undefined, count = 0
  const now = () => state?.tick ?? 0
  const event = (action: MachinesAction | { kind: 'wait' }, deltaSeconds = 0, activity: 'active' | 'away' = 'active'): MachinesEvent => ({ action, activity, deltaSeconds, eventId: `s${++count}` })
  function send(events: MachinesEvent[]) {
    const seconds = events.reduce((sum, e) => sum + e.deltaSeconds, 0)
    // Canonical JSON with the published catalog as it is, so the engine reads the very bytes that players get.
    const context = JSON.stringify({ eventAllowance: 1_000_000, initialTick: now(), mode: 'solo', targetTick: now() + seconds })
    const sorted = events.map(({ action, ...rest }) => ({ action: Object.fromEntries(Object.entries(action).sort(([a], [b]) => a < b ? -1 : 1)), ...rest }))
    const input = `{"catalog":${published},"context":${context},"events":${JSON.stringify(sorted)}${state ? `,"state":${JSON.stringify(state)}` : ''}}`
    const answer = JSON.parse(new TextDecoder().decode(engine.evaluate(new TextEncoder().encode(input)))) as MachinesResult
    if (answer.result !== 'complete') throw new Error(`The engine did not accept the player's move: ${JSON.stringify(answer).slice(0, 300)}`)
    state = answer.state
  }
  const over = () => now() >= end || state!.unlocks.some(u => u.feature === c.stages.at(-1)!.feature)
  /** Research first, then everything the player can buy, decided on a copy and sent as one history. */
  function turn(): MachinesEvent[] {
    const s = structuredClone(state!), events: MachinesEvent[] = [], start = new Mind(c, s, without)
    const pay = (cost: bigint) => { s.cycles = String(big(s.cycles) - cost); return String(cost) }
    if (without === 'plan') {
      const next = s.job ? undefined : start.project()
      if (next && big(s.cycles) >= start.studyPrice(next.feature)) events.push(event({ kind: 'startResearch', item: next.feature, quotedCost: pay(start.studyPrice(next.feature)) }))
    } else {
      const order = start.plan()
      if (order.length && order.join() !== s.plan?.order.join()) events.push(event({ kind: 'planOn', order, ceiling: NO_LIMIT }))
    }
    for (;;) {
      const mind = new Mind(c, s, without), item = mind.wish(), cost = mind.price(item)
      if (big(s.cycles) < cost) return events
      events.push(event({ kind: 'buy', item, levels: 1, quotedCost: pay(cost) }))
      const bonus = c.upgrades.find(u => u.item === item)?.bonus, own = s.upgrades.find(u => u.item === item)
      if (bonus === undefined) s[FIELD[item as Part | 'cooler']]++
      else if (own) { own.level++; own.bonus += bonus } else s.upgrades.push({ item, level: 1, bonus })
    }
  }
  const overclock = () => now() >= state!.cooldownUntil ? [event({ kind: 'overclock' })] : []
  const wait = (seconds: number, activity: 'active' | 'away' = 'active') => event({ kind: 'wait' }, seconds, activity)
  function visit(seconds: number) {
    for (let left = Math.min(seconds, end - now()); left > 0 && !over(); left -= REACTION) send([...turn(), ...overclock(), wait(Math.min(REACTION, left))])
    if (over()) return
    send([...turn(), wait(0)])
    // With capacitors it is worth staying a moment to start Overclock once more before leaving.
    const ready = state!.cooldownUntil - now()
    if (new Mind(c, state!).factor('overclock') > 1 && ready <= 60 && now() + ready < end) send([...(ready > 0 ? [wait(ready)] : []), event({ kind: 'overclock' })])
  }
  send([wait(0)])
  visit(player.first)
  for (let day = 0; day < days; day++) for (const [hour, seconds] of player.visits) {
    const at = day * 86_400 + hour * 3600
    if (at <= now() || over()) continue
    send([wait(at - now(), 'away')])
    visit(seconds)
  }
  return Object.fromEntries(state!.unlocks.map(u => [u.feature, u.tick]))
}

/** What happened in a game: when each stage was reached, and the seconds at which each part, upgrade and design was bought. */
export interface Journey { reached: Reached; bought: Record<string, number[]> }
/** Plays a catalog of any rule version and also keeps what was bought. */
export function journey(_setup: Setup): Journey { throw new Error('The balance simulator does not play rule 3 yet') }
/** What the scripted player buys or saves for next on a rule 3 machine. */
export function wish(_catalog: DesignsCatalog, _state: DesignsState): string { throw new Error('The balance simulator does not play rule 3 yet') }
