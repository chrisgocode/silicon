import { applyD1Migrations, createExecutionContext, createScheduledController, env, reset, runDurableObjectAlarm, runInDurableObject, waitOnExecutionContext } from 'cloudflare:test'
import { afterEach, beforeEach, vi } from 'vitest'
import type { DesignsCatalog, DesignsState, Event as Foundation, MachinesCatalog, MachinesProposal, MachinesState, NetworksCatalog, NetworksEvent, NetworksState, SkillsCatalog, SkillsEvent, SkillsState, State } from '../../../engine/src/contract'
import { designs } from '../../../engine/test/designs-support'
import { shipped } from '../../../engine/test/fixed-support'
import { networks, skillOf as skillOf5 } from '../../../engine/test/networks-support'
import { skills, skillOf } from '../../../engine/test/skills-support'
import { begin, boost, inputOf, machines, take, wait, type MachinesEvent } from '../../../engine/test/machines-support'
import { foundation, inputFor, parse, bytes } from '../../../engine/test/support'
import { referenceEngine } from '../../../engine/test/reference'
import worker, { type Env } from '../../src/index'
import { api, eventually, got, secret, uid, type Options, type Reply } from './api'
import { download, identityToken, installProviders, outside, staffToken, type Download } from './providers'

export { active, away, buy, event, foundation, overclock, repeatOff, repeatOn, research, canonical } from '../../../engine/test/support'
export { act, at, begin, boost, gone, machines, planOff, planOn, take, wait } from '../../../engine/test/machines-support'
export { built, designs, done, edited, own } from '../../../engine/test/designs-support'
export { allOrders, edited as edited4, knows, learn, rebuild, setOrders, skillOf, skills } from '../../../engine/test/skills-support'
export { gentle } from '../../../engine/test/gentle-support'
export { fixed } from '../../../engine/test/fixed-support'
/** The published list of rule 7. */
export const awakening = shipped('awakening.1')
export { edited as edited5, networks, skillOf as skillOf5 } from '../../../engine/test/networks-support'
export * from './api'
export * from './providers'
/** A decision under any rules. */
export type Event = Foundation | MachinesEvent | SkillsEvent | NetworksEvent
export const bindings = env as unknown as Env

export const START = '2037-01-01T00:00:00.000Z'
export const clock = {
  set: (iso: string) => vi.setSystemTime(new Date(iso)),
  advance: (s: number) => vi.setSystemTime(Date.now() + s * 1000),
  iso: (offset = 0) => new Date(Date.now() + offset * 1000).toISOString()
}
/** Every test starts with empty storage, the current database schema and a fixed time. */
beforeEach(async () => {
  await reset()
  await applyD1Migrations(bindings.DB, (env as any).MIGRATIONS)
  vi.useFakeTimers({ toFake: ['Date'] }); clock.set(START); installProviders()
})
afterEach(() => { vi.restoreAllMocks(); vi.useRealTimers() })

/** What the independent calculator says a history is worth. */
export function expected(events: Foundation[], state?: State, catalog = foundation): State {
  const r = parse<any>(referenceEngine.evaluate(bytes(inputFor(events, { catalog, ...(state ? { state } : {}) }))))
  if (r.result !== 'complete') throw new Error(`The expected history is not legal: ${JSON.stringify(r)}`)
  return r.state
}
/** The same under rule 2. A version 1 state moves first. */
export function worth(events: MachinesEvent[], state?: MachinesState | State, catalog: MachinesCatalog = machines): MachinesState {
  const r = parse<any>(referenceEngine.evaluate(bytes(inputOf(events, { catalog, ...(state ? { state } : {}) }))))
  if (r.result !== 'complete') throw new Error(`The expected history is not legal: ${JSON.stringify(r)}`)
  return r.state
}
/** The same under rule 3. A state of an earlier version moves first. */
export function worth3(events: MachinesEvent[], state?: DesignsState | MachinesState | State, catalog: DesignsCatalog = designs) {
  return worth(events, state as never, catalog as never) as unknown as DesignsState
}
/** The same under rule 4. A state of an earlier version moves first. */
export function worth4(events: SkillsEvent[], state?: SkillsState | DesignsState | MachinesState | State, catalog: SkillsCatalog = skills) {
  return worth(events as never, state as never, catalog as never) as unknown as SkillsState
}
/** The same under rule 5. A state of an earlier version moves first. */
export function worth5(events: (NetworksEvent | MachinesEvent)[], state?: NetworksState | SkillsState | DesignsState | MachinesState | State, catalog: NetworksCatalog = networks) {
  return worth(events as never, state as never, catalog as never) as unknown as NetworksState
}
type Rules = MachinesCatalog | DesignsCatalog | SkillsCatalog | NetworksCatalog
/** From rule 5 on a number of levels is an amount, which JSON writes as text. */
const many = (catalog: Rules, levels: number | string) => catalog.ruleVersion >= 5 ? String(levels) : levels
/** A purchase or project at the price that the calculator gives for this state, or nothing if it is not on offer. */
export function priced(catalog: Rules, state: unknown, a: { kind: 'buy'; item: string; levels: number | string } | { kind: 'startResearch'; item: string }, after = 0): MachinesEvent | undefined {
  const q = parse<any>(referenceEngine.quote(bytes({ catalog, state, action: a.kind === 'buy' ? { kind: a.kind, item: a.item, levels: many(catalog, a.levels) } : { kind: a.kind, item: a.item } })))
  return !q.allowed ? undefined : a.kind === 'buy' ? take(a.item, many(catalog, a.levels) as number, q.price, after) : begin(a.item, q.price, after)
}
/** The seconds before a step, what is bought or decided, and whether the player was away until then. */
export type Step = [number, (MachinesProposal | SkillsEvent['action'] | NetworksEvent['action'])?, 'away'?]
/** Real decisions at the prices of the calculator. */
export function story<S extends { tick: number }>(catalog: Rules, from: S | undefined, ...steps: Step[]) {
  const on = (events: SkillsEvent[], state?: S) => worth(events as never, state as never, catalog as never) as unknown as S
  let state = from ?? on([])
  const events = steps.map(([after, action, activity = 'active' as const]): SkillsEvent => {
    const time: SkillsEvent = { ...wait(after), activity }, waited = on([time], state)
    let e: SkillsEvent = action && !['buy', 'startResearch', 'overclock'].includes(action.kind) ? { ...time, action: action as SkillsEvent['action'] } : time
    if (action?.kind === 'overclock') e = { ...boost(after), activity }
    if (action?.kind === 'buy' || action?.kind === 'startResearch') {
      const offer = priced(catalog, waited, action, after)
      if (!offer) throw new Error(`${action.item} is not on offer`)
      e = { ...offer, activity }
    }
    state = on([{ ...e, deltaSeconds: 0, activity: 'active' }], waited)
    return e
  })
  return { events: events as unknown as (S extends NetworksState ? NetworksEvent : SkillsEvent)[], state }
}
export const get = (item: string, levels = 1) => ({ kind: 'buy' as const, item, levels })
export const study = (item: string) => ({ kind: 'startResearch' as const, item })
/** Rule 3 with everything within reach in an hour, so that a short game can own every kind of entry. The last stage changes speed and prices. */
const nearby = <C extends DesignsCatalog>(original: C) => {
  const c = structuredClone(original)
  c.stages.forEach((s, i) => Object.assign(s, { operations: String(100 * 2 ** i), speed: 1, prices: 1 }))
  Object.assign(c.stages.at(-1)!, { operations: '60000', speed: 4, prices: 3 })
  for (const p of c.parts) p.baseCost = '1'
  for (const u of c.upgrades) Object.assign(u, { baseCost: '10', growth: 12 })
  for (const d of c.designs) { d.baseCost = '200'; for (const n of d.needs) n.count = Math.min(n.count, 3); if (d.grows) d.grows.every = 1 }
  for (const p of c.research) p.baseCost = '5'
  return c
}
export const quick = nearby(designs)
/** The same under rule 4, with every step but those of the last stage between the stages. Orders come after 1,800 seconds away and Overclock after 1,200. */
export const quick4: SkillsCatalog = (() => {
  const c = nearby(skills as SkillsCatalog & DesignsCatalog) as SkillsCatalog
  for (const s of c.stages) { const goal = Number(s.operations), gap = Math.floor((s.feature === 'server' ? 53_600 : goal) / 32); s.steps.forEach((x, i) => { x.operations = String(goal + gap * (i + 1)) }) }
  skillOf('orders', c).effects[0]!.bonus = 1800; skillOf('autoclock', c).effects[0]!.bonus = 2400; skillOf('rhythm', c).effects[0]!.bonus = 1800
  c.earlierGoals = quick.stages.map(({ feature, operations }) => ({ feature, operations }))
  return c
})()
/** The same under rule 5, up to Quantum Computer. The last stage changes speed and prices. The shortest job takes 2,400 seconds, and the Challenge needs about as long. */
export const quick5: NetworksCatalog = (() => {
  const c = structuredClone(networks), last = c.stages.at(-1)!
  c.stages.forEach((s, i) => { const goal = s === last ? 3_000_000 : 100 * 2 ** i, gap = Math.floor((s.feature === 'quantumComputer' ? 2_700_000 : goal) / 32); Object.assign(s, { operations: String(goal), speed: s === last ? 4 : 1, prices: s === last ? 3 : 1 }); s.steps.forEach((x, k) => { x.operations = String(goal + gap * (k + 1)) }) })
  const rate = c.parts[0]!.rate
  for (const p of c.parts) { p.baseCost = '1'; p.rate = Math.min(p.rate, rate) }
  for (const u of c.upgrades) Object.assign(u, { baseCost: '10', growth: 12 })
  for (const d of c.designs) { d.baseCost = '200'; for (const n of d.needs) if (BigInt(n.count) > 3n) n.count = '3'; for (const e of d.effects) if (e.grows) e.grows.every = 1 }
  for (const p of c.research) p.baseCost = '5'
  c.tasks.lengths.forEach((l, i) => { l.seconds = [2400, 3600, 7200][i]! })
  c.challenges[0]!.operations = '200000'
  skillOf5('orders', c).effects[0]!.bonus = 1800; skillOf5('autoclock', c).effects[0]!.bonus = 2400; skillOf5('rhythm', c).effects[0]!.bonus = 1800
  c.earlierGoals = quick.stages.map(({ feature, operations }) => ({ feature, operations }))
  return c
})()
/** Any list of rule 5 with fixed prices: no stage changes a price, and designs stand in the order of theirs. */
export const steady = (original: NetworksCatalog, catalogId = 'networks.2'): NetworksCatalog => {
  const c = { ...structuredClone(original), catalogId, ruleVersion: 6, stateVersion: 6 }
  for (const s of c.stages) s.prices = 1
  c.designs.sort((a, b) => a.baseCost.length - b.baseCost.length || (a.baseCost < b.baseCost ? -1 : Number(a.baseCost > b.baseCost)))
  return c
}
/** The quick list of rule 5 under rule 6. Its last stage changes speed alone. */
export const quick6 = steady(quick5)
/** Any list of rule 6 under rule 7, with the companions and jobs of awakening.1. The first one arrives with Edge Network, and all are there with Quantum Computer. */
export const woken = (original: NetworksCatalog, catalogId = 'awakening.1'): NetworksCatalog => {
  const c = { ...structuredClone(original), catalogId, ruleVersion: 7, stateVersion: 7 }, new7 = structuredClone(awakening)
  c.tasks.lengths.forEach((l, i) => { l.lessons = new7.tasks.lengths[i]!.lessons! })
  c.tasks.kinds.push(new7.tasks.kinds.find(k => k.by)!)
  const steps = ['edgeNetwork.1', 'edgeNetwork.1', 'edgeNetwork.3', 'edgeNetwork.4', 'computeGrid.1', 'computeGrid.2', 'computeGrid.4', 'quantumComputer.1', 'quantumComputer.1']
  c.companions = new7.companions!
  c.companions.kinds.forEach((k, i) => { k.from = steps[i]! })
  c.companions.pairs.find(p => p.item === 'echoChorus')!.results[0]!.effects[0]!.bonus = 5000 // Its jobs are shorter.
  return c
}
/** The quick list under rule 7. */
export const quick7 = woken(quick6)
/** The published list of rule 8. */
export const expansion = shipped('expansion.1')
/** Any list of rule 7 under rule 8, with the leaders and three of the places of expansion.1. The first one opens soon after Edge Network, when Dynamo and Frost are there. */
export const manned = (original: NetworksCatalog, catalogId = 'expansion.1'): NetworksCatalog => {
  const c = { ...structuredClone(original), catalogId, ruleVersion: 8, stateVersion: 8 }, new8 = structuredClone(expansion)
  c.companions!.kinds.forEach((k, i) => { k.leads = new8.companions!.kinds[i]!.leads! })
  c.outposts = { ...new8.outposts!, places: new8.outposts!.places.slice(0, 3).map((p, i) => ({ ...p, from: ['edgeNetwork.2', 'computeGrid.2', 'quantumComputer.1'][i]!, cost: 2 })), overclockFrom: 'computeGrid', layersFrom: 'quantumComputer' }
  return c
}
/** The quick list under rule 8. */
export const quick8 = manned(quick7)
/** The published list of rule 9. */
export const infinite = shipped('infinite.1')
/** Any list of rule 8 under rule 9, with the laws of infinite.1 and small universes. The first ones begin soon after Edge Network, the second place opens with Quantum Computer. */
export const starry = (original: NetworksCatalog, catalogId = 'infinite.1'): NetworksCatalog => {
  const c = { ...structuredClone(original), catalogId, ruleVersion: 9, stateVersion: 9, milestonesEvery: 5 }, new9 = structuredClone(infinite.universes!), opens: Record<string, string> = { giantAnimals: 'edgeNetwork.4', longNights: 'computeGrid.2', richGround: 'quantumComputer.1' }
  c.universes = {
    ...new9, places: ['edgeNetwork.2', 'quantumComputer.1'], gains: { first: 2, later: 2, full: 2 }, laws: new9.laws.map(l => ({ ...l, ...(opens[l.item] ? { from: opens[l.item]! } : {}) })),
    first: Array.from({ length: 24 }, (_, i): [number, number] => [2 ** (i % 10 + 1), 4 + 3 * Math.floor(i / 10)]), stars: [[1, 10], [1, 15]], after: [1, 5], shares: Array.from({ length: 15 }, (_, i) => 10_000 * 2 ** i)
  }
  return c
}
/** The quick list under rule 9. */
export const quick9 = starry(quick8)
/** The published list of rule 10. */
export const wide = shipped('tree.1')
/** Any list of rule 9 under rule 10, with the tree of tree.1 as far as this list has its branches. The new skills open soon after Edge Network and cost little, crowns open with Compute Grid. Steps from Edge Network on pay more than before. */
export const tall = (original: NetworksCatalog, catalogId = 'tree.1'): NetworksCatalog => {
  const c = { ...structuredClone(original), catalogId, ruleVersion: 10, stateVersion: 10 }, steps = c.stages.flatMap(s => [s, ...s.steps]), from = c.stages.slice(0, c.stages.findIndex(s => s.feature === 'edgeNetwork')).reduce((n, s) => n + 1 + s.steps.length, 0)
  c.earlierInsights = steps.map(s => s.insights); steps.slice(from).forEach(s => { s.insights += 10 })
  c.tasks.lengths.forEach((l, i) => { l.seconds = [3600, 5400, 10_800][i]! }); c.universes!.insights = { each: 2, full: 5 }; c.tasks.kinds.push(structuredClone(wide.tasks.kinds.at(-1)!))
  c.tree = structuredClone(wide.tree).flatMap(b => {
    const mine = c.tree.find(x => x.branch === b.branch), own = new Map(mine?.places.flat().map(s => [s.item, s]))
    if (!mine && !['companions', 'outposts'].includes(b.branch)) return []
    for (const [i, place] of b.places.entries()) b.places[i] = place.map(s => own.get(s.item) ?? { ...s, cost: s.levelBps ? 40 : Math.max(2, ...b.needs![i]!.flatMap(n => b.places[n - 1]!.map(x => x.cost))), from: s.levelBps ? 'computeGrid.1' : b.branch === 'companions' || b.branch === 'outposts' || i > 7 ? 'edgeNetwork.4' : 'edgeNetwork.1' })
    return [{ ...b, ...(mine?.from ? { from: mine.from } : b.from ? { from: 'edgeNetwork.4' } : {}) }]
  })
  const effect = (item: string) => c.tree.flatMap(b => b.places.flat()).find(s => s.item === item)!.effects[0]!
  effect('oldFriends').grows!.every = 2; effect('teamwork').grows!.most = 15_500
  return c
}
/** The quick list under rule 10. */
export const quick10 = tall(quick9)
/** The published list of rule 11. */
export const daily = shipped('daily.1')
/** Any list of rule 10 under rule 11, with the goals and prizes of daily.1 as far as this list has their steps. */
export const dated = (original: NetworksCatalog, catalogId = 'daily.1'): NetworksCatalog => {
  const c = { ...structuredClone(original), catalogId, ruleVersion: 11, stateVersion: 11 }, rules = structuredClone(daily.daily!), known = (id?: string) => c.stages.some(s => s.feature === id?.split('.')[0])
  c.daily = { ...rules, kinds: rules.kinds.map(({ until, ...k }) => ({ ...k, ...(known(until) ? { until } : {}), amounts: known(k.amounts[0]!.from) ? k.amounts.filter(a => known(a.from)) : [{ ...k.amounts[0]!, from: 'edgeNetwork.2' }] })) }
  return c
}
/** The quick list under rule 11. */
export const quick11 = dated(quick10)
/** The published list of rule 12. */
export const season = shipped('season.1')
/** Any list of rule 11 under rule 12, with the seasons of season.1. */
export const seasonal = (original: NetworksCatalog, catalogId = 'season.1'): NetworksCatalog => ({ ...structuredClone(original), catalogId, ruleVersion: 12, stateVersion: 12, pass: structuredClone(season.pass!) })
/** The quick list under rule 12. */
export const quick12 = seasonal(quick11)
/** The published list of rule 13. */
export const earning = shipped('season.2')
/** Any list of rule 12 under rule 13, with the XP of season.2 as far as this list has the steps. */
export const earned = (original: NetworksCatalog, catalogId = 'season.2'): NetworksCatalog => {
  const c = { ...structuredClone(original), catalogId, ruleVersion: 13, stateVersion: 13 }, rules = structuredClone(earning.pass!), known = (id?: string) => c.stages.some(s => s.feature === id?.split('.')[0] && Number(id.split('.')[1]) <= s.steps.length + 1)
  c.pass = { ...rules, gains: rules.gains!.map(({ until, ...g }) => ({ ...g, ...(known(until) ? { until } : {}), amounts: known(g.amounts[0]!.from) ? g.amounts.filter(a => known(a.from)) : [{ ...g.amounts[0]!, from: 'edgeNetwork.2' }] })) }
  return c
}
/** The quick list under rule 13. */
export const quick13 = earned(quick12)
export const begins = (laws: [string, string], number: number) => ({ kind: 'chooseUniverse' as const, laws, number })
export const heart = (item: string) => ({ kind: 'chooseHeart' as const, item })
export const camp = (item: string, companion: string, quotedInsights = 2) => ({ kind: 'openOutpost' as const, item, companion, quotedInsights })
export const send = (item: string, companion: string) => ({ kind: 'leadOutpost' as const, item, companion })
export const train = (item: string, companion: string) => ({ kind: 'startTask' as const, item, companion })
export const later = (item: string, companion?: string) => ({ kind: 'nextTask' as const, item, ...(companion ? { companion } : {}) })
export const join = (item: string, quotedInsights = 6) => ({ kind: 'choosePair' as const, item, quotedInsights })
/** Decisions of rules 4 to 6 as steps of a story. */
export const know = (item: string) => ({ kind: 'learn' as const, item, quotedInsights: skillOf5(item).cost })
export const job = (item: string) => ({ kind: 'startTask' as const, item })
export const automatic = (on: boolean) => ({ kind: 'setAutoTasks' as const, on })
export const pick = (item: string) => ({ kind: 'chooseBreakthrough' as const, item })
export const again = (...items: string[]) => ({ kind: 'rebuild' as const, skills: items, quotedInsights: items.reduce((sum, i) => sum + skillOf5(i).cost, 0) })
export const seconds = (events: Event[]) => events.reduce((n, e) => n + e.deltaSeconds, 0)
export const player = (profileId: string) => bindings.PLAYER.get(bindings.PLAYER.idFromName(profileId))
export const alarm = (profileId: string) => runDurableObjectAlarm(player(profileId))
export async function repairScan() {
  const context = createExecutionContext()
  await (worker as ExportedHandler<Env>).scheduled!(createScheduledController({ scheduledTime: new Date(Date.now()), cron: '* * * * *' }), bindings, context)
  await waitOnExecutionContext(context)
}
/** Everything stored for a player or in shared tables, as text. Used to prove what is not stored. */
export async function stored(profileId?: string) {
  const dump: string[] = []
  const tables = await bindings.DB.prepare(`select name from sqlite_master where type='table' and name not like '\\_cf%' escape '\\' and name not like 'sqlite%'`).all<{ name: string }>()
  for (const { name } of tables.results) dump.push(`${name} ${JSON.stringify((await bindings.DB.prepare(`select * from "${name}"`).all()).results)}`)
  if (profileId) dump.push(await runInDurableObject(player(profileId), (_object, state) => {
    const names = [...state.storage.sql.exec<{ name: string }>(`select name from sqlite_master where type='table' and name not like '\\_cf%' escape '\\' and name not like 'sqlite%'`)]
    return names.map(({ name }) => `${name} ${JSON.stringify([...state.storage.sql.exec(`select * from "${name}"`)], (_k, v) => v instanceof ArrayBuffer ? new TextDecoder().decode(v) : v)}`).join('\n')
  }))
  return dump.join('\n')
}
/** Destroys a player object's storage, as a platform failure would. */
export const damage = (profileId: string) => runInDurableObject(player(profileId), async (_object, state) => { await state.storage.deleteAlarm(); await state.storage.deleteAll() })

export interface Session { profileId: string; deviceId: string; sessionId: string; linked: boolean; accessToken: string; refreshToken: string; accessExpiresAt: string; refreshExpiresAt: string }
export interface Position { generation: number; revision: number; checkpointId: string }
export interface Checkpoint { position: Position; catalog: { catalogId: string; digest: string }; state: any; anchor?: string; nextSequence: number; streamId: string; proof: string }
export interface SendOptions { base?: Position; uploadId?: string; chunkIndex?: number; final?: boolean; sequence?: number; catalogId?: string; startedAt?: string | null; evidence?: Download | null; key?: string; first?: boolean }

export class Device {
  head!: Checkpoint; next = 1; subject?: string; installationId = uid('install'); downloaded = '2036-12-01T00:00:00Z'
  constructor(public session: Session, public name = 'Test iPhone') {}
  get profileId() { return this.session.profileId }

  static async guest(o: { name?: string; downloaded?: string; ip?: string; catalogId?: string } = {}) {
    const name = o.name ?? 'Test iPhone'
    const session = got(await api<Session>('POST', '/v1/guests', { ip: o.ip ?? uid('ip'), body: { deviceName: name, registrationSecret: secret(), catalogId: o.catalogId ?? 'foundation.1' } }), 201)
    const d = new Device(session, name)
    d.downloaded = o.downloaded ?? d.downloaded
    await d.sync()
    return d
  }
  static async signIn(subject: string, name = 'Test iPad') {
    const installationId = uid('install'), session = got(await api<Session>('POST', '/v1/apple/sign-in', { ip: uid('ip'), body: await appleProof(subject, 'signIn', { installationId, name }) }), 200)
    const d = new Device(session, name)
    d.installationId = installationId; d.subject = subject
    await d.sync()
    return d
  }
  /** Sends a request, and renews an expired access token first as the app does. A closed sign-in cannot renew, so it still gets 401. */
  async call<T = any>(method: string, path: string, body?: unknown, o: Options = {}) {
    if (Date.parse(this.session.accessExpiresAt) <= Date.now() && path !== '/v1/sessions/refresh') {
      const r = await api<Session>('POST', '/v1/sessions/refresh', { body: { refreshToken: this.session.refreshToken }, ip: uid('ip') })
      if (r.status === 200) this.session = r.body
    }
    return api<T>(method, path, { token: this.session.accessToken, ip: this.installationId, ...(body === undefined ? {} : { body }), ...o })
  }
  async sync() {
    const s = got(await this.call('GET', '/v1/sync', undefined, { headers: { 'Silicon-Build': '999999999' } }), 200)
    this.head = s.head; this.next = s.head.nextSequence
    return s
  }
  async link(subject: string) {
    this.session = got(await this.call<Session>('POST', '/v1/apple/link', await appleProof(subject, 'link', this)), 200)
    this.subject = subject
    return this
  }
  async chunk(events: Event[], o: SendOptions = {}) {
    const first = o.first ?? (this.head.position.revision === 0 && this.head.position.generation === 1 && !this.head.anchor && !o.chunkIndex)
    const from = o.sequence ?? this.next
    return {
      uploadId: o.uploadId ?? uid('upload'), base: o.base ?? this.head.position, catalogId: o.catalogId ?? this.head.catalog.catalogId, chunkIndex: o.chunkIndex ?? 0, final: o.final ?? true,
      events: events.map((e, i) => ({ ...e, sequence: from + i })),
      ...(first && o.evidence !== null ? await download(o.evidence ?? { downloaded: this.downloaded }) : {}),
      ...(first && o.startedAt !== null ? { startedAt: o.startedAt ?? clock.iso(-seconds(events)) } : {})
    }
  }
  async send(events: Event[], o: SendOptions = {}) { return this.call('POST', '/v1/replays', await this.chunk(events, o), o.key ? { key: o.key } : {}) }
  /** Waits for an accepted upload to be confirmed, held, sent to review or refused. */
  async settle(r: Reply) {
    if (r.status !== 200 && r.status !== 202) got(r, 200)
    const done = (b: any) => !['receiving', 'replaying'].includes(b.status)
    if (r.status === 200 || done(r.body)) return r.body
    return eventually(async () => { await alarm(this.profileId); return got(await this.call('GET', `/v1/replays/${r.body.uploadId}`), 200) }, done, 'the replay finishing', 200)
  }
  async upload(events: Event[], o: SendOptions = {}) {
    const outcome = await this.settle(await this.send(events, o))
    if (outcome.status === 'committed') { this.head = outcome.head; this.next = outcome.head.nextSequence }
    return outcome
  }
  /** A first upload without Apple's proof, counted from registration. */
  async uploadLimited(events: Event[]) {
    const outcome = await this.settle(await this.call('POST', '/v1/replays', { ...await this.chunk(events, { evidence: null }), limitToRegistration: true }))
    if (outcome.status === 'committed') { this.head = outcome.head; this.next = outcome.head.nextSequence }
    return outcome
  }
  /** Plays for real: the clock moves by the length of the history, and the server must confirm all of it. */
  async play(...events: Event[]) {
    clock.advance(seconds(events))
    const o = await this.upload(events)
    if (o.status !== 'committed') throw new Error(`expected a confirmed upload, got ${JSON.stringify(o).slice(0, 300)}`)
    return this.head
  }
  async conflict(id: string) {
    return eventually(async () => { await alarm(this.profileId); return got(await this.call('GET', `/v1/conflicts/${id}`), 200) }, c => !c.rechecking && c.choices.length > 0, 'a comparison to choose from', 100)
  }
  resolve(c: any, choice: string, changes: object = {}) { return this.call('POST', `/v1/conflicts/${c.conflictId}/resolve`, { comparisonId: c.comparisonId, expected: c.expected, choice, ...changes }) }
  async finish(r: Reply) {
    if (r.status !== 200 && r.status !== 202) got(r, 200)
    return eventually(async () => { await alarm(this.profileId); return got(await this.call('GET', `/v1/jobs/${r.body.jobId}`), 200) }, j => ['succeeded', 'failed', 'held'].includes(j.status), 'the job finishing', 200)
  }
}
export async function appleProof(subject: string, purpose: 'signIn' | 'link' | 'delete', o: { installationId?: string; name?: string; session?: Session; token?: Record<string, unknown>; signer?: 'apple' | 'stranger' } = {}) {
  const installationId = o.installationId ?? uid('install'), code = uid('code')
  const c = got(await api('POST', '/v1/apple/challenges', { ip: uid('ip'), body: { purpose, installationId }, ...(purpose === 'signIn' ? {} : { token: o.session?.accessToken }) }), 201)
  outside.codes.set(code, subject)
  return { challengeId: c.challengeId as string, identityToken: await identityToken(subject, c.nonce, o.token, o.signer), authorizationCode: code, installationId, deviceName: o.name ?? 'Test iPhone' }
}
/** Two devices on one linked account, both starting from the same confirmed save. */
export async function pair(o: { play?: Event[]; catalogId?: string } = {}) {
  const subject = uid('apple'), phone = await Device.guest({ name: 'Phone', ...(o.catalogId ? { catalogId: o.catalogId } : {}) })
  await phone.play(...(o.play ?? [{ eventId: uid('start'), deltaSeconds: 10, activity: 'active', action: { kind: 'wait' } }]))
  await phone.link(subject)
  const ipad = await Device.signIn(subject, 'iPad')
  return { phone, ipad, subject }
}

export const staff = {
  async call<T = any>(method: string, path: string, body?: unknown, o: Options & { claims?: Record<string, unknown> } = {}) {
    return api<T>(method, path, { ...(body === undefined ? {} : { body }), ...o, headers: { 'Cf-Access-Jwt-Assertion': await staffToken(o.claims), ...o.headers } })
  },
  confirm(p: { proposalId: string; digest: string; targetId: string }, changes: object = {}, o: Options & { claims?: Record<string, unknown> } = {}) {
    return staff.call('POST', `/ops/v1/proposals/${p.proposalId}/decision`, { digest: p.digest, confirmTargetId: p.targetId, decision: 'approve', reason: 'Approved in a test', ...changes }, o)
  },
  async apply(path: string, body: unknown) {
    const p = got(await staff.call('POST', path, body), 201), r = await staff.confirm(p)
    if (r.status !== 200 && r.status !== 202) got(r, 200)
    return p
  },
  async digest(catalog: unknown) {
    const { canonical } = await import('../../../engine/test/support')
    return Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(canonical(catalog)))), b => b.toString(16).padStart(2, '0')).join('')
  },
  async stage(catalog: any) { return staff.apply('/ops/v1/catalogs', { catalog, digest: await staff.digest(catalog), reason: 'Staged in a test' }) },
  async policy(operation: string, catalogId: string, expectedRevision?: number) {
    const revision = expectedRevision ?? got(await api('GET', '/v1/bootstrap?build=1'), 200).policyRevision
    return { catalogId, expectedRevision: revision, operation, reason: 'Changed in a test' }
  },
  async publish(catalog: any) { await staff.stage(catalog); return staff.apply('/ops/v1/policies', await staff.policy('activate', catalog.catalogId)) }
}
/** Asks for the active rules, as the app does without unsent decisions. */
export async function moved(d: Device, catalogId = 'foundation.2') {
  const digest = await staff.digest(got(await api('GET', `/v1/catalogs/${catalogId}`), 200))
  return d.call('POST', '/v1/migrations', { expected: d.head.position, target: { catalogId, digest } })
}
export async function migrate(d: Device, catalogId?: string) {
  const r = await moved(d, catalogId)
  if (r.status === 202) await d.finish(r); else got(r, 200)
  return (await d.sync()).head
}
/** A second catalog that existing saves can move to. */
export const second = (changes: object = {}) => ({ ...foundation, catalogId: 'foundation.2', coreBase: '50', ...changes })

/** Alerts are single-line JSON written to console.error with an "alert" name. */
export function alerts() {
  const seen: any[] = []
  vi.spyOn(console, 'error').mockImplementation((...args) => { for (const a of args) try { const o = JSON.parse(String(a)); if (o.alert) seen.push(o) } catch { /* not an alert */ } })
  return seen
}
/** Makes one binding fail until the returned function is called. */
export function outage(binding: 'ARCHIVE' | 'WORK' | 'DB' | 'PLAYER', ...methods: string[]) {
  const prototype = Object.getPrototypeOf(bindings[binding])
  const spies = methods.map(m => vi.spyOn(prototype, m).mockImplementation(() => { throw new Error(`${binding} is unavailable`) }))
  return () => spies.forEach(s => s.mockRestore())
}
const settings = { ...bindings }
afterEach(() => { Object.assign(bindings, settings) })
export const backups = async () => (await bindings.ARCHIVE.list()).objects
/** Lets queued work, alarms and the repair scan run until a condition holds, moving time forward a little each round. */
export async function workUntil<T>(profileId: string | undefined, read: () => Promise<T>, done: (value: T) => boolean, what: string, step = 30) {
  return eventually(async () => { if (profileId) await alarm(profileId).catch(() => false); await repairScan(); clock.advance(step); return read() }, done, what, 60)
}
export async function backedUp(d: Device, play: () => Promise<unknown>) {
  const before = (await backups()).length
  await play()
  await workUntil(d.profileId, backups, all => all.length > before, 'the backup copy', 5)
}
export const audit = async () => (await bindings.DB.prepare('select * from audit order by at').all<any>()).results
