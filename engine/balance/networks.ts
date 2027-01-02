import type { Engine, NetworkEffect, NetworksEffect, NetworkPart, NetworkRaises, NetworkSkill, NetworksAction, NetworksCatalog, NetworksEvent, NetworksResult, NetworksState, SkillsState } from '../src/contract'
import { players, type Player } from './simulator'

/** What makes one game of the scripted player of rule 5 different from that of the regular player. */
export interface NetworksSetup {
  engine: Engine
  /** The published catalog, byte for byte. */
  catalog: Uint8Array
  /** The machine to go on with, of rule 4 or later. Without it the game begins with a new machine. */
  state?: NetworksState | SkillsState
  player?: Player
  /** Moves every visit of the calendar by so many hours. */
  shift?: number
  /** Seconds between two looks at the machine during a visit. */
  reaction?: number
  /** The game ends at this step, such as neuralNetwork.5, with this full star, such as star.3, or on this day of the machine. */
  until: string; days: number
  /** One upgrade, design, project or skill that this player never takes. The Insights of a skill then stay unspent and the places below it stay open. `plan` leaves every project to be started by hand. */
  without?: string
  /** Skills to learn before going on as usual, and skills to take where a place offers two. */
  first?: string[]; prefer?: string[]
  /** Only jobs that pay this are started while one is on offer, or none at all. */
  jobs?: 'cycles' | 'labTime' | 'none'
  /** The Breakthrough to choose first, or none at all. */
  breakthrough?: string
  /** The same for the Breakthrough of the second Challenge. */
  second?: string
  /** Rule 7: the companion whose jobs this player prefers, whether jobs teach anything, and whether any companion arrives. */
  favorite?: string; lessons?: false; companions?: false
  /** The Breakthrough of the third Challenge, or none at all. */
  third?: string
  /** Rule 8: who leads the places in the order in which they open, before the others in the order of the catalog, and whether leading gives anything. */
  leaders?: string[]; leads?: false
  /** The Breakthrough of the fourth Challenge, or none at all. */
  fourth?: string
  /** Rule 9: whether any universe begins, whether laws give anything, and the laws to choose as hearts, one after the other and then again. Without them the laws take turns. `none` leaves every heart open. */
  universes?: false; gifts?: false; hearts?: string[] | 'none'
  /** Rule 10: skills that this player never learns. Their Insights stay unspent. And the crowns that this player raises, or none. */
  skip?: string[]; crowns?: string[] | 'none'
  /** Perks go before every skill, or none is ever bought. Otherwise a perk is bought while it costs little beside the next skill or crown. */
  perks?: 'first' | 'none'
  /** Rule 11: this player never starts Daily. Otherwise prizes are opened at the next look, and no goal is ever swapped. */
  daily?: 'none'
  /** The day of the machine, counted from zero, on which its first week begins. */
  monday?: number
  /** `best` looks for the best value. `cheapest` always buys the cheapest thing on sale, `even` one of each in turn. */
  style?: 'best' | 'cheapest' | 'even'
}
/** What happened, in seconds of the machine. */
export interface NetworksJourney {
  state: NetworksState
  reached: Record<string, number>; steps: Record<string, number>; learned: Record<string, number>; breakthroughs: Record<string, number>
  companions: Record<string, number>; pairs: Record<string, number>
  /** Rule 8: when each place opened, and the second of every climb in it. */
  outposts: Record<string, number>; climbs: Record<string, number[]>
  /** Rule 9: every universe in the order in which they began, when each star was full, and the hearts in their order. */
  universes: { number: number; laws: string[]; begun: number; done?: number }[]; stars: Record<string, number>; hearts: string[]
  /** Rule 10: every level of a crown in the order in which they were learned. */
  crowns: string[]
  /** Every level of a perk, with what it cost. */
  perks: { at: number; item: string; cost: number }[]
  /** Rule 11: every finished goal with its number in the week, and every prize that was paid. */
  goals: { at: number; item: string; number: number }[]; prizes: { at: number; number: number; insights?: number }[]
  /** Rule 12: every level of a season with its material, and every season that ended with the level it reached. */
  levels: { at: number; item: string; level: number }[]; seasons: { at: number; item: string; level: number }[]
  /** Purchases of the player and of orders, and projects that started. */
  bought: Record<string, number[]>
  /** Every finished job, and those that the player started by hand. */
  tasks: { at: number; item: string }[]; byHand: number
}
type Owned = Record<string, number>
type Choice = { item: string; levels: string; price: bigint }
/** One bonus: what it raises, how it adds up, and what it depends on. */
type Entry = { k: number; mode: number; refined: number; item: string | undefined; on: boolean; value: (o: Owned) => number; deps: string[]; points: number }
type Points = { raises: NetworkRaises; points: number }

const big = BigInt, DAY = 86_400
const FIELD = { core: 'cores', memory: 'memory', supply: 'supplies', link: 'links' } as const
const SECONDS: NetworkRaises[] = ['awaySeconds', 'overclockSeconds'], OFF: NetworkRaises[] = ['partPrices', 'researchTime'], INTERVALS: NetworkRaises[] = ['orders', 'autoOverclock']
const compounded = (u: { bonus: number; compounds?: true }, levels: number, from = 0) => u.compounds ? (10_000 + from) * (1 + u.bonus / 10_000) ** levels - 10_000 : from + levels * u.bonus
/** A number of levels with seven digits, as an integer without exponent. */
const amount = (n: number, more = 0) => n < 1e15 && !more ? String(Math.max(1, Math.round(n))) : (zeros => `${Math.ceil(n / 10 ** zeros)}${'0'.repeat(zeros + more)}`)(Math.floor(Math.log10(n)) - 6)
/** An amount without so many of its zeros, as a double. Beyond 10^90 parts no double could hold their price. */
const shrunk = (n: string, zeros: number) => zeros ? Number(`${n.slice(0, 17)}e${n.length - Math.min(17, n.length) - zeros}`) : Number(n)
/** The skills of the tree, then the perks beside it. */
const skillsOf = (c: NetworksCatalog) => [...c.tree.flatMap(b => b.places.flat()), ...c.perks?.kinds ?? []]
/** What the next level of a crown costs, in whole tens, and that of a perk in whole Insights. */
export const crownPrice = ({ cost, levelBps }: NetworkSkill, level: number, unit = 10n) => Number(big(cost) * big(levelBps!) ** big(level) / 10_000n ** big(level) / unit * unit)
/** The places that a place needs, counted from zero. Until rule 9 it is one at most. */
const needed = ({ needs, after }: NetworksCatalog['tree'][number], place: number) => needs ? needs[place]!.map(n => n - 1) : (up => up ? [up - 1] : [])(after ? after[place]! : place)
/** The skills on the way to one, and itself. */
export function way(c: NetworksCatalog, item: string): string[] {
  const branch = c.tree.find(b => b.places.some(p => p.some(s => s.item === item)))
  if (!branch) return [item]
  if (branch.needs) {
    const places = new Set<number>(), visit = (i: number) => { needed(branch, i).forEach(visit); places.add(i) }, own = branch.places.findIndex(p => p.some(s => s.item === item))
    visit(own); return [...places].map(i => i === own ? item : branch.places[i]![0]!.item)
  }
  const { places, after } = branch, up = (i: number) => after ? after[i]! : i, found = [item]
  for (let i = up(places.findIndex(p => p.some(s => s.item === item))); i; i = up(i - 1)) found.unshift(places[i - 1]![0]!.item)
  return found
}
/** A save whose plan and running projects do without one project, or without a companion that came in the last seconds before it. */
function forgetting(s: NetworksState | undefined, without: string): NetworksState | undefined {
  if (!s) return s
  // Canonical JSON keeps its keys in order, so the copy changes in place.
  const copy = structuredClone(s), order = copy.plan?.order.filter(f => f !== without)
  copy.jobs = copy.jobs.filter(j => j.feature !== without)
  if (order?.length) copy.plan!.order = order; else delete copy.plan
  if (copy.companions?.some(m => m.item === without)) {
    copy.companions = copy.companions.filter(m => m.item !== without)
    // Whoever is asked for lessons without a name gives them to somebody else.
    for (const t of [...copy.tasks.running, ...copy.tasks.next ? [copy.tasks.next] : []]) if (t.companion === without) delete t.companion
    if (copy.tasks.favorite === without) delete copy.tasks.favorite
  }
  return copy
}
/** The catalog without one entry. The places after a skill that is gone hang from the place before it, and one that would only shorten its interval goes with it. */
function lacking(c: NetworksCatalog, without: string): { catalog: NetworksCatalog; left: NetworkSkill[] } {
  const catalog = structuredClone(c), intervals = (s?: NetworkSkill) => s?.effects.map(e => e.raises).filter(r => INTERVALS.includes(r)) ?? [], mine = skillsOf(c).find(s => s.item === without)
  catalog.upgrades = c.upgrades.filter(u => u.item !== without); catalog.designs = c.designs.filter(d => d.item !== without); catalog.research = c.research.filter(p => p.feature !== without)
  const left = !mine ? [] : skillsOf(c).filter(s => s === mine || way(c, s.item).includes(without) && intervals(s).some(r => intervals(mine).includes(r)))
  for (const b of catalog.tree) for (const { item } of left) {
    const i = b.places.findIndex(p => p.some(s => s.item === item)); if (i < 0) continue
    if (b.needs) { const up = b.needs[i]!; b.places.splice(i, 1); b.needs = b.needs.filter((_, k) => k !== i).map(list => [...new Set(list.flatMap(n => n === i + 1 ? up : [n]))].map(n => n > i + 1 ? n - 1 : n).sort((x, y) => x - y)); continue }
    const after = b.after ?? b.places.map((_, k) => k), up = after[i]!
    b.places.splice(i, 1); b.after = after.filter((_, k) => k !== i).map(n => n === i + 1 ? up : n > i + 1 ? n - 1 : n)
  }
  if (left.some(s => s.item === c.planSkill)) delete catalog.planSkill
  if (c.perks) catalog.perks!.kinds = c.perks.kinds.filter(p => p.item !== without)
  if (c.companions?.kinds.some(k => k.item === without)) leave(catalog, [without])
  if (c.outposts) catalog.outposts!.places = c.outposts.places.filter(x => x.item !== without)
  return { catalog, left }
}

/** Takes companions out of a catalog, with their pairs and their own jobs. */
function leave(c: NetworksCatalog, gone: string[]) {
  const all = c.companions!
  all.kinds = all.kinds.filter(k => !gone.includes(k.item)); all.pairs = all.pairs.filter(p => !p.companions.some(id => gone.includes(id)))
  c.tasks.kinds = c.tasks.kinds.filter(k => !k.by || !gone.includes(k.by))
}

/** What the scripted player sees and wants. It only estimates. Prices are exact, or the engine would refuse them. */
class Mind {
  readonly parts: NetworkPart[]
  /** The zeros that every number of parts goes without here. Prices go without three times as many. */
  private readonly zeros: number
  constructor(readonly c: NetworksCatalog, readonly s: NetworksState, readonly player: Player) { 
    this.parts = c.parts.filter(p => this.has(p.from)).map(p => p.item)
    const digits = Math.max(...Object.values(FIELD).map(f => s[f].length)); this.zeros = digits > 90 ? digits - 60 : 0
    this.era = Math.max(0, c.stages.findIndex(x => c.companions?.kinds.some(k => k.from.split('.')[0] === x.feature))); this.before = c.stages.slice(0, this.era).reduce((sum, x) => sum + 1 + x.steps.length, 0)
  }
  has(stage?: string) { return stage === undefined || this.s.unlocks.some(u => u.feature === stage) }
  get owned(): Owned {
    const { s } = this
    return { ...Object.fromEntries(Object.entries(FIELD).map(([part, field]) => [part, shrunk(s[field], this.zeros)])), ...Object.fromEntries([...s.upgrades.map(u => [u.item, u.level]), ...s.designs.map(d => [d.item, 1]), ...s.research.map(r => [r.feature, r.level])]) }
  }
  private grown({ grows }: NetworkEffect, bonus: number, own: Owned) {
    if (!grows) return bonus
    const count = (list: string[]) => 1 + list.reduce((sum, item) => sum + (own[item] ?? 0), 0), { c, s } = this
    if (grows.with === 'coolers') return bonus * Math.floor(count(c.upgrades.filter(u => u.raises === 'awaySeconds').map(u => u.item)) / grows.every)
    if (grows.with === 'running') return bonus * Math.floor((s.jobs.length + 1) / grows.every)
    if (grows.with === 'newDesigns') return bonus * Math.floor(count(c.designs.filter(d => this.recent(d.from)).map(d => d.item)) / grows.every)
    if (grows.with === 'newSteps') return bonus * Math.floor(Math.max(1, s.steps - this.before) / grows.every)
    const most = grows.most ?? Infinity, per = (n: number, ahead = grows.every) => Math.min(most, bonus * Math.floor((n + ahead) / grows.every))
    if (grows.with === 'challenges') return per(s.challengesDone.length)
    if (grows.with === 'tasks') return per(s.tasks.finished.reduce((sum, f) => sum + f.count, 0))
    if (grows.with === 'mateLevels') return per((s.companions ?? []).reduce((sum, m) => sum + this.level(m.lessons), 0), 0)
    if (grows.with === 'posts') return per(s.outposts?.length ?? 0, 0)
    if (grows.with === 'layers') { const o = c.outposts!; return per((s.outposts ?? []).reduce((sum, x) => sum + (x.climbed < o.climbs.length ? 0 : 1 + Math.floor((x.climbed - o.climbs.length) / o.layer.length)), 0)) }
    if (grows.with === 'universes') return per(s.universes?.done ?? 0)
    const have = grows.with === 'research' ? count(c.research.map(p => p.feature)) : grows.with === 'designs' ? count(c.designs.map(d => d.item)) : grows.with === 'skills' ? s.skills.filter(k => !c.perks?.kinds.some(x => x.item === k.item)).length : own[grows.with] ?? 0
    return Math.min(grows.most ?? Infinity, bonus * Math.floor(have / grows.every))
  }
  /** The first stage that brings a companion, and the steps before it. */
  private readonly era: number; private readonly before: number
  private recent(from?: string) { return this.c.stages.findIndex(x => x.feature === from) >= this.era }
  /** What the learned skills add to a word of rule 10. */
  private extra(raises: NetworkRaises) { return this.c.ruleVersion < 10 ? 0 : skillsOf(this.c).reduce((sum, k) => { const mine = this.s.skills.find(m => m.item === k.item); return mine ? k.effects.reduce((n, e, i) => e.raises === raises ? n + mine.bonuses[i]! * (mine.level ?? 1) : n, sum) : sum }, 0) }
  private level(lessons: number) { return Math.floor((1 + Math.sqrt(1 + 8 * lessons / (this.c.companions!.every - this.extra('lessonStep')))) / 2 + 1e-9) }
  /** What the learned skills make of a word as a factor. */
  private raised(raises: NetworkRaises) { return skillsOf(this.c).reduce((f, k) => { const mine = this.s.skills.find(m => m.item === k.item); return mine ? k.effects.reduce((g, e, i) => e.raises === raises ? g * (1 + mine.bonuses[i]! / 10_000) ** (mine.level ?? 1) : g, f) : f }, 1) }
  /** What companions and the results of pairs give. */
  private together(own: Owned): Points[] {
    const { c: { companions: all, breakthroughs }, s } = this; if (!all || !s.companions?.length) return []
    const results = all.pairs.flatMap(p => p.results).flatMap(r => { const mine = s.pairs!.find(o => o.item === r.item); return mine ? r.effects.map((e, i) => ({ raises: e.raises, points: this.grown(e, mine.bonuses[i]!, own) })) : [] })
    const both = this.extra('bothResults'), homely = this.extra('homeLeaders'), posts = s.outposts ?? [], stages = posts.length ? Math.floor(posts.reduce((sum, o) => sum + o.climbed + 1, 0) / posts.length) : 0
    if (both) results.push(...all.pairs.filter(p => p.results.some(r => s.pairs!.some(o => o.item === r.item))).flatMap(p => p.results.filter(r => !s.pairs!.some(o => o.item === r.item))).flatMap(r => r.effects.map(e => ({ raises: e.raises, points: this.grown(e, Math.floor(e.bonus * both / 10_000), own) }))))
    if (homely && stages) results.push(...s.companions.filter(m => !posts.some(o => o.companion === m.item)).flatMap(m => all.kinds.find(k => k.item === m.item)!.leads!.map(e => ({ raises: e.raises, points: Math.floor(e.bonus * stages * homely / 10_000) }))))
    const more = this.raised('companions') * breakthroughs.filter(b => s.breakthroughs.some(o => o.item === b.item)).flatMap(b => b.effects).filter(e => e.raises === 'companions').reduce((f, e) => f * (1 + e.bonus / 10_000), 1)
    const led = (s.outposts ?? []).flatMap(o => all.kinds.find(k => k.item === o.companion)!.leads!.map(e => ({ raises: e.raises, points: e.bonus * (o.climbed + 1) })))
    return [...results, ...led, ...s.companions.flatMap(({ item, lessons }) => {
      const level = this.level(lessons)
      return all.kinds.find(k => k.item === item)!.effects.map(e => ({ raises: e.raises, points: this.grown(e, Math.floor(Math.floor(e.bonus * (10_000 + all.levelBps * (level - 1)) / 10_000) * more + 1e-9), own) }))
    })]
  }
  /** What comes back from the price of an upgrade. */
  back(price: bigint) {
    // Crowns make the exact points longer than a double. A player who expects a little less never buys what the balance does not pay.
    const safe = this.c.ruleVersion > 9 ? 0.999999 : 1, [top, all] = this.together({}).filter(t => t.raises === 'refunds').reduce(([n, d], t) => [n * 10_000n, d * big(10_000 + Math.floor(t.points * safe))] as const, [1n, 1n] as readonly [bigint, bigint]); return price - (price * top + all - 1n) / all
  }
  /** The points of a crown with all its levels as one factor. */
  private reached(mine: object, points: number) { const { level } = mine as { level?: number }; return level ? ((1 + points / 10_000) ** level - 1) * 10_000 : points }
  /** What learned skills, chosen Breakthroughs, companions and pairs give. */
  taught(own: Owned): Points[] {
    const { c, s } = this
    return [...skillsOf(c).map(k => [k, s.skills.find(m => m.item === k.item)] as const), ...c.breakthroughs.map(b => [b, s.breakthroughs.find(m => m.item === b.item)] as const)]
      .flatMap(([{ effects }, mine]) => mine ? effects.map((e, i) => ({ raises: e.raises, points: this.reached(mine, this.grown(e, mine.bonuses[i]!, own)) })) : []).concat(this.together(own))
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
  /** The gift of the law that raises this, as a fraction. */
  private gift(raises: string): [bigint, bigint] {
    const law = this.c.universes?.laws.find(l => l.raises === raises), mine = this.s.universes?.laws.find(l => l.item === law?.item); if (!law) return [1n, 1n]
    const young = this.extra('youngLaws'), marks = (mine?.marks ?? 0) + young * (this.s.universes?.running ?? []).filter(w => w.laws.includes(law.item)).length, hearts = mine?.hearts ?? 0, all: [bigint, bigint] = [big(10_000 + law.bonus * marks) * big(law.heart) ** big(hearts), 10_000n ** big(1 + hearts)]
    for (const k of this.c.ruleVersion > 9 ? skillsOf(this.c) : []) { const own = this.s.skills.find(m => m.item === k.item); if (own) k.effects.forEach((e, i) => { if (e.raises === 'laws') { all[0] *= big(10_000 + own.bonuses[i]!) ** big(own.level ?? 1); all[1] *= 10_000n ** big(own.level ?? 1) } }) }
    return all
  }
  private gave(raises: string) { const [n, d] = this.gift(raises); return Number(n * 1_000_000n / d) / 1e6 }
  /** Every number that doubles a part, and beyond the list only those that this machine could reach soon. */
  private marks() {
    const { c, zeros } = this, all = c.milestones.map(m => shrunk(m, zeros))
    if (c.milestonesEvery) { const [last] = c.milestones.slice(-1), most = Math.max(...c.parts.map(p => p.limit.length)), top = Math.min(most, Math.max(...Object.values(FIELD).map(f => this.s[f].length)) + 3); for (let e = last!.length + c.milestonesEvery; e <= top; e += c.milestonesEvery) all.push(Number(`1e${e - 1 - zeros}`)) }
    return all
  }
  /** Whether Overclock lasts longer than it does without any purchase. */
  lasting() { const f = this.factors(this.owned); return f.overclockSeconds > 0 || f.overclockLength > 1 }
  /** Everything on sale the way the list shows it: a part in steps of a fiftieth, an upgrade by one level, a design whose parts are there. */
  all(): Choice[] {
    const { c, s } = this, own = this.owned, out: Choice[] = []
    for (const p of this.parts) { const l = amount(Math.max(1, Math.floor(own[p]! / 50))); out.push({ item: p, levels: l, price: this.price(p, l) }) }
    for (const u of c.upgrades) if (this.has(u.from) && (own[u.item] ?? 0) < u.limit) out.push({ item: u.item, levels: '1', price: this.price(u.item, '1') })
    for (const d of c.designs) if (!own[d.item] && this.has(d.from) && d.needs.every(n => this.parts.includes(n.item) && big(s[FIELD[n.item]]) >= big(n.count))) out.push({ item: d.item, levels: '1', price: this.price(d.item, '1') })
    return out
  }
  private plan?: ReturnType<Mind['compile']>
  /** Everything that raises something, prepared so that one purchase changes only what depends on it. */
  private compile() {
    const { c, s, player: { visits } } = this, own = this.owned, KEYS = ['core', 'memory', 'supply', 'link', 'production', 'operations', 'cycles', 'away', 'overclock', 'overclockLength', 'partPrices', 'researchTime', 'levels', 'doublings', 'projects', 'overclockSeconds', 'awaySeconds'], entries: Entry[] = []
    const push = (raises: NetworkRaises, refined: number, item: string | undefined, on: boolean, value: (o: Owned) => number, deps: string[]) => { const k = KEYS.indexOf(raises); if (k >= 0) entries.push({ k, mode: k >= 15 ? 0 : OFF.includes(raises) ? 1 : 2, refined, item, on, value, deps, points: on ? value(own) : 0 }) }
    const deps = (e: NetworkEffect) => !e.grows ? [] : e.grows.with === 'designs' ? ['*designs'] : [e.grows.with as string]
    for (const [{ effects }, mine] of [...skillsOf(c).map(k => [k, s.skills.find(m => m.item === k.item)] as const), ...c.breakthroughs.map(b => [b, s.breakthroughs.find(m => m.item === b.item)] as const)]) if (mine) effects.forEach((e, i) => push(e.raises, 0, undefined, true, o => this.reached(mine, this.grown(e, mine.bonuses[i]!, o)), deps(e)))
    this.together(own).forEach((t, i) => push(t.raises, 0, undefined, true, o => this.together(o)[i]!.points, this.s.companions!.length ? ['*designs', 'cooler'] : []))
    for (const d of c.designs) d.effects.forEach((e, i) => { const bonus = s.designs.find(o => o.item === d.item)?.bonuses[i] ?? e.bonus; push(e.raises, 0, d.item, !!own[d.item], o => this.grown(e, bonus, o), deps(e)) })
    for (const u of c.upgrades) { const has = s.upgrades.find(o => o.item === u.item); push(u.raises as NetworkRaises, 13, u.item, !!own[u.item], o => compounded(u, o[u.item]! - (has?.level ?? 0), has?.bonus), [u.item]) }
    for (const p of c.research) push(p.raises as NetworkRaises, 15, p.feature, !!own[p.feature], o => o[p.feature]! * p.bonusBps, [])
    const start = new Float64Array(17).fill(1); start[15] = 0; start[16] = c.stages.filter(x => this.has(x.feature)).reduce((sum, x) => sum + (x.awaySeconds ?? 0), 0)
    const length = visits[0]![1], absences = visits.map(([hour], i) => (i ? hour - visits[i - 1]![0] : 24 - visits.at(-1)![0] + hour) * 3600 - length), every = Math.min(...this.taught({}).filter(t => t.raises === 'autoOverclock').map(t => t.points))
    return { own, entries, start, f: new Float64Array(17), length, starts: 1 + Math.floor(length / c.boost.cooldown), absences, every, marks: this.marks(), gives: Object.fromEntries(['production', 'operations', 'cycles', 'away', 'boosted', 'partPrices'].map(r => [r, this.gave(r)])), rates: this.parts.map(p => [p, c.parts.find(x => x.item === p)!.rate, KEYS.indexOf(p)] as const), designs: new Set(c.designs.map(d => d.item)) }
  }
  /** How good a machine would be over a usual day with these numbers changed, once for Operations and once for Cycles, both as logarithms. */
  private worth(more: Owned): [number, number] {
    const { c } = this, P = this.plan ??= this.compile(), f: Float64Array = P.f, own = P.own; f.set(P.start)
    const changed = Object.keys(more), full = changed.length ? { ...own, ...more } : own, built = changed.some(k => P.designs.has(k))
    for (const e of P.entries) {
      let on = e.on, points = e.points
      if (!on) { if (!e.item || !more[e.item]) continue; on = true; points = e.value(full) }
      else if (e.deps.length && changed.length && (e.deps.some(d => changed.includes(d)) || built && e.deps[0] === '*designs')) points = e.value(full)
      if (e.mode === 0) f[e.k]! += points
      else f[e.k]! *= e.mode === 1 ? 1 - points / 10_000 : 1 + points * (e.refined === 13 ? f[12]! : e.refined === 15 ? f[14]! : 1) / 10_000
    }
    const step = 2 * f[13]!, away = f[7]! * P.gives.away!, visits = this.player.visits.length
    let base = 0; for (const [p, rate, k] of P.rates) { const n = full[p]!; let m = 0; for (const x of P.marks) if (n >= x) m++; base += n * rate * f[k]! * step ** m } base *= f[4]!
    const lasts = (c.boost.duration + f[15]!) * f[9]!, every = P.every, limit = c.awaySeconds + f[16]!
    let sum = 0, hurried = 0; for (const a of P.absences) { const paid = Math.min(a, limit); sum += paid; hurried += Number.isFinite(every) ? Math.floor(paid / every + 0.5) * Math.min(lasts, every) : 0 }
    const seconds = sum * away + visits * P.length, boosted = visits * P.starts * lasts + hurried * away, g = P.gives, extra = (factor: number) => Math.max(0, factor * f[8]! * g.boosted! - 1) * boosted
    // What lowers prices helps later, so it counts for less than production itself.
    return [Math.log(base * f[5]! * (seconds + extra(c.boost.opsFactor))), Math.log(base * f[6]! * (seconds + extra(c.boost.cyclesFactor))) - 0.6 * Math.log(f[10]!) - 0.15 * Math.log(f[11]!)]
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
    const [more, less] = this.gift('partPrices'), top = off.reduce((all, b) => all * big(10_000 - b), big(part.baseCost) * (sum(to) - sum(from)) * level) * less, bottom = 10_000n ** big(off.length) * more
    return (top + bottom - 1n) / bottom
  }
  /** Whatever adds the most for its price, which the balance may not pay for yet: also the next doubling of a part, or a closed design with the parts it needs. */
  choice(): Choice | undefined {
    const { c, s } = this, own = (this.plan ??= this.compile()).own, now = this.worth({}), level = Number(s.priceLevel), cheaper = this.factors(own).partPrices / this.gave('partPrices'), Z = this.zeros, whole = (n: string) => shrunk(n, 3 * Z), kept = 1 / this.taught(own).filter(t => t.raises === 'refunds').reduce((f, t) => f * (1 + t.points / 10_000), 1)
    let best: { item: string; levels: number; each: number } | undefined
    const weigh = (item: string, levels: number, cost: number, more: Owned) => {
      const then = this.worth(more), gain = Math.max(then[0] - now[0], then[1] - now[1])
      if (gain > 0 && (!best || cost / gain < best.each)) best = { item, levels, each: cost / gain }
    }
    // Differences of cubes instead of exact sums: at these numbers a double cannot tell them apart.
    const squares = (n: number) => n < 1e5 ? (n - 1) * n * (2 * n - 1) / 6 : n ** 3 / 3, rich = Z ? shrunk(s.cycles, 3 * Z) : 0, step = (n: number) => Z ? n / 50 : Math.max(1, Math.floor(n / 50)), marks = this.marks()
    const cost = (part: NetworkPart, to: number) => Number(c.parts.find(p => p.item === part)!.baseCost) * (squares(to) - squares(own[part]!)) * level * cheaper
    for (const p of this.parts) {
      // With so much money at these numbers a player buys in larger steps.
      const n = own[p]!, bold = Z && cost(p, n * 1.02) * 200 < rich ? n / 5 : step(n), next = marks.find(m => m > n)
      weigh(p, bold, cost(p, n + bold), { [p]: n + bold })
      if (next !== undefined && next <= n * 1.6 + 12) weigh(p, Math.min(step(n), next - n), cost(p, next), { [p]: next })
    }
    for (const u of c.upgrades) { const n = own[u.item] ?? 0; if (this.has(u.from) && n < u.limit) weigh(u.item, 1, Z ? 10 ** (Math.log10(Number(u.baseCost.slice(0, 15))) + Math.max(0, u.baseCost.length - 15) - 3 * Z + n * Math.log10(u.growth / 10)) * kept : Number(u.baseCost) * (u.growth / 10) ** n * level * kept, { [u.item]: n + 1 }) }
    for (const d of c.designs) {
      if (own[d.item] || !this.has(d.from)) continue
      const price = whole(d.baseCost) * level, missing = d.needs.filter(n => big(s[FIELD[n.item]]) < big(n.count)), first = missing[0]
      if (missing.some(n => !this.parts.includes(n.item) || shrunk(n.count, Z) > own[n.item]! * 3 + 12)) continue
      if (first) weigh(first.item, Math.max(Math.min(step(own[first.item]!), shrunk(first.count, Z) - own[first.item]!), own[first.item]! * 1e-9), price + missing.reduce((sum, n) => sum + cost(n.item, shrunk(n.count, Z)), 0), { [d.item]: 1, ...Object.fromEntries(missing.map(n => [n.item, shrunk(n.count, Z)])) })
      else weigh(d.item, 1, price, { [d.item]: 1 })
    }
    if (!best) return undefined
    const levels = best.item in FIELD ? amount(best.levels, Z) : '1'
    return { item: best.item, levels, price: this.price(best.item, levels) }
  }
  /** Adds what was chosen to the copy of the state that this mind looks at. */
  take({ item, levels, price }: Choice) {
    this.plan = undefined
    const { c, s } = this, upgrade = c.upgrades.find(u => u.item === item), own = s.upgrades.find(u => u.item === item)
    s.cycles = String(big(s.cycles) - price + (upgrade && s.companions?.length ? this.back(price) : 0n))
    if (item in FIELD) { const field = FIELD[item as NetworkPart], to = big(s[field]) + big(levels), room = big(c.parts.find(p => p.item === item)!.limit) - to, free = big(levels) * big(this.extra('freeParts')) / 10_000n; s[field] = String(to + (free < room ? free : room)) }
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
      const free = c.tasks.kinds.filter(k => k.length === length && !k.by && (!k.from || this.has(k.from)) && !s.tasks.running.some(r => r.item === k.item)), least = free.reduce<(typeof free)[number] | undefined>((a, b) => a && done(a.item) <= done(b.item) ? a : b, undefined)
      return least ? [{ ...least, seconds }] : []
    }).sort((a, b) => a.seconds - b.seconds)
  }
  /** The offers with the companion that each of them trains. */
  faces() {
    const { c, s } = this, all = s.companions ?? [], taken: number[] = []
    return this.offers().map(offer => {
      if (!all.length) return { ...offer, companion: undefined }
      let face = (c.tasks.kinds.findIndex(k => k.item === offer.item) + (s.tasks.finished.find(f => f.item === offer.item)?.count ?? 0)) % all.length
      while (taken.length < all.length && taken.includes(face)) face = (face + 1) % all.length
      taken.push(face)
      return { ...offer, companion: all[face]!.item as string | undefined }
    })
  }
  /** How many jobs can start now. The own job of a companion uses no slot. */
  slots() { return 1 + this.number('taskSlots') - this.s.tasks.running.filter(r => !this.c.tasks.kinds.find(k => k.item === r.item)!.by).length }
}

/** Plays a rule 5 catalog through the engine with the scripted player of the economy design, under Checking the pace. */
// @spec ECO-PACE-014, ECO-PACE-015, ECO-PACE-016, ECO-PACE-017, ECO-PACE-018, ECO-PACE-019, ECO-PACE-020, ECO-PACE-021, ECO-PACE-022, ECO-PACE-023, ECO-PACE-024, ECO-PACE-025, ECO-PACE-026, ECO-PACE-027, ECO-PACE-032, ECO-PACE-033, ECO-PACE-034, ECO-PACE-035, ECO-PACE-036, ECO-PACE-037, ECO-PACE-038, ECO-PACE-039, ECO-PACE-040, ECO-PACE-041, ECO-PACE-045, ECO-PACE-046, ECO-PACE-047, ECO-PACE-048, ECO-PACE-049, ECO-PACE-050, ECO-PACE-051
export function playNetworks(setup: NetworksSetup): NetworksJourney {
  const { engine, catalog, shift = 0, reaction = 5, until, days, without, first = [], prefer = [], jobs, breakthrough, second, third, fourth, hearts, favorite, leaders = [], style = 'best' } = setup, player = setup.player ?? players.regular
  const visits = player.visits.map(([hour, seconds]) => [hour + shift, seconds] as [number, number]), look = (s: NetworksState) => new Mind(c, s, { ...player, visits })
  const log: Omit<NetworksJourney, 'state'> = { reached: {}, steps: {}, learned: {}, breakthroughs: {}, companions: {}, pairs: {}, outposts: {}, climbs: {}, universes: [], stars: {}, hearts: [], crowns: [], perks: [], goals: [], prizes: [], levels: [], seasons: [], bought: {}, tasks: [], byHand: 0 }, whole = JSON.parse(new TextDecoder().decode(catalog)) as NetworksCatalog
  // Orders would buy what this player leaves out, and a skill opens the places below it. So a copy of the catalog lacks it.
  let { catalog: c, left } = without && without !== 'plan' ? lacking(whole, without) : { catalog: whole, left: [] as NetworkSkill[] }
  for (const item of setup.skip ?? []) { const less = lacking(c, item); c = less.catalog; left = [...left, ...less.left] }
  if (setup.lessons === false || setup.companions === false || setup.leads === false || setup.gifts === false) c = structuredClone(c)
  // The smallest bonus that a catalog may have, and hearts that change nothing.
  if (setup.gifts === false) c.universes!.laws.forEach(l => { l.bonus = 1; l.heart = 10_000 })
  // A catalog of rule 8 needs an effect for every leader, so the smallest one stands for none.
  if (setup.leads === false) c.companions!.kinds.forEach(k => { k.leads = [{ bonus: 1, raises: 'taskPay' }] })
  if (setup.lessons === false) c.tasks.lengths.forEach(l => { delete l.lessons })
  if (setup.companions === false) leave(c, c.companions!.kinds.map(k => k.item))
  const published = c === whole ? new TextDecoder().decode(catalog) : JSON.stringify(c)
  const depth = Math.max(...whole.tree.map(b => b.places.length)), pick = (place: NetworkSkill[]) => place.find(s => prefer.includes(s.item)) ?? place[0]!, every = skillsOf(whole), noLimit = '9'.repeat(whole.ruleVersion > 8 ? 4000 : whole.ruleVersion > 7 ? 1000 : 200), choices = [breakthrough, second, third, fourth]
  // The skills with a step of their own come after all others, the cheapest of the open ones first. Crowns come last.
  const usual = Array.from({ length: depth }, (_, i) => whole.tree.flatMap(b => b.places[i] ? [pick(b.places[i])] : [])).flat(), crowned = usual.filter(s => s.levelBps && setup.crowns !== 'none' && (!setup.crowns || setup.crowns.includes(s.item))), later = usual.filter(s => s.from && !s.levelBps).sort((a, b) => a.cost - b.cost)
  const wanted = [...new Set([...first.map(item => every.find(s => s.item === item)!), ...usual.filter(s => !s.from), ...later])]
  const skipped = { levels: 0, paid: 0 }, noPlans = without === 'plan' || left.some(s => s.item === whole.planSkill), steps = new Map<string, string>(whole.stages.flatMap(s => [[`${s.feature}.1`, s.operations] as const, ...s.steps.map((x, i) => [`${s.feature}.${i + 2}`, x.operations] as const)]))
  let state = without ? forgetting(setup.state as NetworksState | undefined, without) : setup.state as NetworksState | undefined, count = 0, over = false
  const now = () => state?.tick ?? 0, event = (action: NetworksAction | { kind: 'wait' }, deltaSeconds = 0, activity: 'active' | 'away' = 'active'): NetworksEvent => ({ action, activity, deltaSeconds, eventId: `n${++count}` })
  function send(events: NetworksEvent[]): void {
    // One call may be 1 MiB long, so a very long shopping list goes in parts.
    if (events.length > 1500) { send(events.slice(0, 1500)); return send(events.slice(1500)) }
    const seconds = events.reduce((sum, e) => sum + e.deltaSeconds, 0), context = JSON.stringify({ eventAllowance: 1_000_000, initialTick: now(), mode: 'solo', targetTick: now() + seconds })
    // Canonical JSON with the published catalog as it is, so the engine reads the very bytes that players get.
    const sorted = events.map(({ action, ...rest }) => ({ action: Object.fromEntries(Object.entries(action).sort(([a], [b]) => a < b ? -1 : 1)), ...rest }))
    const call = (more: string) => JSON.parse(new TextDecoder().decode(engine.evaluate(new TextEncoder().encode(`{"catalog":${published},"context":${context}${more},"events":${JSON.stringify(sorted)}${state ? `,"state":${JSON.stringify(state)}` : ''}}`)))) as NetworksResult
    const earlier: NetworksEffect[] = []
    let answer = call('')
    while (answer.result === 'yield') { earlier.push(...answer.effects); answer = call(`,"continuation":${JSON.stringify(answer.continuation)}`) }
    if (answer.result !== 'complete') throw new Error(`The engine did not accept the player's move: ${JSON.stringify(answer).slice(0, 300)}`)
    state = answer.state
    for (const e of [...earlier, ...answer.effects]) {
      if (e.kind === 'step') log.steps[e.sourceId] = e.tick
      else if (e.kind === 'unlock') log.reached[e.targetId] = e.tick
      else if (e.kind === 'learned') { log.learned[e.targetId] ??= e.tick; if (crowned.some(k => k.item === e.targetId)) log.crowns.push(e.targetId) }
      else if (e.kind === 'breakthroughChosen') log.breakthroughs[e.targetId] = e.tick
      else if (e.kind === 'companionArrived') log.companions[e.targetId] = e.tick
      else if (e.kind === 'pairChosen') log.pairs[e.targetId] = e.tick
      else if (e.kind === 'outpostOpened') log.outposts[e.targetId] = e.tick
      else if (e.kind === 'outpostStage') (log.climbs[e.targetId] ??= []).push(e.tick)
      else if (e.kind === 'universeStarted') log.universes.push({ number: e.level!, laws: e.laws!, begun: e.tick })
      else if (e.kind === 'universeFinished') { const mine = log.universes.find(u => `universe.${u.number}` === e.sourceId); if (mine) mine.done = e.tick }
      else if (e.kind === 'starFilled') log.stars[e.level!] = e.tick
      else if (e.kind === 'goalFinished') log.goals.push({ at: e.tick, item: e.targetId, number: e.level! })
      else if (e.kind === 'prize') log.prizes.push({ at: e.tick, number: e.level!, ...(e.insights === undefined ? {} : { insights: e.insights }) })
      else if (e.kind === 'passLevel' || e.kind === 'passEnded') log[e.kind === 'passLevel' ? 'levels' : 'seasons'].push({ at: e.tick, item: e.targetId, level: e.level! })
      else if (e.kind === 'heartChosen') log.hearts.push(e.targetId)
      else if (e.kind === 'taskFinished') log.tasks.push({ at: e.tick, item: e.targetId })
      else if (e.kind === 'jobStarted' || e.sourceId.startsWith('auto.orders.')) (log.bought[e.targetId] ??= []).push(e.tick)
    }
    over ||= log.steps[until] !== undefined || until.startsWith('star.') && log.stars[until.slice(5)] !== undefined
  }
  /** Whether the own step of a skill is reached and a skill is learned in every place that it needs. What a player leaves out closes nothing. */
  const open = (skill: NetworkSkill, known: string[]) => {
    // What only acts on jobs waits for them. Insights from prizes can come before them.
    if (skill.effects.every(e => ['taskPay', 'taskWork', 'autoTasks'].includes(e.raises)) && big(state!.operations) < big(steps.get(`${whole.tasks.from}.1`)!)) return false
    const branch = whole.tree.find(b => b.places.some(p => p.includes(skill)))!
    return !branch.needs || (!skill.from || big(state!.operations) >= big(steps.get(skill.from)!)) && needed(branch, branch.places.findIndex(p => p.includes(skill))).every(i => branch.places[i]!.some(k => known.includes(k.item) || left.some(x => x.item === k.item)))
  }
  /** Skills of the fixed order as soon as the Insights suffice, passing over a branch that is still closed. Insights of a skill that is left out are never spent. */
  function learn(s: NetworksState) {
    const known = s.skills.map(k => k.item), events: NetworksEvent[] = []
    let free = s.insights - [...s.skills, ...s.pairs ?? [], ...s.outposts ?? []].reduce((sum, k) => sum + k.cost, 0)
    // A place that is open goes before everything else.
    const camps = (s.outposts ?? []).map(o => ({ item: o.item, companion: o.companion }))
    for (const { item, from, cost } of c.outposts?.places ?? []) {
      const leader = [...leaders, ...s.companions!.map(m => m.item)].find(id => s.companions!.some(m => m.item === id) && !camps.some(o => o.companion === id))
      if (camps.some(o => o.item === item) || !leader || big(s.operations) < big(steps.get(from)!)) continue
      if (free < cost) return events
      free -= cost; camps.push({ item, companion: leader }); events.push(event({ kind: 'openOutpost', item, companion: leader, quotedInsights: cost }))
    }
    // A pair that is complete goes before a skill.
    for (const { item, companions, results } of c.companions?.pairs ?? []) {
      if (item === without || results.some(r => s.pairs!.some(p => p.item === r.item)) || !companions.every(id => s.companions!.some(m => m.item === id))) continue
      const result = results.find(r => prefer.includes(r.item)) ?? results[0]!
      if (free < result.cost) return events
      free -= result.cost; events.push(event({ kind: 'choosePair', item: result.item, quotedInsights: result.cost }))
    }
    const levels = Object.fromEntries(s.skills.map(k => [k.item, k.level ?? 0])), climbed = (step: string) => big(s.operations) >= big(steps.get(step)!)
    // What a perk that is left out would have cost stays unspent.
    free -= skipped.paid
    /** Buys the cheapest open perk as long as it costs no more than this. */
    const perks = (limit: number) => {
      for (const { each, free: all, kinds } = whole.perks ?? { each: 0, free: '', kinds: [] as NetworkSkill[] }; ;) {
        const opened = (from: string) => climbed(all) ? Infinity : each * whole.stages.slice(whole.stages.findIndex(x => x.feature === from.split('.')[0])).filter(x => climbed(`${x.feature}.1`)).length
        const has = (item: string) => item === without ? skipped.levels : levels[item] ?? 0
        const [next] = kinds.filter(k => climbed(k.from!) && has(k.item) < Math.min(k.most ?? Infinity, opened(k.from!))).map(k => ({ item: k.item, price: crownPrice(k, has(k.item), 1n) })).sort((a, b) => a.price - b.price)
        if (!next || free < next.price || next.price > limit) return
        free -= next.price
        if (next.item === without) { skipped.levels++; skipped.paid += next.price; continue }
        levels[next.item] = (levels[next.item] ?? 0) + 1; log.perks.push({ at: s.tick, item: next.item, cost: next.price })
        events.push(event({ kind: 'learn', item: next.item, quotedInsights: next.price }))
      }
    }
    if (setup.perks === 'first') perks(Infinity)
    for (const skill of wanted) {
      const branch = whole.tree.find(b => b.places.some(p => p.includes(skill)))!
      if (branch.places.find(p => p.includes(skill))!.some(k => known.includes(k.item)) || branch.from && big(s.operations) < big(steps.get(branch.from)!) || !open(skill, known)) continue
      if (free < skill.cost) { if (!setup.perks) perks(skill.cost / 4); return events }
      free -= skill.cost
      if (left.some(k => k.item === skill.item)) continue
      events.push(event({ kind: 'learn', item: skill.item, quotedInsights: skill.cost })); known.push(skill.item)
    }
    // Every further level costs more, so the cheapest crown brings the most.
    if (!setup.perks) perks(Math.min(...crowned.filter(k => open(k, known)).map(k => crownPrice(k, levels[k.item] ?? 0))) * 0.15)
    for (;;) {
      const [next] = crowned.filter(k => open(k, known)).map(k => ({ item: k.item, price: crownPrice(k, levels[k.item] ?? 0) })).sort((a, b) => a.price - b.price)
      if (!next || free < next.price) return events
      free -= next.price; levels[next.item] = (levels[next.item] ?? 0) + 1; known.push(next.item)
      events.push(event({ kind: 'learn', item: next.item, quotedInsights: next.price }))
    }
  }
  /** Everything the player decides at one look, before `absence` seconds without another. */
  function turn(absence: number): NetworksEvent[] {
    const { daily } = state!
    if (daily && setup.daily !== 'none') {
      if (daily.shift === undefined && big(state!.operations) >= big(steps.get(c.daily!.from)!)) send([event({ kind: 'startDaily', number: 7 * DAY - ((now() - (setup.monday ?? 0) * DAY) % (7 * DAY) + 7 * DAY) % (7 * DAY) })])
      if (daily.prizes.length) send(daily.prizes.map(p => event({ kind: 'openPrize', number: p.at })))
      if (state!.pass?.rewards.length) send([event({ kind: 'collectPass' })])
    }
    const skills = learn(state!), next = state!.challengesDone.length + (state!.universes?.full ?? 0) > state!.breakthroughs.length && choices[state!.breakthroughs.length] !== 'none' ? c.breakthroughs.filter(b => state!.challengesDone.includes(b.from) && !state!.breakthroughs.some(o => o.item === b.item)) : []
    if (next.length) skills.push(event({ kind: 'chooseBreakthrough', item: (next.find(b => b.item === choices[state!.breakthroughs.length]) ?? next.find(b => b.from === state!.challengesDone.at(-1)) ?? next[0]!).item }))
    const sky = state!.universes, laws = c.universes?.laws ?? []
    if (sky && hearts !== 'none') for (let n = sky.laws.reduce((sum, l) => sum + l.hearts, 0); n < sky.full; n++) skills.push(event({ kind: 'chooseHeart', item: hearts ? hearts[n % hearts.length]! : laws[n % laws.length]!.item }))
    if (skills.length) send(skills)
    // Only the first universe waits for the player. Every other one takes what the engine proposes.
    if (sky && setup.universes !== false && !sky.begun && !sky.next && c.universes!.places.some(p => big(state!.operations) >= big(steps.get(p)!))) send([event({ kind: 'chooseUniverse', laws: laws.filter(l => !l.from || big(state!.operations) >= big(steps.get(l.from)!)).slice(0, 2).map(l => l.item) as [string, string], number: 1 })])
    if (jobs === 'none' && state!.tasks.auto && look(state!).number('autoTasks')) send([event({ kind: 'setAutoTasks', on: false })])
    // The longest job that ends before the next visit, or the shortest.
    const job = () => { const all = look(state!).faces(), fit = all.filter(k => k.seconds <= absence * 1.2); return all.find(k => favorite && k.companion === favorite) ?? fit.filter(k => k.pays === jobs).at(-1) ?? fit.at(-1) ?? all[0] }
    if (jobs !== 'none') {
      for (let free = look(state!).slots(); free > 0; free--) {
        const chosen = job(); if (!chosen) break
        send([event({ kind: 'startTask', item: chosen.item, ...chosen.companion && { companion: chosen.companion } })]); log.byHand++
      }
      // Every slot is busy, so the choice waits for the next free one.
      const chosen = state!.companions?.length && !state!.tasks.next ? job() : undefined
      if (chosen) send([event({ kind: 'nextTask', item: chosen.item, companion: chosen.companion! })])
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
      if (order.length && order.join() !== s.plan?.order.join()) events.push(event({ kind: 'planOn', order, ceiling: noLimit }))
    }
    let round: string[] = []
    /** What a player buys who does not compare: the cheapest thing, or one of each in turn. */
    const careless = () => {
      const can = start.all().filter(x => x.price <= big(s.cycles))
      if (style === 'cheapest') return can.reduce<Choice | undefined>((a, b) => !a || b.price < a.price ? b : a, undefined)
      let next = can.find(x => !round.includes(x.item))
      if (!next) { round = []; next = can[0] }
      if (next) round.push(next.item)
      return next
    }
    for (;;) {
      const next = style === 'best' ? start.choice() : careless()
      if (!next || big(s.cycles) < next.price) return events
      events.push(event({ kind: 'buy', item: next.item, levels: next.levels, quotedCost: String(next.price) }))
      start.take(next); (log.bought[next.item] ??= []).push(now())
    }
  }
  const end = Math.round(days * DAY), wait = (seconds: number, activity: 'active' | 'away' = 'active') => event({ kind: 'wait' }, seconds, activity)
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
  const fresh = !state, calendar = Array.from({ length: Math.ceil(days) + 1 }, (_, day) => visits.map(([hour, seconds]) => ({ at: Math.round(day * DAY + hour * 3600), seconds }))).flat()
  send([wait(0)])
  if (fresh) visit(player.first, visits[0]![0] * 3600)
  for (const [i, { at, seconds }] of calendar.entries()) {
    if (now() >= end || over) break
    if (at <= now()) continue
    send([wait(Math.min(at, end) - now(), 'away')])
    if (now() >= end || over) break
    visit(seconds, (calendar[i + 1]?.at ?? at + DAY / 2) - at - seconds)
  }
  return { ...log, state: state! }
}
