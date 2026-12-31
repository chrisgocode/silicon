import { describe, expect, test } from 'vitest'
import type { NetworksCatalog, NetworksState } from '../../engine/src/contract'
import { activate, live, offer } from './support/catalog-checks'
import { shipped } from '../../engine/test/fixed-support'
import { problems } from './support/contract'
import { Device, api, begins, bindings, camp, canonical, clock, expansion, get, got, heart, infinite, know, migrate, moved, pair, quick8, quick9, seconds, staff, story, train, uid, worth5, type Event, type Step } from './support/world'

type Edit = (c: NetworksCatalog) => void
const near = (edit: Edit = () => {}, catalogId = 'infinite.1', from = quick9) => { const c = { ...structuredClone(from), catalogId }; edit(c); return c }
const sky = (c: NetworksCatalog) => c.universes!, law = (c: NetworksCatalog, id: string) => sky(c).laws.find(l => l.item === id)!
/** A machine whose first place is open, one with a universe, one with a full star, and one with two. */
const parts: Step[] = [[1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)]], ready: Step[] = [...parts, [600]], first: Step[] = [...ready, [0, begins(['lowGravity', 'twoSuns'], 1)]], star: Step[] = [...first, [900]], stars: Step[] = [...first, [4000]]
const tell = (base: NetworksState | undefined, ...steps: Step[]) => story<NetworksState>(quick9, base, ...steps)

describe('checking a list with universes', () => {
  // @spec CAT-PUB-084, ACC-HTTP-003
  test('infinite.1 is accepted, served byte for byte and follows expansion.1', async () => {
    const real = { ...infinite, minimumBuild: 1 }
    expect(canonical(real).length).toBeGreaterThan(64 * 1024)
    for (const c of [{ ...expansion, minimumBuild: 1 }, real]) await staff.publish(c)
    expect(await live()).toBe('infinite.1')
    expect(canonical(got(await api('GET', '/v1/catalogs/infinite.1'), 200))).toBe(canonical(real))
    expect(got(await activate(near(c => { c.minimumBuild = 1 }, 'expansion.2', expansion)), 409, 'conflict')).toMatchObject({ reason: 'noTestedMigration' })
  })
  // @spec ACC-HTTP-003
  test('a list of more than 256 KiB is refused', async () => { got(await staff.call('POST', '/ops/v1/catalogs', undefined, { raw: JSON.stringify({ catalog: near(), digest: '0'.repeat(64), reason: 'x'.repeat(256 * 1024) }) }), 413) })
  const refused = async (edit: Edit, reason?: string, allowed: Edit = () => {}) => {
    clock.advance(10_000)
    got(await offer(near(allowed, 'infinite.8')), 201)
    const wrong = near(edit, 'infinite.9'), shape = problems('NetworksCatalog', wrong).length > 0, answer = got(await offer(wrong), shape ? 400 : 422, shape ? 'badInput' : 'illegalAction')
    if (reason) expect(answer).toMatchObject({ reason })
  }
  // @spec CAT-PUB-084
  test('it meets the checks of outposts, companions and fixed prices', async () => {
    await refused(c => { c.designs[0]!.baseCost = '201' }, 'unorderedDesigns')
    await refused(c => { c.companions!.kinds[1]!.from = 'edgeNetwork.6' }, 'unknownStep')
    await refused(c => { delete c.outposts }, 'wrongShape')
  })
  // @spec CAT-PUB-085
  test('universes and further doublings belong to rule 9', async () => {
    await refused(c => { delete c.universes }, 'wrongShape'); await refused(c => { delete c.milestonesEvery }, 'wrongShape')
    for (const [i, edit] of ([c => { c.universes = quick9.universes! }, c => { c.milestonesEvery = 5 }] as Edit[]).entries()) expect(got(await offer(near(edit, `expansion.${i + 20}`, quick8)), 422, 'illegalAction')).toMatchObject({ reason: 'wrongShape' })
  })
  // @spec CAT-PUB-086
  test('laws have IDs of their own, and two of them are open with the first place', async () => {
    await refused(c => { law(c, 'twoSuns').item = 'copper' }, 'reusedId'); await refused(c => { law(c, 'twoSuns').item = 'adder' }, 'reusedId'); await refused(c => { law(c, 'twoSuns').item = 'lowGravity' }); await refused(c => { law(c, 'twoSuns').raises = 'cycles' }, 'reusedId'); await refused(c => { sky(c).laws.pop() })
    await refused(c => { law(c, 'richGround').from = 'edgeNetwork.6' }, 'unknownStep', c => { law(c, 'richGround').from = 'edgeNetwork.5' }); await refused(c => { sky(c).places[1] = 'nowhere.1' }, 'unknownStep'); await refused(c => { sky(c).places.reverse() }, 'unorderedPlaces')
    const late = (n: number): Edit => c => { for (const l of sky(c).laws.slice(0, n)) l.from = 'quantumComputer.1' }; await refused(late(2), 'noPair', late(1))
  })
  // @spec CAT-PUB-087
  test('a later universe is never smaller', async () => {
    const wrong = 'unorderedAmounts'
    await refused(c => { sky(c).first[4] = [...sky(c).first[3]!] }, wrong); await refused(c => { sky(c).stars[1] = [9, 9] }, wrong, c => { sky(c).stars[1] = [11, 9] }); await refused(c => { sky(c).after = [1, 0] }, wrong, c => { sky(c).after = [2, 0] })
    await refused(c => { sky(c).shares[0] = 9_999 }, wrong); await refused(c => { sky(c).shares[14] = sky(c).shares[13]! }, wrong); await refused(c => { sky(c).first.splice(14) }); await refused(c => { sky(c).shares.pop() })
  })
  // @spec CAT-PUB-088
  test('a universe, a star and a heart always give something', async () => {
    for (const gain of ['first', 'later', 'full'] as const) await refused(c => { sky(c).gains[gain] = 1 }, 'emptyReward', c => { sky(c).gains[gain] = 2 })
    await refused(c => { law(c, 'richGround').heart = 10_000 }, 'emptyReward', c => { law(c, 'richGround').heart = 10_001 }); await refused(c => { law(c, 'richGround').bonus = 0 })
  })
})

describe('replacing a list with universes', () => {
  const next = (edit: Edit) => near(edit, 'infinite.2')
  // @spec CAT-PUB-089
  test.each<[string, Edit]>([
    ['with other laws in the first places', c => { const l = sky(c).laws; [l[0], l[1]] = [l[1]!, l[0]!] }], ['with weaker marks', c => { law(c, 'manyMoons').bonus-- }], ['with weaker hearts', c => { law(c, 'manyMoons').heart-- }], ['with a law that opens later', c => { law(c, 'manyMoons').from = 'edgeNetwork.3' }],
    ['with a place that opens later', c => { sky(c).places[1] = 'quantumComputer.2' }], ['with a place less', c => { sky(c).places.pop() }], ['with rarer doublings', c => { c.milestonesEvery = 6 }]
  ])('a list %s cannot go live', async (_name, edit) => { await staff.publish(quick9); got(await activate(next(edit)), 409, 'conflict'); expect(await live()).toBe('infinite.1') })
  // @spec CAT-PUB-089
  test('other amounts and factors, stronger laws and one more place can go live', async () => {
    await staff.publish(quick9)
    await staff.publish(next(c => { const u = sky(c); u.first[0] = [1, 1]; u.stars.push([1, 30]); u.gains.first = 3; u.gains.full = 5; law(c, 'manyMoons').bonus++; law(c, 'manyMoons').heart++; law(c, 'richGround').from = 'computeGrid.1'; u.places.push('quantumComputer.3'); c.milestonesEvery = 4 }))
    expect(await live()).toBe('infinite.2')
  })
})

describe('infinite.2', () => {
  const real2 = shipped('infinite.2')
  // @spec CAT-PUB-089, CAT-PUB-005
  test('it follows infinite.1', async () => {
    for (const c of [infinite, real2]) await staff.publish({ ...c, minimumBuild: 1 })
    expect(await live()).toBe('infinite.2')
    expect(canonical(got(await api('GET', '/v1/catalogs/infinite.2'), 200))).toBe(canonical({ ...real2, minimumBuild: 1 }))
  })
  // Pins: a plan with a lower ceiling is raised when its save moves to new rules (economy, Research plans from the first stage).
  // @spec CAT-MIG-042
  test.each<[string, NetworksCatalog]>([['infinite.1', quick9], ['expansion.1', quick8]])('a plan of %s loses its price limit in the move and nothing else changes', async (id, from) => {
    const limited = { kind: 'planOn' as const, order: ['parallelism'], ceiling: '777' }, steps: Step[] = [...parts, [1, know('labs')], [1, limited], [5]]
    await staff.publish(from)
    const d = await Device.guest({ catalogId: id }), s = (await d.play(...story<NetworksState>(from, undefined, ...steps).events)).state as NetworksState
    expect(s.plan).toEqual({ order: ['parallelism'], ceiling: '777' })
    await staff.publish(near(c => { c.planFrom = c.stages[0]!.feature }, 'infinite.2'))
    const { state } = await migrate(d, 'infinite.2'), is = state as NetworksState
    expect(is.plan).toEqual({ order: ['parallelism'], ceiling: `1${'0'.repeat(1000)}` })
    expect({ ...is, plan: s.plan }).toEqual(worth5([], s, quick9))
    const more = (await d.play(...story<NetworksState>({ ...quick9, planFrom: quick9.stages[0]!.feature }, is, [1, { ...limited, order: ['lithography', 'parallelism'] }]).events)).state as NetworksState
    expect(more.plan!.order).toEqual(['lithography', 'parallelism'])
  })
})

// @spec CAT-PUB-089, CAT-PUB-005
test('infinite.3 follows infinite.2 and needs no newer app', async () => {
  const lists = (['infinite.2', 'infinite.3'] as const).map(id => shipped(id)); expect(lists[1]!.minimumBuild).toBe(lists[0]!.minimumBuild)
  for (const c of lists) await staff.publish({ ...c, minimumBuild: 1 })
  expect(await live()).toBe('infinite.3'); expect(canonical(got(await api('GET', '/v1/catalogs/infinite.3'), 200))).toBe(canonical({ ...lists[1]!, minimumBuild: 1 }))
})

describe('moving a save to universes', () => {
  const busy: Step[] = [...ready, [1, know('labs')], [1, camp('orbit', 'dynamo')], [1, train('weather', 'frost')], [5]]
  // Pins: entering rule 9 from rule 8 changes nothing the machine has (economy, Entering rule 9).
  // @spec CAT-MIG-040, CAT-MIG-001, MCH-MIG-001
  test('a save of expansion.1 moves to infinite.1, loses nothing and takes no time', async () => {
    await staff.publish(quick8)
    const d = await Device.guest({ catalogId: 'expansion.1' }), s = (await d.play(...story<NetworksState>(quick8, undefined, ...busy).events)).state as NetworksState, before = d.head
    await staff.publish(quick9)
    const head = await migrate(d, 'infinite.1'), is = head.state as NetworksState
    expect(head).toMatchObject({ catalog: { catalogId: 'infinite.1' }, anchor: before.anchor })
    expect(is).toEqual({ ...s, stateVersion: 9, universes: { begun: 0, done: 0, full: 0, laws: [], running: [], stars: [] } }); expect(is).toEqual(worth5([], s, quick9))
    expect(((await d.play(...tell(is, [5, begins(['lowGravity', 'twoSuns'], 1)], [900]).events)).state as NetworksState).universes!.done).toBeGreaterThan(0)
  })
  // @spec CAT-MIG-041
  test('between two lists with universes everything about them stays', async () => {
    await staff.publish(quick9)
    const now = tell(undefined, ...first, [320]), number = now.state.universes!.begun + 1
    const d = await Device.guest({ catalogId: 'infinite.1' }), s = (await d.play(...now.events, ...tell(now.state, [0, begins(['twoSuns', 'manyMoons'], number)]).events)).state as NetworksState
    expect(s.universes!.next).toEqual(['twoSuns', 'manyMoons']); expect(s.universes!.running.length).toBeGreaterThan(0); expect(s.universes!.stars[0]!.lit.length).toBeGreaterThan(0)
    await staff.publish(near(c => { sky(c).first.forEach(a => { a[1]++ }); law(c, 'lowGravity').heart++; sky(c).gains.first = 3 }, 'infinite.2'))
    const { state } = await migrate(d, 'infinite.2'); expect(state).toEqual(s)
  })
  // @spec CAT-MIG-012, CAT-PUB-005, MCH-POS-009
  test('an app that cannot read it is told which build it needs', async () => {
    bindings.RELEASED_BUILD = '9'
    await staff.publish(quick8); await staff.publish(near(c => { c.minimumBuild = 9 }))
    const d = await Device.guest({ catalogId: 'infinite.1' }), sync = (build: string) => d.call('GET', '/v1/sync', undefined, { headers: { 'Silicon-Build': build } })
    expect(got(await sync('8'), 409, 'unsupportedVersion')).toMatchObject({ requiredBuild: 9 }); expect(got(await sync('9'), 200).head.state.stateVersion).toBe(9)
    await staff.apply('/ops/v1/policies', await staff.policy('rollback', 'expansion.1')); got(await moved(d, 'expansion.1'), 409, 'unsupportedVersion')
  })
  // @spec MCH-MERGE-029, MCH-UP-021
  test('decisions that were made offline under expansion.1 still count after the move', async () => {
    await staff.publish(quick8)
    const d = await Device.guest({ catalogId: 'expansion.1' }), s = (await d.play(...story<NetworksState>(quick8, undefined, ...busy).events)).state as NetworksState, base = { ...d.head }, more = story<NetworksState>(quick8, s, [60, get('core', 3)], [5])
    await staff.publish(quick9); clock.advance(seconds(more.events)); await migrate(d, 'infinite.1')
    const o = await d.settle(await d.call('POST', '/v1/replays', await d.chunk(more.events, { base: base.position, catalogId: 'expansion.1', uploadId: uid('late') })))
    expect(o.status).toBe('committed'); expect((await d.sync()).head.state).toEqual(worth5([], more.state, quick9))
  })
})

describe('two devices with universes', () => {
  /** Both devices play from one save. The iPad's version arrives second. */
  async function diverge(phone: Step[], ipad: Step[], start: Step[]) {
    await staff.publish(quick9)
    const p = await pair({ catalogId: 'infinite.1', play: tell(undefined, ...start).events }), base: NetworksState = p.phone.head.state
    clock.advance(20_000)
    const mine = tell(base, ...phone).events, theirs = tell(base, ...ipad).events, done = await p.phone.upload(mine); expect(done.status).toBe('committed')
    return { ...p, base, mine, theirs, outcome: await p.ipad.upload(theirs) }
  }
  const nameless = (s: any): unknown => JSON.parse(JSON.stringify(s, (k, v) => k === 'startId' && !String(v).startsWith('own.') ? '' : v))
  /** The combined save is worth the same as that history, whose decisions have other IDs. */
  const combined = (outcome: any, base: NetworksState, ...steps: Step[]) => { expect(outcome.status).toBe('committed'); expect(nameless(outcome.head.state)).toEqual(nameless(tell(base, ...steps).state)) }
  const receipt = async (d: Device, e: Event) => got(await d.call('GET', `/v1/decisions/${e.eventId}`), 200)

  // @spec MCH-MERGE-037
  test('universes and stars that end at other times are not a conflict', async () => {
    // Together the machine is faster, so more universes end, and sooner.
    const { outcome, base, ipad } = await diverge([[5, get('core', 40)], [900]], [[8, get('memory', 40)], [880]], first)
    combined(outcome, base, [5, get('core', 40)], [3, get('memory', 40)], [897]); expect((outcome.head.state as NetworksState).universes!.full).toBeGreaterThan(0); expect((await ipad.sync()).conflicts).toEqual([])
  })
  // @spec MCH-MERGE-038
  test('of two pairs for the next universe the later one counts', async () => {
    const { outcome, base, ipad } = await diverge([[5, begins(['twoSuns', 'manyMoons'], 2)], [300]], [[8, begins(['lowGravity', 'manyMoons'], 2)], [40]], first)
    combined(outcome, base, [5, begins(['twoSuns', 'manyMoons'], 2)], [3, begins(['lowGravity', 'manyMoons'], 2)], [297]); expect((await ipad.sync()).conflicts).toEqual([])
  })
  // @spec MCH-MERGE-038, MCH-MERGE-026
  test('a pair for a universe that has begun meanwhile is left out', async () => {
    const { outcome, base, ipad, theirs } = await diverge([[5, get('core', 40)], [300]], [[140, begins(['twoSuns', 'manyMoons'], 2)], [20]], first)
    combined(outcome, base, [5, get('core', 40)], [300]); expect(await receipt(ipad, theirs[0]!)).toMatchObject({ status: 'leftOut', reason: 'locked' }); expect((await ipad.sync()).conflicts).toEqual([])
  })
  // @spec MCH-MERGE-039, MCH-MERGE-026
  test.each<[string, string]>([['another law', 'richGround'], ['the same law', 'twoSuns']])('one star gives one heart, also when both devices chose %s', async (_name, other) => {
    const { outcome, base, ipad, theirs } = await diverge([[5, heart('twoSuns')], [20]], [[8, heart(other)], [9, get('core')], [3]], star)
    expect(base.universes!.full).toBe(1); combined(outcome, base, [5, heart('twoSuns')], [12, get('core')], [8]); expect((outcome.head.state as NetworksState).universes!.laws.filter(l => l.hearts).map(l => [l.item, l.hearts])).toEqual([['twoSuns', 1]])
    expect(await receipt(ipad, theirs[0]!)).toMatchObject({ status: 'leftOut', reason: 'locked' }); expect((await ipad.sync()).conflicts).toEqual([])
  })
  // @spec MCH-MERGE-039
  test('with two open stars both hearts count', async () => {
    const { outcome, base } = await diverge([[5, heart('twoSuns')], [20]], [[8, heart('richGround')], [12]], stars)
    expect(base.universes!.full).toBeGreaterThan(1); combined(outcome, base, [5, heart('twoSuns')], [3, heart('richGround')], [17]); expect((outcome.head.state as NetworksState).universes!.laws.reduce((n, l) => n + l.hearts, 0)).toBe(2)
  })
  // @spec MCH-RUN-005
  test('an absence with universes is worth the same when the server works in slices', async () => {
    await staff.publish(quick9)
    const d = await Device.guest({ catalogId: 'infinite.1' }), t = tell(undefined, ...first, [0, know('lanes')], [0, camp('orbit', 'dynamo')], [170_000, undefined, 'away'], [50_000, undefined, 'away'])
    expect((await d.play(...t.events)).state).toEqual(t.state); expect((t.state as NetworksState).universes!.full).toBeGreaterThan(1)
  })
})
