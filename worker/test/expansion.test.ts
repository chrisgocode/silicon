import { describe, expect, test } from 'vitest'
import type { NetworksCatalog, NetworksState } from '../../engine/src/contract'
import { activate, live, offer } from './support/catalog-checks'
import { problems } from './support/contract'
import { Device, api, awakening, bindings, camp, canonical, clock, expansion, get, got, join, know, later, migrate, moved, pair, quick6, quick7, quick8, seconds, send, staff, story, study, train, uid, wait, worth5, type Event, type Step } from './support/world'

type Edit = (c: NetworksCatalog) => void
const near = (edit: Edit = () => {}, catalogId = 'expansion.1', from = quick8) => { const c = { ...structuredClone(from), catalogId }; edit(c); return c }
const posts = (c: NetworksCatalog) => c.outposts!, mate = (c: NetworksCatalog, id: string) => c.companions!.kinds.find(k => k.item === id)!, place = (c: NetworksCatalog, id: string) => posts(c).places.find(p => p.item === id)!
/** A machine with every part and Dynamo, Frost and Pulse, with six companions, or with all nine. */
const parts: Step[] = [[1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)]], edge: Step[] = [...parts, [500]], grid: Step[] = [...parts, [1100]], all: Step[] = [...parts, [3300]]
const tell = (base: NetworksState | undefined, ...steps: Step[]) => story<NetworksState>(quick8, base, ...steps)

describe('checking a list with outposts', () => {
  // @spec CAT-PUB-078
  test('expansion.1 is accepted, served byte for byte and follows awakening.1', async () => {
    const real = { ...expansion, minimumBuild: 1 }
    for (const c of [{ ...awakening, minimumBuild: 1 }, real]) await staff.publish(c)
    expect(await live()).toBe('expansion.1')
    expect(canonical(got(await api('GET', '/v1/catalogs/expansion.1'), 200))).toBe(canonical(real))
    expect(got(await activate(near(c => { c.minimumBuild = 1 }, 'awakening.2', awakening)), 409, 'conflict')).toMatchObject({ reason: 'noTestedMigration' })
  })
  const refused = async (edit: Edit, reason?: string, allowed: Edit = () => {}) => {
    clock.advance(10_000)
    got(await offer(near(allowed, 'expansion.8')), 201)
    const wrong = near(edit, 'expansion.9'), shape = problems('NetworksCatalog', wrong).length > 0, answer = got(await offer(wrong), shape ? 400 : 422, shape ? 'badInput' : 'illegalAction')
    if (reason) expect(answer).toMatchObject({ reason })
  }
  // @spec CAT-PUB-078
  test('it meets the checks of companions and fixed prices', async () => {
    await refused(c => { c.designs[0]!.baseCost = '201' }, 'unorderedDesigns')
    await refused(c => { mate(c, 'frost').from = 'edgeNetwork.6' }, 'unknownStep')
    await refused(c => { delete c.companions })
  })
  // @spec CAT-PUB-079
  test('outposts and leaders belong to rule 8, and only a Breakthrough makes outposts stronger', async () => {
    await refused(c => { delete c.outposts }, 'wrongShape'); await refused(c => { delete mate(c, 'echo').leads }, 'wrongShape')
    const old = (edit: Edit, id: string) => offer(near(edit, id, quick7))
    for (const [i, edit] of ([c => { c.outposts = quick8.outposts! }, c => { mate(c, 'dynamo').leads = [{ raises: 'production', bonus: 1 }] }, c => { c.breakthroughs[0]!.effects[0]!.raises = 'outposts' }] as Edit[]).entries()) expect(got(await old(edit, `awakening.${i + 20}`), 422, 'illegalAction')).toMatchObject({ reason: i === 2 ? 'reusedId' : 'wrongShape' })
    for (const edit of [c => { mate(c, 'dynamo').effects[0]!.raises = 'outposts' }, c => { c.designs[0]!.effects[0]!.raises = 'outposts' }, c => { c.companions!.pairs[0]!.results[0]!.effects[0]!.raises = 'outposts' }] as Edit[]) await refused(edit)
    got(await offer(near(c => { c.breakthroughs.push({ item: 'wideRoads', name: 'Wide roads', from: 'firstThought', effects: [{ raises: 'outposts', bonus: 2000 }] }) }, 'expansion.10')), 201)
  })
  // @spec CAT-PUB-080
  test('places have IDs of their own and open in their order with a step that pays for them', async () => {
    await refused(c => { place(c, 'moon').item = 'copper' }); await refused(c => { place(c, 'moon').item = 'adder' }); await refused(c => { place(c, 'moon').item = 'orbit' })
    await refused(c => { place(c, 'moon').from = 'edgeNetwork.6' }, 'unknownStep'); await refused(c => { place(c, 'moon').from = 'edgeNetwork.1' }, 'unorderedPlaces'); await refused(c => { place(c, 'orbit').from = 'dataCenter.5' }, 'unorderedPlaces')
    const pays = quick8.stages.find(s => s.feature === 'quantumComputer')!.insights, cost = (n: number): Edit => c => { place(c, 'sun').cost = n }; await refused(cost(pays + 1), 'unpayablePlace', cost(pays))
    const many = (n: number): Edit => c => { posts(c).places = Array.from({ length: n }, (_, i) => ({ ...place(quick8, 'orbit'), item: `site${i}` })) }; await refused(many(10), 'fewLeaders', many(9))
  })
  // @spec CAT-PUB-081
  test('a later layer takes a day or longer and has one climb more', async () => {
    const day = (n: number): Edit => c => { posts(c).layer = posts(c).layer.map((_, i) => i ? 60 : n - 60 * (posts(c).layer.length - 1)) }
    await refused(day(86_399), 'shortLayer', day(86_400)); await refused(c => { posts(c).layer.pop() }, 'shortLayer'); await refused(c => { posts(c).climbs[0] = 0 }); await refused(c => { posts(c).layersFrom = 'nowhere' }, 'unknownStage')
  })
  // @spec CAT-PUB-082
  test('a leader raises only what can grow without an end', async () => {
    for (const raises of ['partPrices', 'researchTime', 'taskWork', 'overclockLength', 'companions', 'outposts', 'taskSlots'] as const) await refused(c => { mate(c, 'dynamo').leads![0]!.raises = raises })
    await refused(c => { mate(c, 'dynamo').leads![0]!.raises = 'ownTask' }, 'wrongEffect', c => { mate(c, 'dynamo').leads![0]!.raises = 'taskPay' }); await refused(c => { mate(c, 'dynamo').leads![0]!.grows = { with: 'coolers', every: 1 } })
  })
})

describe('replacing a list with outposts', () => {
  const next = (edit: Edit) => near(edit, 'expansion.2')
  // @spec CAT-PUB-083
  test.each<[string, Edit]>([
    ['without a place', c => { posts(c).places.pop() }], ['with another step for one', c => { place(c, 'sun').from = 'quantumComputer.2' }], ['with a climb less', c => { posts(c).climbs.pop(); posts(c).layer.pop() }], ['with a longer climb', c => { posts(c).climbs[3]!++ }], ['with a longer climb in later layers', c => { posts(c).layer[3]!++ }],
    ['with smaller pushes', c => { posts(c).pushBps-- }], ['with later layers', c => { c.stages.push({ ...structuredClone(c.stages.at(-1)!), feature: 'artificialIntelligence', operations: '9000000', steps: [] }); posts(c).layersFrom = 'artificialIntelligence' }], ['in which Overclock counts later', c => { posts(c).overclockFrom = 'quantumComputer' }],
    ['with a weaker leader', c => { mate(c, 'echo').leads![0]!.bonus-- }], ['with a leader for something else', c => { mate(c, 'echo').leads![0]!.raises = 'cycles' }]
  ])('a list %s cannot go live', async (_name, edit) => { await staff.publish(quick8); got(await activate(next(edit)), 409, 'conflict'); expect(await live()).toBe('expansion.1') })
  // @spec CAT-PUB-083
  test('another share or cost, quicker climbs and one more place can go live', async () => {
    await staff.publish(quick8)
    await staff.publish(next(c => { place(c, 'orbit').bonus--; place(c, 'moon').cost = 1; posts(c).climbs[8]!--; posts(c).pushBps++; mate(c, 'echo').leads![0]!.bonus++; posts(c).places.push({ ...place(c, 'sun'), item: 'jupiter', name: 'Jupiter' }) }))
    expect(await live()).toBe('expansion.2')
  })
})

describe('moving a save to outposts', () => {
  const busy: Step[] = [...all, [1, know('labs')], [1, know('lanes')], [1, know('secondJob')], [1, train('weather', 'frost')], [1, later('proteins', 'echo')], [1, join('coldRooms')], [1, study('pipelining')], [1, { kind: 'planOn', order: ['parallelism'], ceiling: '5' }], [5]]
  // Pins: entering rule 8 from rule 7 changes nothing the machine has (economy, Entering rule 8).
  // @spec CAT-MIG-038, CAT-MIG-001, MCH-MIG-001
  test('a save of awakening.1 moves to expansion.1, loses nothing and takes no time', async () => {
    await staff.publish(quick7)
    const d = await Device.guest({ catalogId: 'awakening.1' }), s = (await d.play(...story<NetworksState>(quick7, undefined, ...busy).events)).state as NetworksState, before = d.head
    await staff.publish(quick8)
    const head = await migrate(d, 'expansion.1'), is = head.state as NetworksState
    expect(head).toMatchObject({ catalog: { catalogId: 'expansion.1' }, anchor: before.anchor })
    expect(is).toEqual({ ...s, stateVersion: 8, outposts: [], spareSeconds: 0, leaderChange: false }); expect(is).toEqual(worth5([], s, quick8))
    expect((await d.play(...tell(is, [5, camp('orbit', 'echo')], [400]).events)).state).toMatchObject({ outposts: [{ item: 'orbit', companion: 'echo' }] })
  })
  // @spec CAT-MIG-038
  test('a save of fixed prices moves straight to it and meets its companions', async () => {
    await staff.publish(quick6)
    const d = await Device.guest({ catalogId: 'networks.2' }), s = (await d.play(...story<NetworksState>(quick6, undefined, ...all).events)).state as NetworksState
    await staff.publish(quick8)
    const { state } = await migrate(d, 'expansion.1'); expect(state).toEqual(worth5([], s, quick8)); expect(state).toMatchObject({ stateVersion: 8, outposts: [], tick: s.tick }); expect((state as NetworksState).companions!.length).toBeGreaterThan(4)
  })
  // @spec CAT-MIG-039
  test('between two lists with outposts everything about them stays', async () => {
    await staff.publish(quick8)
    const d = await Device.guest({ catalogId: 'expansion.1' }), s = (await d.play(...tell(undefined, ...grid, [1, camp('orbit', 'dynamo')], [1, camp('moon', 'frost')], [1, train('weather', 'frost')], [900]).events)).state as NetworksState
    expect(s.outposts).toHaveLength(2); const c = near(c => { place(c, 'orbit').bonus = 1500 }, 'expansion.2'); await staff.publish(c)
    const { state } = await migrate(d, 'expansion.2'); expect(state).toEqual({ ...s, outposts: s.outposts!.map(o => o.item === 'orbit' ? { ...o, bonus: 1500 } : o) })
  })
  // @spec CAT-MIG-012, CAT-PUB-005, MCH-POS-009
  test('an app that cannot read it is told which build it needs', async () => {
    bindings.RELEASED_BUILD = '8'
    await staff.publish(quick7); await staff.publish(near(c => { c.minimumBuild = 8 }))
    const d = await Device.guest({ catalogId: 'expansion.1' }), sync = (build: string) => d.call('GET', '/v1/sync', undefined, { headers: { 'Silicon-Build': build } })
    expect(got(await sync('7'), 409, 'unsupportedVersion')).toMatchObject({ requiredBuild: 8 }); expect(got(await sync('8'), 200).head.state.stateVersion).toBe(8)
    await staff.apply('/ops/v1/policies', await staff.policy('rollback', 'awakening.1')); got(await moved(d, 'awakening.1'), 409, 'unsupportedVersion')
  })
  // @spec MCH-MERGE-029, MCH-UP-021
  test('decisions that were made offline under awakening.1 still count after the move', async () => {
    await staff.publish(quick7)
    const d = await Device.guest({ catalogId: 'awakening.1' }), s = (await d.play(...story<NetworksState>(quick7, undefined, ...busy).events)).state as NetworksState, base = { ...d.head }, more = story<NetworksState>(quick7, s, [60, get('core', 3)], [5])
    await staff.publish(quick8); clock.advance(seconds(more.events)); await migrate(d, 'expansion.1')
    const o = await d.settle(await d.call('POST', '/v1/replays', await d.chunk(more.events, { base: base.position, catalogId: 'awakening.1', uploadId: uid('late') })))
    expect(o.status).toBe('committed'); expect((await d.sync()).head.state).toEqual(worth5([], more.state, quick8))
  })
})

describe('two devices with outposts', () => {
  /** Both devices play from one save. The iPad's version arrives second. */
  async function diverge(phone: Step[], ipad: Step[], start: Step[]) {
    await staff.publish(quick8)
    const p = await pair({ catalogId: 'expansion.1', play: tell(undefined, ...start).events }), base: NetworksState = p.phone.head.state
    clock.advance(20_000)
    const mine = tell(base, ...phone).events, theirs = tell(base, ...ipad).events, first = await p.phone.upload(mine); expect(first.status).toBe('committed')
    return { ...p, base, mine, theirs, outcome: await p.ipad.upload(theirs) }
  }
  const nameless = (s: any): unknown => JSON.parse(JSON.stringify(s, (k, v) => k === 'startId' && !String(v).startsWith('own.') ? '' : v))
  /** The combined save is worth the same as that history, whose decisions have other IDs. */
  const combined = (outcome: any, base: NetworksState, ...steps: Step[]) => { expect(outcome.status).toBe('committed'); expect(nameless(outcome.head.state)).toEqual(nameless(tell(base, ...steps).state)) }
  const receipt = async (d: Device, e: Event) => got(await d.call('GET', `/v1/decisions/${e.eventId}`), 200)

  // @spec MCH-MERGE-034
  test('climbs and pushes that come at other times are not a conflict', async () => {
    // Together the machine is faster, so the job ends sooner and pushes the outpost at another time.
    const start: Step[] = [...edge, [0, know('lanes')], [0, camp('orbit', 'frost')], [0, train('weather', 'frost')]], { outcome, base, ipad } = await diverge([[5, get('core', 40)], [3000]], [[8, get('memory', 40)], [2990]], start)
    combined(outcome, base, [5, get('core', 40)], [3, get('memory', 40)], [2997]); expect((outcome.head.state as NetworksState).outposts![0]!.climbed).toBeGreaterThan(6); expect((await ipad.sync()).conflicts).toEqual([])
  })
  // @spec MCH-MERGE-035, MCH-MERGE-026
  test.each<[string, Step, Step, string]>([['the same place', [5, camp('orbit', 'dynamo')], [8, camp('orbit', 'frost')], 'maxLevel'], ['the same leader', [5, camp('orbit', 'dynamo')], [8, camp('moon', 'dynamo')], 'locked']])('%s on both devices is paid once, and the earlier opening stays', async (_name, one, other, reason) => {
    const { outcome, base, ipad, theirs } = await diverge([one, [20, know('dense')]], [other, [9, know('longBurst')], [2]], grid)
    combined(outcome, base, one, [12, know('longBurst')], [8, know('dense')])
    expect(outcome.head.state.outposts).toMatchObject([{ item: 'orbit', companion: 'dynamo', cost: 2 }]); expect(await receipt(ipad, theirs[0]!)).toMatchObject({ status: 'leftOut', reason }); expect((await ipad.sync()).conflicts).toEqual([])
  })
  // @spec MCH-MERGE-035
  test('different places with different leaders are both kept', async () => {
    const { outcome, base } = await diverge([[5, camp('orbit', 'dynamo')], [40]], [[8, camp('moon', 'frost')], [30]], grid); combined(outcome, base, [5, camp('orbit', 'dynamo')], [3, camp('moon', 'frost')], [37]); expect(outcome.head.state.outposts).toHaveLength(2)
  })
  // @spec MCH-MERGE-036, MCH-MERGE-026
  test.each<[string, string, string]>([['another leader', 'pulse', 'locked'], ['the same leader', 'frost', 'maxLevel']])('one free change on both devices counts once: %s', async (_name, other) => {
    // Quantum Computer makes the change free.
    const start: Step[] = [...edge, [0, camp('orbit', 'dynamo')], [2900]], { outcome, base, ipad, theirs } = await diverge([[5, send('orbit', 'frost')], [40]], [[8, send('orbit', other)], [9, get('core')], [3]], start)
    expect(base.leaderChange).toBe(true); combined(outcome, base, [5, send('orbit', 'frost')], [12, get('core')], [28]); expect(outcome.head.state).toMatchObject({ leaderChange: false, outposts: [{ companion: 'frost' }] }); expect(await receipt(ipad, theirs[0]!)).toMatchObject({ status: 'leftOut' })
  })
  // @spec MCH-RUN-005
  test('an absence with climbs is worth the same when the server works in slices', async () => {
    await staff.publish(quick8)
    const d = await Device.guest({ catalogId: 'expansion.1' }), t = tell(undefined, ...all, [0, know('lanes')], [0, know('autoJobs')], [0, camp('orbit', 'dynamo')], [0, camp('moon', 'chorus')], [0, camp('sun', 'echo')], [170_000, undefined, 'away'], [50_000, undefined, 'away'])
    expect((await d.play(...t.events)).state).toEqual(t.state); expect((t.state as NetworksState).outposts!.every(o => o.climbed > 9)).toBe(true)
  })
})
