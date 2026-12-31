import { expect } from 'vitest'
import { Device, act, active, alarm, away, bindings, begin, boost, buy, clock, eventually, expected, foundation, gone, got, machines, migrate, overclock, pair, planOff, planOn, repeatOff, repeatOn, research, staff, take, wait, worth, worth3, designs, get, priced, quick, quick4, quick5, quick6, quick7, quick8, quick9, begins, heart, camp, send, train, later, join, job, networks, pick, skills, story, study, know, worth4, worth5, type Checkpoint, type Event, type Position, type Step } from './world'
import type { DesignsCatalog, DesignsState, Event as Foundation, MachinesState, NetworksCatalog, NetworksState, SkillsCatalog, SkillsState, State } from '../../../engine/src/contract'

/** Repeatable random numbers, so a failure can be run again from its seed. */
function dice(seed: number) {
  let s = seed >>> 0
  const next = () => { s = (s + 0x6d2b79f5) >>> 0; let t = Math.imul(s ^ (s >>> 15), 1 | s); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296 }
  return { upTo: (n: number) => Math.floor(next() * n), pick: <T>(all: readonly T[]) => all[Math.floor(next() * all.length)]!, chance: (p: number) => next() < p }
}
type Dice = ReturnType<typeof dice>
/** A phone that plays without waiting for the server, as the app does. */
class Phone {
  base!: Checkpoint; local: Event[] = []; sent = 0; held = ''; state!: any
  constructor(readonly d: Device, readonly rule3: DesignsCatalog = designs, readonly rule4: SkillsCatalog = skills, readonly rule5: NetworksCatalog = networks) { this.adopt(d.head) }
  /** The list of rule 5 to 9 that this phone plays by at the moment. */
  private get now5() { return this.base.catalog.catalogId === 'infinite.1' ? quick9 : this.base.catalog.catalogId === 'expansion.1' ? quick8 : this.base.catalog.catalogId === 'awakening.1' ? quick7 : this.base.catalog.catalogId === 'networks.2' ? quick6 : this.rule5 }
  adopt(head: Checkpoint) { this.base = head; this.local = []; this.sent = 0; this.held = ''; this.state = head.state }
  play(r: Dice, time: number) {
    const span = r.upTo(time + 1), [e, idle] = this.state.stateVersion >= 5 ? this.networks(r, span) : this.base.catalog.catalogId === 'machines.3' ? this.skills(r, span) : this.base.catalog.catalogId === 'machines.2' ? this.designs(r, span) : this.base.catalog.catalogId === 'machines.1' ? this.machines(r, span) : this.foundation(r, span)
    const after = (e: Event) => this.state.stateVersion >= 5 ? worth5([e as never], this.state, this.now5) : this.state.stateVersion === 4 ? worth4([e as never], this.state, this.rule4) : this.state.stateVersion === 3 ? worth3([e as never], this.state, this.rule3) : 'levels' in e.action || this.state.stateVersion === 2 ? worth([e as never], this.state) : expected([e as Foundation], this.state)
    try { this.state = after(e); this.local.push(e) } catch { this.state = after(idle); this.local.push(idle) }
  }
  private foundation(r: Dice, span: number): [Event, Event] {
    const price = (base: string, level: number) => String(BigInt(base) * BigInt(level) * BigInt(level)), s = this.state as State
    return [r.pick([
      active(span), away(span), buy('core', price(foundation.coreBase, s.cores), span), buy('memory', price(foundation.memoryBase, s.memory), span),
      overclock(span), research(String(BigInt(foundation.research.baseCost) * BigInt(s.researchLevel + (s.job ? 2 : 1))), span), repeatOn('600', span), repeatOff(span)
    ]), active(span)]
  }
  /** Prices are worked out for the moment before the time passes, so a stage in between makes one wrong and the phone only waits. */
  private machines(r: Dice, span: number): [Event, Event] {
    const s = this.state as MachinesState, level = BigInt(s.priceLevel), n = 1 + r.upTo(3), price = (base: string, owned: number, power: number) => { let sum = 0n; for (let i = 0; i < n; i++) sum += BigInt(owned + i) ** BigInt(power); return String(sum * BigInt(base) * level) }
    const owned = { core: s.cores, memory: s.memory, supply: s.supplies }, part = r.pick(machines.parts), upgrade = r.pick(machines.upgrades), project = r.pick(machines.research)
    const done = s.research.find(p => p.feature === project.feature)?.level ?? 0
    return [r.pick([
      wait(span), gone(span), take(part.item, n, price(part.baseCost, owned[part.item], 2), span), take(part.item, n, price(part.baseCost, owned[part.item], 2), span),
      take(upgrade.item, n, price(upgrade.baseCost, (s.upgrades.find(u => u.item === upgrade.item)?.level ?? 0) + 1, upgrade.costPower), span),
      boost(span), begin(project.feature, String(BigInt(project.baseCost) * BigInt(done + 1) ** BigInt(project.costPower) * level), span), planOn(['parallelism'], String(500n * level), span), planOff(span)
    ]), wait(span)]
  }
  /** Every kind of entry, at the price before the time passes. What is not on offer becomes a wait. */
  private designs(r: Dice, span: number): [Event, Event] {
    const s = this.state as DesignsState, c = this.rule3, buy = (list: { item: string }[], levels: number) => () => priced(c, s, get(r.pick(list).item, levels), span)
    const e = r.pick([
      () => wait(span), () => gone(span), buy(c.parts, 1 + r.upTo(4)), buy(c.parts, 1), buy(c.upgrades, 1 + r.upTo(2)), buy(c.upgrades, 1), buy(c.designs, 1), buy(c.designs, 1),
      () => boost(span), () => priced(c, s, study(r.pick(c.research).feature), span), () => planOn([r.pick(c.research).feature], String(500n * BigInt(s.priceLevel)), span), () => planOff(span)
    ])
    return [e() ?? wait(span), wait(span)]
  }
  /** The decisions of rule 4 besides those of rule 3. Some are not lawful, and the phone then only waits. Long times away let the machine buy and start Overclock by itself. */
  private skills(r: Dice, short: number): [Event, Event] {
    const s = this.state as SkillsState, c = this.rule4, long = r.chance(0.3), span = long ? short * 12 : short, buy = (list: { item: string }[], levels: number) => () => priced(c, s, get(r.pick(list).item, levels), span)
    const tree = c.tree.flatMap(b => b.places.flat()), held = (item: string) => s.skills.find(k => k.item === item)?.cost ?? tree.find(k => k.item === item)!.cost, open = tree.filter(k => !s.skills.some(o => o.item === k.item))
    const keep = c.tree.flatMap(b => { const mine = b.places.flatMap(p => p.filter(k => s.skills.some(o => o.item === k.item)).map(k => k.item)); return mine.slice(0, r.upTo(mine.length + 1)) })
    const decide = (action: object) => () => ({ ...wait(span), action }) as Event, learn = () => { const k = r.pick(open.length ? open.slice(0, 1 + r.upTo(open.length)) : tree); return decide({ kind: 'learn', item: k.item, quotedInsights: k.cost })() }
    const e = r.pick<() => Event | undefined>([
      () => wait(span), () => gone(span), () => gone(span), buy(c.parts, 1 + r.upTo(4)), buy(c.upgrades, 1), buy(c.designs, 1), learn, learn, learn, decide({ kind: 'rebuild', skills: keep, quotedInsights: keep.reduce((n, i) => n + held(i), 0) }),
      decide({ kind: 'setOrders', orders: { parts: r.chance(0.5), upgrades: r.chance(0.5), designs: r.chance(0.5), reserveBps: r.pick([0, 5000, 9000]) } }), () => boost(span), () => priced(c, s, study(r.pick(c.research).feature), span)
    ])() ?? wait(span), away = long && r.chance(0.7)
    return away ? [{ ...e, activity: 'away' } as Event, gone(span)] : [e, wait(span)]
  }
  /** The decisions of rule 5 besides those of rule 4: jobs, the switch for automatic ones, links and Breakthroughs. */
  private networks(r: Dice, short: number): [Event, Event] {
    const s = this.state as NetworksState, c = this.now5, long = r.chance(0.4), span = long ? short * 12 : short, buy = (list: { item: string }[], levels: number) => () => priced(c, s, get(r.pick(list).item, levels), span)
    const tree = c.tree.flatMap(b => b.places.flat()), open = tree.filter(k => !s.skills.some(o => o.item === k.item)), mine = s.skills.map(k => k.item), keep = mine.slice(0, r.upTo(mine.length + 1))
    const decide = (action: object) => () => ({ ...wait(span), action }) as Event, start = () => decide(job(r.pick(r.chance(0.7) ? c.tasks.kinds.filter((_, i) => i % 3 === 0) : c.tasks.kinds).item))()
    // And those of rule 7: whom a job trains, the next job and the results of pairs.
    const m = c.companions, whom = () => r.pick(m!.kinds).item, result = () => { const p = r.pick(m!.pairs), x = r.pick(p.results), held = s.pairs!.some(o => p.results.some(y => y.item === o.item)); return decide(join(x.item, held ? 0 : x.cost))() }
    const awake = m ? [() => decide(train(r.pick(c.tasks.kinds).item, whom()))(), () => decide(later(r.pick(c.tasks.kinds).item, r.chance(0.5) ? whom() : undefined))(), () => decide(later(r.pick(c.tasks.kinds.slice(0, 4)).item, whom()))(), result, result, result] : []
    // And those of rule 8: a place, and who leads it.
    const o = c.outposts, wide = o ? [0, 1, 2].map(() => () => { const p = r.pick(o.places); return decide(r.chance(0.7) ? camp(p.item, whom()) : send(p.item, whom()))() }) : []
    // And those of rule 9: the pair for the next universe, or for a wrong one now and then, and a heart.
    const u = c.universes, ids = u?.laws.map(l => l.item) ?? [], pairs = ids.flatMap((a, i) => ids.slice(i + 1).map((b): [string, string] => [a, b])), stars = u ? [0, 1, 2, 3, 4].map(i => () => i > 3 ? decide(heart(r.pick(ids)))() : decide(begins(r.pick(pairs), s.universes!.begun + (r.chance(0.85) ? 1 : r.upTo(3))))()) : []
    const e = r.pick<() => Event | undefined>([
      ...awake, ...wide, ...stars, () => gone(span), () => gone(span), start, start, start, start, decide({ kind: 'setAutoTasks', on: r.chance(0.5) }), () => decide(pick(r.pick(c.breakthroughs).item))(), buy(c.parts, 1 + r.upTo(4)), buy(c.upgrades, 1), buy(c.designs, 1), () => boost(span), () => priced(c, s, study(r.pick(c.research).feature), span),
      () => { const k = r.pick(open.length ? open : tree); return decide({ kind: 'learn', item: k.item, quotedInsights: k.cost })() }, decide({ kind: 'rebuild', skills: keep, quotedInsights: keep.reduce((n, i) => n + s.skills.find(k => k.item === i)!.cost, 0) }), decide({ kind: 'setOrders', orders: { parts: r.chance(0.5), upgrades: r.chance(0.5), designs: r.chance(0.5), reserveBps: r.pick([0, 5000, 9000]) } })
    ])() ?? wait(span), away = long && r.chance(0.7)
    return away ? [{ ...e, activity: 'away' } as Event, gone(span)] : [e, wait(span)]
  }
  get unsent() { return this.local.slice(this.sent) }
}

/** `GAMES=500 SEED=1` plays more of them. */
const { GAMES, SEED } = bindings as any
export const seeds = Array.from({ length: Number(GAMES || 12) }, (_, i) => i + Number(SEED || 1))
/** Where a game starts. Under rule 2 it starts close to Register or to Adder, so many games reach a stage while two histories differ. */
const starts: Record<string, (r: Dice) => Promise<Awaited<ReturnType<typeof pair>> & { catalog?: DesignsCatalog; catalog4?: SkillsCatalog; catalog5?: NetworksCatalog; grows?: boolean }>> = {
  'foundation.1': async () => pair(),
  'machines.1': async (r: Dice) => { await staff.publish(machines); return pair({ catalogId: 'machines.1', play: [wait(r.pick([800, 10_500]))] }) },
  'a save that moved': async (r: Dice) => { const p = await pair({ play: [active(r.pick([1300, 124_000]))] }); await staff.publish(machines); await migrate(p.phone, 'machines.1'); await p.ipad.sync(); return p },
  'machines.2': async r => { await staff.publish(designs); return pair({ catalogId: 'machines.2', play: [wait(r.pick([800, 60_000]))] }) },
  'machines.2 with everything in reach': async r => { await staff.publish(quick); return { ...await pair({ catalogId: 'machines.2', play: [wait(r.pick([700, 5500]))] }), catalog: quick } },
  'a machines.1 save that moved': async r => { await staff.publish(machines); const p = await pair({ catalogId: 'machines.1', play: [wait(r.pick([800, 10_500]))] }); await staff.publish(designs); await migrate(p.phone, 'machines.2'); await p.ipad.sync(); return p },
  'machines.3 with everything in reach': async r => { await staff.publish(quick4); return { ...await pair({ catalogId: 'machines.3', play: [wait(r.pick([400, 700, 1500]))] }), catalog4: quick4 } },
  'machines.3 with a machine that acts by itself': async r => {
    await staff.publish(quick4)
    return { ...await pair({ catalogId: 'machines.3', play: story<SkillsState>(quick4, undefined, [1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [200], [0, know('orders')], [0, know('autoclock')], [r.pick([1, 500])]).events }), catalog4: quick4 }
  },
  'a machines.2 save that moved to machines.3': async r => { await staff.publish(quick); const p = await pair({ catalogId: 'machines.2', play: [wait(r.pick([700, 5500]))] }); await staff.publish(quick4); await migrate(p.phone, 'machines.3'); await p.ipad.sync(); return { ...p, catalog4: quick4 } },
  'networks.1 with jobs': async r => {
    await staff.publish(quick5)
    return { ...await pair({ catalogId: 'networks.1', play: story<NetworksState>(quick5, undefined, [1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [700], [0, know('lanes')], ...r.chance(0.5) ? [[0, know('secondJob')] as Step] : [], ...r.chance(0.5) ? [[0, know('autoJobs')] as Step] : [], [0, know('orders')], [0, job('weather')], [r.pick([1, 700, 2600])]).events }), catalog5: quick5 }
  },
  'a machines.3 save that moved to networks.1': async r => {
    await staff.publish(quick4)
    const p = await pair({ catalogId: 'machines.3', play: story<SkillsState>(quick4, undefined, [1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [r.pick([400, 1200])]).events })
    await staff.publish(quick5)
    await migrate(p.phone, 'networks.1')
    return { ...p, catalog4: quick4, catalog5: quick5 } // The iPad has not heard of it.
  },
  'networks.1 near its first Breakthrough': async r => { await staff.publish(quick5); return { ...await pair({ catalogId: 'networks.1', play: story<NetworksState>(quick5, undefined, [1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [r.pick([3100, 3400])]).events }), catalog5: quick5 } },
  'networks.2 with jobs': async r => {
    await staff.publish(quick6)
    return { ...await pair({ catalogId: 'networks.2', play: story<NetworksState>(quick6, undefined, [1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [700], [0, know('lanes')], [0, know('secondJob')], ...r.chance(0.5) ? [[0, know('orders')] as Step] : [], [0, job('weather')], [r.pick([1, 700, 2600])]).events }), catalog5: quick6 }
  },
  'a networks.1 save that moved to networks.2': async r => {
    await staff.publish(quick5)
    const p = await pair({ catalogId: 'networks.1', play: story<NetworksState>(quick5, undefined, [1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [r.pick([400, 1200])]).events })
    await staff.publish(quick6)
    await migrate(p.phone, 'networks.2')
    return { ...p, catalog5: quick5, grows: true } // The iPad has not heard of it.
  },
  'awakening.1 with companions': async r => {
    await staff.publish(quick7)
    return { ...await pair({ catalogId: 'awakening.1', play: story<NetworksState>(quick7, undefined, [1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [r.pick([300, 700])], [0, know('lanes')], [0, know('secondJob')], ...r.chance(0.5) ? [[0, know('autoJobs')] as Step] : [[0, know('orders')] as Step], ...r.chance(0.5) ? [[0, join('coldRooms')] as Step] : [], [0, train('weather', 'frost')], [r.pick([1, 700, 2600])]).events }), catalog5: quick7 }
  },
  'a networks.2 save that moved to awakening.1': async r => {
    await staff.publish(quick6)
    const p = await pair({ catalogId: 'networks.2', play: story<NetworksState>(quick6, undefined, [1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [r.pick([400, 1200])], [0, know('lanes')], [0, job('weather')], [100]).events })
    await staff.publish(quick7)
    await migrate(p.phone, 'awakening.1')
    return { ...p, catalog5: quick6 } // The iPad has not heard of it.
  },
  'expansion.1 with outposts': async r => {
    await staff.publish(quick8)
    return { ...await pair({ catalogId: 'expansion.1', play: story<NetworksState>(quick8, undefined, [1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [r.pick([450, 900, 3300])], [0, know('lanes')], ...r.chance(0.5) ? [[0, know('autoJobs')] as Step] : [], ...r.chance(0.7) ? [[0, camp('orbit', 'frost')] as Step] : [], [0, train('weather', 'frost')], [r.pick([1, 700, 2600])]).events }), catalog5: quick8 }
  },
  'infinite.1 with universes': async r => {
    await staff.publish(quick9)
    return { ...await pair({ catalogId: 'infinite.1', play: story<NetworksState>(quick9, undefined, [1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [600], [0, begins(['lowGravity', 'twoSuns'], 1)], ...r.chance(0.5) ? [[0, know('lanes')] as Step, [0, know('autoJobs')] as Step] : [], ...r.chance(0.7) ? [[0, camp('orbit', 'frost')] as Step] : [], [r.pick([1, 160, 500, 900])]).events }), catalog5: quick9 }
  },
  'an expansion.1 save that moved to infinite.1': async r => {
    await staff.publish(quick8)
    const p = await pair({ catalogId: 'expansion.1', play: story<NetworksState>(quick8, undefined, [1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [r.pick([600, 1200])], [0, know('lanes')], [0, camp('orbit', 'dynamo')], [100]).events })
    await staff.publish(quick9)
    await migrate(p.phone, 'infinite.1')
    return { ...p, catalog5: quick8 } // The iPad has not heard of it.
  },
  'an awakening.1 save that moved to expansion.1': async r => {
    await staff.publish(quick7)
    const p = await pair({ catalogId: 'awakening.1', play: story<NetworksState>(quick7, undefined, [1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [r.pick([400, 1200])], [0, know('lanes')], [0, train('weather', 'dynamo')], [100]).events })
    await staff.publish(quick8)
    await migrate(p.phone, 'expansion.1')
    return { ...p, catalog5: quick7 } // The iPad has not heard of it.
  },
  'networks.2 near its first Breakthrough': async r => { await staff.publish(quick6); return { ...await pair({ catalogId: 'networks.2', play: story<NetworksState>(quick6, undefined, [1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [r.pick([3100, 3400])]).events }), catalog5: quick6 } }
}
/** The files random-play-1 to -3 share the starts, so that several cores play at once. */
export const startsOf = (file: 1 | 2 | 3) => Object.keys(starts).filter((_, i) => i % 3 === file - 1)
/** One game. The same purchase is never charged twice, time is never invented, and nothing ends in a server error. */
export async function game(rules: string, seed: number) {
  const r = dice(seed), { phone, ipad, catalog, catalog4, catalog5, grows } = await starts[rules]!(r), phones = [new Phone(phone, catalog, catalog4, catalog5), new Phone(ipad, catalog, catalog4, catalog5)], bought = new Map<string, { quotedCost: string; item: string; levels?: number | string }>()
  await phone.sync(); phones[0]!.adopt(phone.head)
  const origin = Date.parse(phone.head.anchor!) - phone.head.state.tick * 1000
  const owned = (s: any) => Number(s.cores) + Number(s.memory) + (s.designs ?? []).length + (s.upgrades ?? []).reduce((n: number, u: any) => n + u.level, 0), begun = owned(phone.head.state), given = (s: any) => Number(s.supplies ?? 0) + Number(s.links ?? 0), power = given(phone.head.state), starts5 = new Set<string>()
  // What the machine buys by itself is no decision, so under rule 4 it is only counted while nothing can order.
  let ordered = false, chosen = false, last: Position = phone.head.position
  const check = async () => {
    const { head } = await phone.sync(), s = head.state
    expect(Date.parse(head.anchor) - s.tick * 1000, 'time is neither invented nor lost').toBe(origin)
    expect(Date.parse(head.anchor)).toBeLessThanOrEqual(Date.now())
    expect(head.position.generation - last.generation || head.position.revision - last.revision, 'the position never goes back').toBeGreaterThanOrEqual(0)
    last = head.position
    if (s.stateVersion >= 4) {
      ordered ||= s.skills.some((k: { item: string }) => k.item === 'orders')
      expect(s.skills.reduce((n: number, k: { cost: number }) => n + k.cost, 0) + [...s.pairs ?? [], ...s.outposts ?? []].reduce((n: number, k: { cost: number }) => n + k.cost, 0), 'no Insight is spent twice').toBeLessThanOrEqual(s.insights)
      expect(new Set(s.skills.map((k: { item: string }) => k.item)).size).toBe(s.skills.length)
    }
    if (s.stateVersion >= 5) {
      const { running, finished } = s.tasks as NetworksState['tasks'], slots = 1 + (s.skills.some((k: { item: string }) => k.item === 'secondJob') ? 1 : 0)
      expect(running.filter(t => t.item !== 'harmony').length, 'no job without a slot').toBeLessThanOrEqual(slots + 1) // A rebuild lets a job end in a slot that is gone.
      expect(new Set(running.map(t => t.item)).size, 'no kind runs twice').toBe(running.length)
      expect(s.breakthroughs.length, 'one Breakthrough for each Challenge and each full star').toBeLessThanOrEqual(s.challengesDone.length + (s.universes?.full ?? 0))
      let accepted = 0
      for (const id of chosen ? [] : starts5) { const o = await phone.call('GET', `/v1/decisions/${id}`); if (o.body.status === 'accepted') accepted++; if (o.body.status === 'leftOut') expect(['locked', 'slotBusy']).toContain(o.body.reason) }
      expect(finished.reduce((n, k) => n + k.count, 0) + running.length, 'no accepted job is lost').toBeGreaterThanOrEqual(accepted)
    }
    if (s.stateVersion >= 7) expect(new Set(quick7.companions!.pairs.filter(p => p.results.some(x => s.pairs.some((o: { item: string }) => o.item === x.item))).map(p => p.item)).size, 'one result for each pair').toBe(s.pairs.length)
    if (s.stateVersion >= 8) for (const key of ['item', 'companion']) expect(new Set(s.outposts.map((o: any) => o[key])).size, `one outpost for each ${key}`).toBe(s.outposts.length)
    if (s.stateVersion >= 9) {
      const u = s.universes as NonNullable<NetworksState['universes']>, lines = u.stars.flatMap(x => [...x.lit, ...u.running.filter(w => w.star === x.star).map(w => w.laws)].map(l => `${x.star} ${l.join(' ')}`))
      expect(u.laws.reduce((n, l) => n + l.hearts, 0), 'one heart for each full star').toBeLessThanOrEqual(u.full); expect(u.begun - u.done, 'every universe runs or is done').toBe(u.running.length)
      if (!u.stars.some(x => x.begun > 15)) expect(new Set(lines).size, 'no line twice').toBe(lines.length)
    }
    if (chosen) return
    let accepted = 0, supplies = 0
    for (const [id, b] of bought) { const o = await phone.call('GET', `/v1/decisions/${id}`); if (o.status === 200 && o.body.status === 'accepted') { if (b.item === 'supply' || b.item === 'link') supplies += Number(b.levels); else accepted += Number(b.levels ?? 1); expect(o.body.price).toBe(b.quotedCost) } }
    // Parts bought before the move to fixed prices count many times after it.
    if (ordered || grows) return void expect(owned(s) - begun, 'no accepted purchase is lost').toBeGreaterThanOrEqual(accepted)
    expect(owned(s) - begun, 'every accepted purchase counts once').toBe(accepted)
    expect(given(s) - power, 'power supplies and links are bought or come with a stage').toBeGreaterThanOrEqual(supplies)
  }
  for (let turn = 0; turn < 14; turn++) {
    clock.advance(r.pick(catalog4 || catalog5 ? [0, 60, 600, 4000, 9000] : [0, 5, 60, 600]))
    const p = r.pick(phones), { d } = p
    for (let i = r.upTo(4); i >= 0; i--) p.play(r, r.pick([0, 3, 30, 300]))
    for (const e of p.local) if (e.action.kind === 'buy') bought.set(e.eventId, e.action); else if (e.action.kind === 'startTask') starts5.add(e.eventId)
    if (r.chance(0.25)) continue // Still offline.
    await d.sync()
    // The held version was replaced or shortened by a choice, so this phone continues from the chosen save.
    const held = p.held ? got(await d.call('GET', `/v1/replays/${p.held}`), 200) : undefined
    if (held?.status === 'archived' || held?.trimmedSeconds > 0) { p.adopt(d.head); continue }
    const events = p.unsent
    if (!events.length) continue
    const chunk = await d.chunk(events, { base: p.base.position, catalogId: p.base.catalog.catalogId }), first = await d.call('POST', '/v1/replays', chunk)
    if (r.chance(0.3)) await d.call('POST', '/v1/replays', chunk) // The reply was lost.
    const o = await d.settle(first)
    if (o.status === 'committed') p.adopt(o.head)
    else {
      expect(o.status).toBe('review')
      p.sent = p.local.length; p.held = o.uploadId
      if (r.chance(0.6)) {
        const c = await d.conflict(o.conflictId), choice = r.pick(c.choices as string[])
        const answer = await d.resolve(c, choice)
        expect([200, 202]).toContain(answer.status)
        if (choice === 'recheck') await d.finish(answer); else { chosen = true; await d.sync(); p.adopt(d.head) }
        for (const x of phones) if (r.chance(0.7) || x === p) { await x.d.sync(); if (!(await x.d.sync()).conflicts.length) x.adopt(x.d.head) }
      }
    }
    await check()
  }
  clock.advance(40_000)
  await eventually(async () => { await alarm(phone.profileId); return phone.sync() }, s => s.uploads.length === 0, 'all work settling')
  await check()
}
