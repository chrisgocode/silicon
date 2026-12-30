import { describe, expect, test } from 'vitest'
import type { NetworksCatalog, NetworksState } from '../../engine/src/contract'
import { activate, live, offer } from './support/catalog-checks'
import { problems } from './support/contract'
import { Device, api, awakening, bindings, canonical, clock, fixed, gentle, get, got, job, join, know, later, migrate, moved, networks, pair, pick, quick5, quick6, quick7, seconds, staff, steady, story, study, train, uid, wait, woken, worth5, type Event, type Step } from './support/world'

type Edit = (c: NetworksCatalog) => void
const near = (edit: Edit = () => {}, catalogId = 'awakening.1', from = quick7) => { const c = { ...structuredClone(from), catalogId }; edit(c); return c }
const mates = (c: NetworksCatalog) => c.companions!, mate = (c: NetworksCatalog, id: string) => mates(c).kinds.find(k => k.item === id)!, two = (c: NetworksCatalog, id: string) => mates(c).pairs.find(p => p.item === id)!
/** A machine with every part and Dynamo, Frost, Pulse and Hunch, or with Chorus and Quirk as well, or with all nine and the first Challenge done. */
const parts: Step[] = [[1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)]], edge: Step[] = [...parts, [300]], grid: Step[] = [...parts, [700]], thought: Step[] = [...parts, [3300]]
const tell = (base: NetworksState | undefined, ...steps: Step[]) => story<NetworksState>(quick7, base, ...steps)

describe('checking a list with companions', () => {
  // @spec CAT-PUB-070
  test('awakening.1 is accepted, served byte for byte and follows networks.2 and the lists before it', async () => {
    const real = { ...awakening, minimumBuild: 1 }
    for (const c of [gentle, networks, { ...fixed, minimumBuild: 1 }, real]) await staff.publish(c)
    expect(await live()).toBe('awakening.1')
    expect(canonical(got(await api('GET', '/v1/catalogs/awakening.1'), 200))).toBe(canonical(real))
    expect(got(await activate(near(c => { c.minimumBuild = 1 }, 'networks.3', fixed)), 409, 'conflict')).toMatchObject({ reason: 'noTestedMigration' })
  })
  const refused = async (edit: Edit, reason?: string, allowed: Edit = () => {}) => {
    clock.advance(10_000)
    got(await offer(near(allowed, 'awakening.8')), 201)
    const wrong = near(edit, 'awakening.9'), shape = problems('NetworksCatalog', wrong).length > 0, answer = got(await offer(wrong), shape ? 400 : 422, shape ? 'badInput' : 'illegalAction')
    if (reason) expect(answer).toMatchObject({ reason })
  }
  // @spec CAT-PUB-070, CAT-PUB-068
  test('prices and designs follow the checks of fixed prices', async () => {
    await refused(c => { Object.assign(c.stages[9]!, { speed: 5, prices: 2 }) }, 'risingPrices', c => { c.stages[9]!.speed = 5 })
    await refused(c => { c.designs[0]!.baseCost = '201' }, 'unorderedDesigns')
  })
  // @spec CAT-PUB-070, CAT-PUB-021, CAT-PUB-054, CAT-PUB-053
  test('results count for discounts and for the shortest job, and the job of a companion does not fill a slot', async () => {
    await refused(c => { two(c, 'dynamoAtlas').results[0]!.effects[0]!.bonus = 9000 }, 'largeDiscount', c => { two(c, 'dynamoAtlas').results[0]!.effects[0]!.bonus = 8999 })
    // 2,400 seconds at twice the speed of Overclock, twice and twice again through a skill and a Breakthrough.
    await refused(c => { two(c, 'echoChorus').results[0]!.effects[0]!.bonus = 5001 }, 'shortTask', c => { two(c, 'echoChorus').results[0]!.effects[0]!.bonus = 5000 })
    const only = (n: number) => (c: NetworksCatalog) => { let left = n; c.tasks.kinds = c.tasks.kinds.filter(k => k.length !== 'medium' || k.by || left-- > 0) }
    await refused(only(1), 'idleSlot', only(2))
  })
  // @spec CAT-PUB-071
  test.each<[string, Edit]>([
    ['companion', c => { mate(c, 'dynamo').item = 'copper' }], ['pair', c => { two(c, 'pulseFrost').item = 'weather' }], ['result', c => { two(c, 'pulseFrost').results[0]!.item = 'photonic' }],
    ['companion like a pair', c => { mate(c, 'void').item = 'hunchQuirk' }], ['result like another', c => { two(c, 'pulseFrost').results[0]!.item = 'encore' }], ['companion like a stage', c => { mate(c, 'void').item = 'adder' }], ['companion that was a result', c => { mate(c, 'void').item = 'coldRooms'; two(c, 'pulseFrost').results[1]!.item = 'colder' }]
  ])('a %s with an ID that is taken is refused', async (_name, edit) => refused(edit))
  // @spec CAT-PUB-072
  test('companions arrive in their order, with steps that exist, once jobs are open', async () => {
    await refused(c => { mate(c, 'frost').from = 'edgeNetwork.6' }, 'unknownStep')
    await refused(c => { mate(c, 'pulse').from = 'computeGrid.2' }, 'unorderedCompanions')
    await refused(c => { mate(c, 'dynamo').from = 'dataCenter.5' }, 'unorderedCompanions')
  })
  // @spec CAT-PUB-073
  test('only companions, results and Breakthroughs use the new words, and no companion makes companions stronger', async () => {
    for (const raises of ['overclockLabs', 'ownTask', 'refunds', 'companions'] as const) {
      await refused(c => { c.designs[0]!.effects[0]!.raises = raises }); await refused(c => { c.tree[0]!.places[0]![0]!.effects[0]!.raises = raises }); await refused(c => { c.upgrades[0]!.raises = raises as never })
    }
    for (const grows of ['coolers', 'running', 'newDesigns', 'newSteps'] as const) { await refused(c => { c.designs[0]!.effects[0]!.grows = { with: grows, every: 1 } }); await refused(c => { c.tree[0]!.places[0]![0]!.effects[0]!.grows = { with: grows, every: 1 } }) }
    for (const raises of ['taskSlots', 'autoTasks', 'labs', 'projects', 'doublings', 'levels', 'orders', 'autoOverclock'] as const) await refused(c => { mate(c, 'dynamo').effects[0]!.raises = raises })
    await refused(c => { mates(c).kinds.push({ ...mate(c, 'void'), item: 'spark', effects: [{ raises: 'companions', bonus: 500 }] }) }, 'wrongEffect', c => { mates(c).kinds.push({ ...mate(c, 'void'), item: 'spark' }) })
    got(await offer(near(c => { c.breakthroughs[0]!.effects = [{ raises: 'companions', bonus: 5000 }, { raises: 'production', bonus: 50, grows: { with: 'newSteps', every: 1 } }]; c.breakthroughs[0]!.item = 'sharedMinds' }, 'awakening.10')), 201)
  })
  // @spec CAT-PUB-073, CAT-PUB-069
  test('nothing of rule 7 stands in a list of rule 6, and nothing of it is missing under rule 7', async () => {
    const six = (edit: Edit, id: string) => offer(near(edit, id, quick6))
    for (const [i, edit] of ([c => { c.companions = quick7.companions! }, c => { c.tasks.lengths.forEach(l => { l.lessons = 2 }) }, c => { c.tasks.kinds[0]!.by = 'chorus' }, c => { c.breakthroughs[0]!.effects[0]!.raises = 'companions' }] as Edit[]).entries()) got(await six(edit, `networks.${i + 20}`), 422, 'illegalAction')
    await refused(c => { delete c.companions }, 'wrongShape')
    await refused(c => { delete c.tasks.lengths[1]!.lessons }, 'wrongShape')
  })
  // @spec CAT-PUB-074
  test('a companion with a job of its own has exactly one, and no other companion has any', async () => {
    const own = (c: NetworksCatalog) => c.tasks.kinds.find(k => k.by)!
    await refused(c => { c.tasks.kinds = c.tasks.kinds.filter(k => !k.by) }, 'wrongOwner')
    await refused(c => { c.tasks.kinds.push({ ...own(c), item: 'melody' }) }, 'wrongOwner')
    await refused(c => { c.tasks.kinds.push({ ...own(c), item: 'melody', by: 'dynamo' }) }, 'wrongOwner')
    await refused(c => { c.tasks.kinds.push({ ...own(c), item: 'melody', by: 'nobody' }) }, 'wrongOwner')
  })
  // @spec CAT-PUB-075
  test('a pair has two companions of its own and two results that can be paid', async () => {
    const third = (...companions: string[]) => (c: NetworksCatalog) => { const [a, b] = two(c, 'pulseFrost').results; mates(c).kinds.push({ ...mate(c, 'void'), item: 'spark' }); mates(c).pairs.push({ item: 'other', companions, results: [{ ...a!, item: 'one', cost: 1 }, { ...b!, item: 'two', cost: 1 }] }) }
    for (const wrong of [['void', 'void'], ['void', 'nobody'], ['void', 'dynamo']]) await refused(third(...wrong), 'wrongPair', third('void', 'spark'))
    await refused(c => { two(c, 'pulseFrost').results.pop() })
    await refused(c => { mate(c, 'dynamo').effects[0]!.bonus = 0 }); await refused(c => { two(c, 'pulseFrost').results[0]!.effects[0]!.bonus = 0 })
    const paid = quick7.stages.slice(9).flatMap(s => [s, ...s.steps]).reduce((n, s) => n + s.insights, 0), cost = (n: number) => (c: NetworksCatalog) => { two(c, 'pulseFrost').results[1]!.cost = n }
    await refused(cost(paid - 17), 'unpayablePair', cost(paid - 18))
  })
})

describe('replacing a list with companions', () => {
  /** With companions, a pair and a job whose meaning only the list before knows, not the server. */
  const base = near(c => {
    const at = { from: 'quantumComputer.2' }, [warm, cold] = two(c, 'pulseFrost').results
    mates(c).kinds.push({ ...at, item: 'spark', name: 'Spark', effects: [{ raises: 'production', bonus: 500 }] }, { ...at, item: 'ember', name: 'Ember', effects: [{ raises: 'production', bonus: 50, grows: { with: 'coolers', every: 1 } }] }, { ...at, item: 'flint', name: 'Flint', effects: [{ raises: 'ownTask', bonus: 500 }] }, { ...at, item: 'ash', name: 'Ash', effects: [{ raises: 'ownTask', bonus: 500 }] })
    mates(c).pairs.push({ item: 'fire', companions: ['spark', 'ember'], results: [{ ...structuredClone(warm!), item: 'glow', cost: 1 }, { ...structuredClone(cold!), item: 'flare', cost: 1 }] })
    for (const [item, by] of [['melody', 'flint'], ['rhyme', 'ash']]) c.tasks.kinds.push({ ...c.tasks.kinds.find(k => k.by)!, item: item!, by: by! })
  }), next = (edit: Edit) => near(edit, 'awakening.2', base)
  // @spec CAT-PUB-076
  test.each<[string, Edit]>([
    ['without a pair', c => { mates(c).pairs.pop() }], ['with another step for one', c => { mate(c, 'spark').from = 'quantumComputer.1' }], ['without a companion', c => { mates(c).kinds = mates(c).kinds.filter(k => k.item !== 'ash'); c.tasks.kinds.pop() }],
    ['in which one does something else', c => { mate(c, 'spark').effects[0]!.raises = 'cycles' }], ['in which one grows with something else', c => { mate(c, 'ember').effects[0]!.grows!.with = 'newDesigns' }], ['in which one no longer grows', c => { delete mate(c, 'ember').effects[0]!.grows }],
    ['with another result', c => { two(c, 'fire').results[0]!.item = 'warmStart' }], ['in which a result does something else', c => { two(c, 'fire').results[0]!.effects[0]!.raises = 'operations' }], ['in which a result grows with something else', c => { two(c, 'fire').results[1]!.effects[0]!.grows!.with = 'newSteps' }],
    ['with other pairs', c => { two(c, 'fire').companions = ['spark', 'flint'] }], ['in which jobs belong to others', c => { const [a, b] = c.tasks.kinds.slice(-2); a!.by = 'ash'; b!.by = 'flint' }]
  ])('a list %s cannot go live', async (_name, edit) => { await staff.publish(base); got(await activate(next(edit)), 409, 'conflict'); expect(await live()).toBe('awakening.1') })
  // @spec CAT-PUB-077
  test.each<[string, Edit]>([['a weaker companion', c => { mate(c, 'dynamo').effects[0]!.bonus-- }], ['one that grows less', c => { mate(c, 'frost').effects[0]!.bonus-- }], ['levels that need more lessons', c => { mates(c).every++ }], ['levels that add less', c => { mates(c).levelBps-- }]])('%s cannot go live', async (_name, edit) => { await staff.publish(base); got(await activate(next(edit)), 409, 'conflict') })
  // @spec CAT-PUB-076, CAT-PUB-077
  test('stronger companions, other numbers of results and new ones can go live', async () => {
    await staff.publish(base)
    await staff.publish(next(c => {
      mate(c, 'dynamo').effects[0]!.bonus++; mates(c).every--; mates(c).levelBps++; two(c, 'pulseFrost').results[0]!.effects[0]!.bonus--; two(c, 'pulseFrost').results[0]!.name = 'Warm'; c.tasks.lengths[0]!.lessons = 1
      mates(c).kinds.push({ item: 'cinder', name: 'Cinder', from: 'quantumComputer.2', effects: [{ raises: 'core', bonus: 500 }] })
    }))
    expect(await live()).toBe('awakening.2')
  })
})

describe('moving a save to companions', () => {
  const busy: Step[] = [...parts, [3300], [1, pick('stacked')], [1, know('labs')], [1, know('lanes')], [1, know('secondJob')], [1, job('weather')], [1, job('proteins')], [1, get('link', 3)], [1, get('copper')], [1, study('pipelining')], [1, { kind: 'planOn', order: ['parallelism'], ceiling: '5' }], [5]]
  // Pins: entering rule 7 from rule 6 changes nothing the machine has (economy, Entering rule 7).
  // @spec CAT-MIG-035, CAT-MIG-036, CAT-MIG-001, MCH-MIG-001
  test('a save of networks.2 moves to awakening.1, loses nothing and takes no time', async () => {
    await staff.publish(quick6)
    const d = await Device.guest({ catalogId: 'networks.2' }), s = (await d.play(...story<NetworksState>(quick6, undefined, ...busy).events)).state as NetworksState, before = d.head
    const more = near(c => { c.stages.push({ feature: 'artificialIntelligence', operations: '4000000', speed: 2, prices: 1, insights: 1, steps: [{ operations: '4500000', insights: 1 }] }); mate(c, 'void').from = 'artificialIntelligence.1' })
    await staff.publish(more)
    const head = await migrate(d, 'awakening.1'), is = head.state as NetworksState
    expect(head).toMatchObject({ catalog: { catalogId: 'awakening.1' }, anchor: before.anchor })
    expect(is).toEqual(worth5([], s, more))
    const { steps, insights, goal, speed, unlocks, stateVersion, ...same } = s
    expect(is).toMatchObject({ ...same, stateVersion: 7, exchange: false, pairs: [], tasks: s.tasks })
    expect(is.companions!.map(k => k.item)).toEqual(['dynamo', 'frost', 'pulse', 'hunch', 'chorus', 'quirk', 'atlas', 'echo'])
    expect((await d.play(wait(10))).state).toEqual(worth5([wait(10)], is, more))
  })
  // @spec CAT-MIG-035
  test('a save of rule 5 moves straight to it, as if it had been on fixed prices', async () => {
    await staff.publish(quick5)
    const d = await Device.guest({ catalogId: 'networks.1' }), s = (await d.play(...story<NetworksState>(quick5, undefined, ...busy).events)).state as NetworksState
    await staff.publish(quick7)
    const { state } = await migrate(d, 'awakening.1')
    expect(state).toEqual(worth5([], s, quick7)); expect(state).toMatchObject({ stateVersion: 7, priceLevel: '1', tick: s.tick, plan: { order: ['parallelism'] } })
  })
  // @spec CAT-MIG-036
  test('between two lists with companions everything about them stays', async () => {
    await staff.publish(quick7)
    const d = await Device.guest({ catalogId: 'awakening.1' })
    const s = (await d.play(...tell(undefined, ...thought, [1, join('coldRooms')], [1, know('labs')], [1, know('lanes')], [1, train('weather', 'frost')], [1, later('proteins', 'echo')], [1, study('pipelining')], [1, { kind: 'planOn', order: ['parallelism'], ceiling: '5' }], [9]).events)).state as NetworksState
    expect(s.tasks).toMatchObject({ favorite: 'echo', next: { item: 'proteins', companion: 'echo' } })
    const c = near(c => { mate(c, 'dynamo').effects[0]!.bonus = 900 }, 'awakening.2')
    await staff.publish(c)
    const { state } = await migrate(d, 'awakening.2')
    expect(state).toEqual(s); expect(state).toEqual(worth5([], s, c))
  })
  // @spec CAT-MIG-012, CAT-PUB-005, MCH-POS-009
  test('it never goes back, and an app that cannot read it is told which build it needs', async () => {
    bindings.RELEASED_BUILD = '8'
    await staff.publish(quick6)
    await staff.publish(near(c => { c.minimumBuild = 8 }))
    const d = await Device.guest({ catalogId: 'awakening.1' }), sync = (build: string) => d.call('GET', '/v1/sync', undefined, { headers: { 'Silicon-Build': build } })
    expect(got(await sync('7'), 409, 'unsupportedVersion')).toMatchObject({ requiredBuild: 8 })
    expect(got(await sync('8'), 200).head.state.stateVersion).toBe(7)
    await staff.apply('/ops/v1/policies', await staff.policy('rollback', 'networks.2'))
    got(await moved(d, 'networks.2'), 409, 'unsupportedVersion')
  })
  // Pins: an app of before the update keeps syncing until another device has moved the save (content, Releasing new rules).
  // @spec MCH-MERGE-029, MCH-UP-021
  test('decisions that were made offline under networks.2 still count after the move', async () => {
    await staff.publish(quick6)
    const d = await Device.guest({ catalogId: 'networks.2' }), s = (await d.play(...story<NetworksState>(quick6, undefined, ...busy).events)).state as NetworksState
    const old = { ...d.head }, late = story<NetworksState>(quick6, s, [60, get('core', 3)], [5])
    await staff.publish(quick7)
    expect((await d.play(wait(1))).state).toEqual(worth5([wait(1)], s, quick6))
    const from = d.head.state as NetworksState, base = { ...d.head }, more = story<NetworksState>(quick6, from, [60, get('core', 3)], [5])
    expect(old.position).not.toEqual(base.position); expect(late.events).toHaveLength(2)
    clock.advance(seconds(more.events))
    await migrate(d, 'awakening.1')
    const o = await d.settle(await d.call('POST', '/v1/replays', await d.chunk(more.events, { base: base.position, catalogId: 'networks.2', uploadId: uid('late') })))
    expect(o.status).toBe('committed')
    expect((await d.sync()).head.state).toEqual(worth5([], more.state, quick7))
  })
})

describe('two devices with companions', () => {
  /** Both devices play from one save. The iPad's version arrives second. */
  async function diverge(phone: Step[], ipad: Step[], start: Step[]) {
    await staff.publish(quick7)
    const p = await pair({ catalogId: 'awakening.1', play: tell(undefined, ...start).events }), base: NetworksState = p.phone.head.state
    clock.advance(20_000)
    const mine = tell(base, ...phone).events, theirs = tell(base, ...ipad).events, first = await p.phone.upload(mine)
    expect(first.status).toBe('committed')
    return { ...p, base, mine, theirs, outcome: await p.ipad.upload(theirs) }
  }
  const nameless = (s: any): unknown => JSON.parse(JSON.stringify(s, (k, v) => k === 'startId' && !String(v).startsWith('own.') ? '' : v))
  /** The combined save is worth the same as that history, whose decisions have other IDs. */
  const combined = (outcome: any, base: NetworksState, ...steps: Step[]) => { expect(outcome.status).toBe('committed'); expect(nameless(outcome.head.state)).toEqual(nameless(tell(base, ...steps).state)) }
  const receipt = async (d: Device, e: Event) => got(await d.call('GET', `/v1/decisions/${e.eventId}`), 200)
  const working: Step[] = [...grid, [0, know('lanes')]]

  // @spec MCH-MERGE-031
  test('companions that arrive, learn and give back other amounts are not a conflict', async () => {
    // Together the machine is faster. So it meets the next companion sooner and finishes the job of Chorus with other lessons.
    const start: Step[] = [...parts, [1150], [0, know('lanes')], [0, train('weather', 'atlas')]], { outcome, base, ipad } = await diverge([[5, get('core', 40)], [2500, get('clock')], [600]], [[8, get('memory', 40)], [2600, get('copper')], [400]], start)
    combined(outcome, base, [5, get('core', 40)], [3, get('memory', 40)], [2497, get('clock')], [103, get('copper')], [497])
    const { companions } = outcome.head.state as NetworksState
    expect(companions!.reduce((n, k) => n + k.lessons, 0)).toBeGreaterThan(base.companions!.reduce((n, k) => n + k.lessons, 0))
    expect(companions!.length).toBeGreaterThan(base.companions!.length)
    expect((await ipad.sync()).conflicts).toEqual([])
  })
  // @spec MCH-MERGE-031
  test('a project that lab time from Overclock shortens may end at another time', async () => {
    const start: Step[] = [...edge, [0, study('cooling')]], { outcome, base } = await diverge([[2, { kind: 'overclock' }], [900, get('core', 2)], [2000]], [[3, get('memory', 9)], [2700]], start)
    expect(base.jobs).toHaveLength(1)
    combined(outcome, base, [2, { kind: 'overclock' }], [1, get('memory', 9)], [899, get('core', 2)], [2000])
  })
  // @spec MCH-MERGE-032
  test.each<[string, number, number, string]>([['the second device', 5, 8, 'primes'], ['the first device', 8, 5, 'proteins']])('the later choice of the next job counts: from %s', async (_name, one, other, item) => {
    const start: Step[] = [...working, [0, job('weather')]]
    const { outcome, base } = await diverge([[one, later('proteins', 'hunch')], [20 - one]], [[other, later('primes', 'frost')], [20 - other]], start)
    combined(outcome, base, [8, item === 'primes' ? later('primes', 'frost') : later('proteins', 'hunch')], [12])
    expect(outcome.head.state.tasks).toMatchObject({ next: { item }, favorite: item === 'primes' ? 'frost' : 'hunch' })
  })
  // @spec MCH-MERGE-032, MCH-MERGE-026
  test('a next job that is no longer on offer together is left out', async () => {
    const start: Step[] = [...working, [0, know('secondJob')]], { outcome, base, ipad, theirs } = await diverge([[5, job('weather')], [20, know('dense')]], [[8, later('weather')], [9, know('longBurst')], [2]], start)
    combined(outcome, base, [5, job('weather')], [12, know('longBurst')], [8, know('dense')])
    expect(await receipt(ipad, theirs[0]!)).toMatchObject({ status: 'leftOut', reason: 'locked' })
  })
  // @spec MCH-MERGE-033, MCH-MERGE-026
  test.each<[string, string, string, string]>([['the same result', 'coldRooms', 'coldRooms', 'maxLevel'], ['the other result', 'coldRooms', 'hotStart', 'priceChanged']])('%s of a pair on both devices is paid once, and the earlier choice stays', async (_name, one, other, reason) => {
    const { outcome, base, ipad, theirs } = await diverge([[5, join(one)], [20, know('dense')]], [[8, join(other)], [9, know('longBurst')], [2]], edge)
    combined(outcome, base, [5, join(one)], [12, know('longBurst')], [8, know('dense')])
    expect(outcome.head.state.pairs).toMatchObject([{ item: one, cost: 6 }]); expect(outcome.head.state.exchange).toBe(true)
    expect(await receipt(ipad, theirs[0]!)).toMatchObject({ status: 'leftOut', reason })
    expect((await ipad.sync()).conflicts).toEqual([])
  })
  // @spec MCH-MERGE-033
  test('an exchange after a choice that was left out is left out too, unless it is lawful', async () => {
    const { outcome, base } = await diverge([[5, join('coldRooms')], [40]], [[8, join('hotStart')], [2, join('coldRooms', 0)], [9, get('core')]], edge)
    combined(outcome, base, [5, join('coldRooms')], [14, get('core')], [26])
  })
  // @spec MCH-MERGE-033
  test('results of different pairs are both kept', async () => {
    const { outcome, base } = await diverge([[5, join('coldRooms')], [40]], [[8, join('wildIdeas')], [30]], grid)
    combined(outcome, base, [5, join('coldRooms')], [3, join('wildIdeas')], [37])
    expect(outcome.head.state.pairs).toHaveLength(2)
  })
  // @spec MCH-RUN-005
  test('an absence with many jobs is worth the same when the server works in slices', async () => {
    await staff.publish(quick7)
    const d = await Device.guest({ catalogId: 'awakening.1' }), t = tell(undefined, ...grid, [0, know('lanes')], [0, know('autoJobs')], [0, train('weather', 'quirk')], [170_000, undefined, 'away'], [50_000, undefined, 'away'])
    expect((await d.play(...t.events)).state).toEqual(t.state)
    expect((t.state as NetworksState).companions!.reduce((n, k) => n + k.lessons, 0)).toBeGreaterThan(20)
  })
})
