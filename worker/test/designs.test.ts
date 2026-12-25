import { beforeEach, describe, expect, test } from 'vitest'
import type { DesignsCatalog, DesignsState } from '../../engine/src/contract'
import { activate, better, checks, design, discounts, effects, free, gone, lattice, levels, live, meanings, missing, needs, offer, optics, part, project, setBack, shapes, slower, stage, starts, stronger, turbine, twice, unreachable, upgrade, weaker, withdrawn, worthless, type Edit } from './support/catalog-checks'
import { Device, active, api, buy, canonical, clock, designs, edited, get, got, machines, migrate, moved, overclock, pair, planOn, quick, repeatOn, research, staff, story, study, uid, wait, worth3, type Event } from './support/world'

const next = (edit: Edit = () => {}, catalogId = 'machines.3') => edited(c => { c.catalogId = catalogId; edit(c) }), check = checks(next)

describe('checking a rule 3 catalog', () => {
  // @spec CAT-PUB-016, CAT-PUB-018, CAT-PUB-028
  test('machines.2 is accepted and served byte for byte', async () => {
    await staff.stage(designs)
    expect(canonical(got(await api('GET', '/v1/catalogs/machines.2'), 200))).toBe(canonical(designs))
  })
  // @spec CAT-PUB-016
  test('a catalog with entries that no earlier one had is accepted', async () => {
    got(await offer(next(c => { c.upgrades.push(turbine()); c.designs.push(lattice()); c.research.push(optics()) })), 201)
  })
  // @spec CAT-PUB-007
  test.each(meanings)('a known ID keeps its meaning: %s is refused', check)
  // @spec CAT-PUB-007
  test.each(['upgrades', 'designs', 'research'] as const)('no known ID among the %s may change its effect', async list => {
    for (let i = 0; i < designs[list].length; i++)
      got(await offer(next(c => { const x = c[list][i]!; x.raises = x.raises === 'core' ? 'memory' : 'core' })), 422, 'illegalAction')
    got(await offer(next()), 201)
  })
  // @spec CAT-PUB-007
  test('the ID of a design cannot return as something else under rule 2', async () => {
    const named = (item: string) => ({ ...machines, catalogId: 'machines.9', upgrades: [...machines.upgrades, { ...machines.upgrades[0]!, item }] })
    got(await offer(named('copper')), 422, 'illegalAction')
    got(await offer(named('turbine')), 201)
  })
  // Pins: every rule that keeps a stage or a purchase from being worthless holds for designs too (content, Catalog lifecycle).
  // @spec CAT-PUB-016
  test.each(worthless)('%s is refused', check)
  // @spec CAT-PUB-017
  test.each(twice)('one ID for %s is refused', check)
  // @spec CAT-PUB-018
  test.each(shapes)('%s is refused', check)
  // @spec CAT-PUB-028
  test.each(unreachable)('a milestone that %s can never reach is refused', check)
  // @spec CAT-PUB-019
  test.each(needs)('a design that needs %s is refused', check)
  // @spec CAT-PUB-020
  test.each(starts)('a growing design that starts with %s is refused', check)
  // @spec CAT-PUB-021
  test.each(discounts)('%s that could take off nine tenths is refused', check)
  // @spec CAT-PUB-022
  test.each(levels)('%s that raises levels is refused', check)
})

describe('replacing a catalog by one of rule 3', () => {
  describe('from rule 2', () => {
    beforeEach(async () => { await staff.publish(machines) })
    // @spec CAT-PUB-023, CAT-PUB-026
    test('machines.2 can go live', async () => { await staff.publish(designs); expect(await live()).toBe('machines.2') })
    // @spec CAT-PUB-023
    test.each(slower)('%s would set machines back, so it cannot go live', async (_name, edit) => setBack('machines.1', next(edit, 'machines.2')))
    // @spec CAT-PUB-026
    test.each(missing)('%s that players may own cannot disappear', async (_name, edit) => setBack('machines.1', next(edit, 'machines.2')))
  })
  // Pins: the effects of rule 2 have other names in rule 3 (economy, Entering from earlier rules).
  // @spec CAT-PUB-029
  test('an upgrade or project of rule 2 keeps its effect under rule 3', async () => {
    await staff.publish({ ...machines, upgrades: [...machines.upgrades, { ...machines.upgrades[5]!, item: 'turbine' }], research: [...machines.research, { ...machines.research[1]!, feature: 'optics' }] })
    const c = (id: string, turbines: string, projects: string) => next(c => { c.upgrades.push(turbine({ raises: turbines, bonus: 60, limit: 60 })); c.research.push(optics({ raises: projects, from: 'computer' })) }, id)
    await setBack('machines.1', c('machines.2', 'overclock', 'supply')) // It was a longer Overclock, not a stronger one.
    await setBack('machines.1', c('machines.3', 'overclockSeconds', 'production'))
    got(await activate(c('machines.4', 'overclockSeconds', 'supply')), 201)
  })
  describe('from rule 3', () => {
    beforeEach(async () => { await staff.publish(designs) })
    // @spec CAT-PUB-023
    test.each(slower)('%s would set machines back, so it cannot go live', async (_name, edit) => setBack('machines.2', next(edit)))
    // @spec CAT-PUB-024, CAT-PUB-025, CAT-PUB-030
    test.each(weaker)('%s would set machines back, so it cannot go live', async (_name, edit) => setBack('machines.2', next(edit)))
    // @spec CAT-PUB-026
    test.each([...missing, ...gone])('%s that players may own cannot disappear', async (_name, edit) => setBack('machines.2', next(edit)))
    // Pins: a save keeps what it has, so these numbers may go either way (content, Catalog lifecycle).
    // @spec CAT-PUB-027
    test.each(free)('%s can go live', async (_name, edit) => { await staff.publish(next(edit)); expect(await live()).toBe('machines.3') })
    // @spec CAT-PUB-023, CAT-PUB-024, CAT-PUB-025
    test('faster parts, earlier milestones and stronger growth can go live', async () => {
      await staff.publish(next(stronger))
      expect(await live()).toBe('machines.3')
    })
  })
  // @spec CAT-PUB-029, CAT-PUB-030
  test.each(effects)('%s cannot go live', async (_name, before, after) => {
    await staff.publish(next(before, 'machines.2'))
    await setBack('machines.2', next(after))
    got(await activate(next(before, 'machines.4')), 201)
  })
  // Pins: after a rollback some saves are still on the catalog that was withdrawn (content, Catalog lifecycle).
  // @spec CAT-PUB-023, CAT-PUB-024, CAT-PUB-025, CAT-PUB-026, CAT-PUB-029, CAT-PUB-030
  test.each(withdrawn)('a withdrawn catalog still counts: %s cannot go live', async (_name, edit) => {
    await staff.publish(machines)
    await staff.publish(next(better, 'machines.2'))
    await staff.apply('/ops/v1/policies', await staff.policy('rollback', 'machines.1'))
    expect(await live()).toBe('machines.1')
    await setBack('machines.1', next(c => { better(c); edit(c) }))
    got(await activate(next(better, 'machines.4')), 201)
  })
})

/** Late in the game with the quick catalog: every stage but the last, every part and enough Cycles for anything. */
const opening: Parameters<typeof story>[2][] = [[1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [200]]

describe('playing rule 3 on the server', () => {
  // @spec CAT-DIST-009
  test('a new save starts on machines.2 once it is active', async () => {
    await staff.stage(designs)
    const start = () => api('POST', '/v1/guests', { ip: uid('ip'), body: { deviceName: 'Phone', registrationSecret: 'c'.repeat(43), catalogId: 'machines.2' } })
    got(await start(), 409, 'unsupportedVersion')
    await staff.apply('/ops/v1/policies', await staff.policy('activate', 'machines.2'))
    got(await start(), 201)
  })
  // @spec MCH-RUN-002, MCH-RUN-009
  test('the server confirms a history with every kind of decision, and refuses a design at a wrong price', async () => {
    await staff.publish(quick)
    const d = await Device.guest({ catalogId: 'machines.2' })
    const all = story<DesignsState>(quick, undefined, ...opening, [1, get('copper')], [1, get('bus')], [1, get('clock', 3)], [1, get('cooler', 2)], [1, study('cooling')], [1, { kind: 'overclock' }], [1, get('voltage', 2)], [1, get('scheduler')], [1, planOn(['parallelism'], '500').action], [50, { kind: 'planOff' }], [400])
    const wrong = all.events.map(e => 'item' in e.action && e.action.item === 'copper' ? { ...e, action: { ...e.action, quotedCost: '199' } } : e) as Event[]
    clock.advance(4000)
    got(await d.send(wrong), 422, 'illegalAction')
    const o = await d.upload(all.events)
    expect(o).toMatchObject({ status: 'committed', head: { catalog: { catalogId: 'machines.2' } } })
    expect(o.head.state).toEqual(all.state)
    expect(o.head.state).toMatchObject({ designs: [{ item: 'copper', bonus: 20_000 }, { item: 'bus', bonus: 100 }, { item: 'scheduler', bonus: 3000 }], research: [{ feature: 'parallelism' }, { feature: 'cooling' }].slice(1) })
    const design = all.events.find(e => 'item' in e.action && e.action.item === 'copper')!
    expect(got(await d.call('GET', `/v1/decisions/${design.eventId}`), 200)).toMatchObject({ status: 'accepted', price: '200' })
  })
})

describe('moving a save to rule 3', () => {
  // Pins: a version 2 state enters rule 3 in one step without elapsed time (economy, Entering from earlier rules).
  // @spec CAT-MIG-001, CAT-MIG-004, MCH-MIG-001, MCH-MIG-002
  test('a save of machines.1 keeps everything it has and takes no time', async () => {
    await staff.publish(machines)
    const d = await Device.guest({ catalogId: 'machines.1' }), far = 1_100_000
    const before = await d.play(...story(machines, undefined, [far, get('core', 3)], [5, get('clock', 2)], [5, get('cooler', 2)], [5, study('parallelism')], [5, { kind: 'overclock' }]).events, planOn(['parallelism'], '1', 1))
    const { plan, ...kept } = before.state
    expect(before.state).toMatchObject({ coolers: 2, boost: { opsFactor: 3 }, job: { feature: 'parallelism' }, plan: { order: ['parallelism'] } })
    await staff.publish(designs)
    const after = await migrate(d, 'machines.2')
    expect(after).toMatchObject({ catalog: { catalogId: 'machines.2' }, anchor: before.anchor, position: { generation: 1, revision: before.position.revision + 1 } })
    expect(after.state).toEqual(worth3([], kept))
    expect(after.state).toMatchObject({ stateVersion: 3, tick: before.state.tick, cycles: before.state.cycles, operations: before.state.operations, speed: before.state.speed, cores: 4, designs: [], boost: { opsBps: 30_000 }, job: before.state.job })
    expect(after.state.upgrades).toContainEqual({ item: 'cooler', level: 2, bonus: 1800 })
    expect(after.state).not.toHaveProperty('plan')
    expect((await d.play(wait(10))).state).toEqual(worth3([wait(10)], after.state))
  })
  // @spec CAT-MIG-001, CAT-MIG-006
  test('a save of foundation.1 moves straight to machines.2', async () => {
    const d = await Device.guest(), before = await d.play(active(126_000), buy('memory', '30'), research('200', 100), repeatOn('2000')), { repeatCeiling, ...kept } = before.state
    expect(repeatCeiling).toBe('2000')
    await staff.publish(machines)
    await staff.publish(designs)
    const after = await migrate(d, 'machines.2')
    expect(after.state).toEqual(worth3([], kept))
    expect(after.state).toMatchObject({ stateVersion: 3, memory: 2, job: { feature: 'parallelism', level: 1 } })
  })
  // @spec CAT-MIG-017, CAT-MIG-018, CAT-MIG-004
  test('the next rule 3 catalog keeps speed, prices and designs, and stops the plan', async () => {
    await staff.publish(designs)
    const d = await Device.guest({ catalogId: 'machines.2' })
    const before = await d.play(...story<DesignsState>(designs, undefined, [3000, get('core', 3)], [1, get('memory', 4)], [1, get('copper')], [1, get('clock')]).events, planOn(['parallelism'], '100000', 10)), { plan, ...kept } = before.state
    expect(plan).toEqual({ order: ['parallelism'], ceiling: '100000' })
    const catalog = next(c => { upgrade(c, 'clock').bonus = 500; design(c, 'copper').bonus = 25_000; Object.assign(stage(c, 'register'), { speed: 20, prices: 20 }); Object.assign(stage(c, 'adder'), { speed: 300, prices: 200, operations: '3000000' }) })
    await staff.publish(catalog)
    const after = await migrate(d, 'machines.3')
    expect(after.state).toEqual({ ...kept, designs: [{ item: 'copper', bonus: 25_000 }] }) // What became stronger is raised, what became weaker stays.
    expect(after.state).toMatchObject({ speed: '10', priceLevel: '8', upgrades: [{ item: 'clock', level: 1, bonus: 1000 }] })
    const later = await d.play(wait(13_000))
    expect(later.state).toMatchObject({ speed: '3000', priceLevel: '1600' })
    expect(later.state).toEqual(worth3([wait(13_000)], after.state, catalog))
  })
  // @spec CAT-MIG-012, CAT-ACT-004, CAT-PUB-005
  test('a save on rule 3 never goes back to rule 2', async () => {
    await staff.publish(machines)
    const d = await Device.guest({ catalogId: 'machines.1' })
    await d.play(wait(5))
    await staff.publish(designs)
    const head = await migrate(d, 'machines.2')
    await staff.apply('/ops/v1/policies', await staff.policy('rollback', 'machines.1'))
    got(await moved(d, 'machines.1'), 409, 'unsupportedVersion')
    expect((await d.sync()).head).toEqual(head)
    expect((await d.play(wait(5))).state).toEqual(worth3([wait(5)], head.state)) // It still plays and syncs.
  })
})

describe('two devices under rule 3', () => {
  /** Both devices play from one save. The iPad's version arrives second. */
  async function diverge(phone: (s: DesignsState) => Event[], ipad: (s: DesignsState) => Event[], start: Parameters<typeof story>[2][] = opening) {
    await staff.publish(quick)
    const p = await pair({ catalogId: 'machines.2', play: story<DesignsState>(quick, undefined, ...start).events }), base: DesignsState = p.phone.head.state
    clock.advance(5000)
    expect((await p.phone.upload(phone(base))).status).toBe('committed')
    return { ...p, base, outcome: await p.ipad.upload(ipad(base)) }
  }
  type Steps = Parameters<typeof story>[2][]
  const on = (...steps: Steps) => (base: DesignsState) => story(quick, base, ...steps).events
  /** What both versions together are worth, told as one history. */
  const both = (base: DesignsState, ...steps: Steps) => story(quick, base, ...steps).state
  /** The combined save is worth the same as that history, whose decisions have other IDs. */
  const combined = (outcome: any, all: DesignsState) => {
    const nameless = ({ boost, job, ...s }: any) => ({ ...s, ...(boost ? { boost: { ...boost, startId: '' } } : {}), ...(job ? { job: { ...job, startId: '' } } : {}) })
    expect(outcome.status).toBe('committed')
    expect(nameless(outcome.head.state)).toEqual(nameless(all))
  }
  // @spec MCH-MERGE-001, MCH-MERGE-002
  test('different designs and levels from both devices are combined', async () => {
    const { outcome, base } = await diverge(on([5, get('copper')], [10, get('clock', 2)]), on([7, get('bus')], [9, get('refresh')], [4]))
    const all = both(base, [5, get('copper')], [2, get('bus')], [8, get('clock', 2)], [1, get('refresh')], [4])
    expect(all.designs.map(d => d.item)).toEqual(['copper', 'refresh', 'bus'])
    combined(outcome, all)
  })
  // Pins: a purchase acts at once on a running Overclock (economy, Overclock).
  // @spec MCH-MERGE-009
  test.each<[string, string]>([['stronger', 'heatsink'], ['stronger by levels', 'voltage'], ['longer', 'trench'], ['longer by seconds', 'capacitor']])('an Overclock that the other device made %s is not a conflict', async (_name, item) => {
    const { outcome, base } = await diverge(on([5, { kind: 'overclock' }], [6]), on([8, get(item)], [3]))
    const alone = both(base, [5, { kind: 'overclock' }], [6]).boost!, all = both(base, [5, { kind: 'overclock' }], [3, get(item)], [3])
    expect(all.boost).not.toEqual(alone)
    expect(all.boost!.endTick >= alone.endTick && all.boost!.opsBps >= alone.opsBps).toBe(true)
    combined(outcome, all)
  })
  // @spec MCH-MERGE-003, MCH-MERGE-009
  test('an Overclock that one device saw end can still run in the combined save', async () => {
    const { outcome, base } = await diverge(on([5, { kind: 'overclock' }], [15]), on([3, get('trench')], [17]))
    expect(both(base, [5, { kind: 'overclock' }], [15])).not.toHaveProperty('boost')
    const all = both(base, [3, get('trench')], [2, { kind: 'overclock' }], [15])
    expect(all.boost!.endTick).toBe(base.tick + 5 + 20)
    combined(outcome, all)
  })
  // Pins: a purchase acts at once on the running project (economy, Research).
  // @spec MCH-MERGE-009
  test.each([['still runs', 400], ['ends only in the combined save', 1150], ['ended on its own device', 1500]] as const)('a project that the other device made shorter is not a conflict: it %s', async (_name, time) => {
    const { outcome, base } = await diverge(on([5, study('pipelining')], [time]), on([105, get('scheduler')], [10]))
    const all = both(base, [5, study('pipelining')], [100, get('scheduler')], [time - 100])
    if (time === 400) expect(all.job!.dueTick).toBe(base.tick + 105 + 770) // 1,100 seconds were left, and 30% come off.
    else expect(all.research).toEqual([{ feature: 'pipelining', level: 1, bonusBps: 600 }])
    expect(both(base, [5, study('pipelining')], [time]).research).toHaveLength(time === 1500 ? 1 : 0)
    combined(outcome, all)
  })
  // @spec MCH-MERGE-010
  test('the same design bought on both devices is never combined, and either version can be kept', async () => {
    const { outcome, ipad, base } = await diverge(on([5, get('copper')], [5]), on([8, get('copper')], [40]))
    expect(outcome.status).toBe('review')
    const c = await ipad.conflict(outcome.conflictId)
    expect(await ipad.finish(await ipad.resolve(c, 'proposed'))).toMatchObject({ status: 'succeeded' })
    expect((await ipad.sync()).head.state).toEqual(both(base, [8, get('copper')], [40]))
  })
  // Pins: a discount changes the price of a later purchase, and no purchase is charged at another price (machine, Combining two versions).
  // @spec MCH-MERGE-002, MCH-MERGE-004
  test('a discount bought before the purchase of the other device asks the player', async () => {
    const { outcome } = await diverge(on([5, get('batch')]), on([9, get('core', 3)]))
    expect(outcome.status).toBe('review')
  })
  // @spec MCH-MERGE-002
  test('a discount bought after the purchase of the other device is not a conflict', async () => {
    const { outcome, base } = await diverge(on([9, get('batch')]), on([5, get('core', 3)], [6]))
    combined(outcome, both(base, [5, get('core', 3)], [4, get('batch')], [2]))
  })
  // @spec MCH-MERGE-002, MCH-MERGE-004
  test('a plan that would start another project in the combined save asks the player', async () => {
    const { outcome } = await diverge(on([5, planOn(['pipelining'], '10000').action], [3000]), on([3, get('scheduler')], [2]))
    expect(outcome.status).toBe('review') // Alone it was in the second project, together in the third.
  })
  // @spec MCH-MERGE-002, MCH-MERGE-009
  test('a plan that starts the same projects sooner is not a conflict', async () => {
    const plan = planOn(['pipelining'], '10000').action, { outcome, base } = await diverge(on([5, plan], [1300]), on([3, get('scheduler')], [2])), all = both(base, [3, get('scheduler')], [2, plan], [1300])
    expect(all.job).toMatchObject({ startId: 'repeat.pipelining.2', dueTick: base.tick + 6 + 840 + 1680 }) // A plan starts a project at the end of a second.
    combined(outcome, all)
  })
  // Pins: time away can earn more than time in the game, and shared time counts as active (machine, Combining two versions).
  // @spec MCH-MERGE-008, MCH-MERGE-004
  test('a purchase that only the time away could pay for asks the player', async () => {
    const start: Steps = [...opening, [0, get('sleep')], [0, get('core', 12)]], away = (s: DesignsState) => {
      const gone = { ...wait(1000), activity: 'away' as const }, then = worth3([gone], s, quick), rich = story(quick, then, [0, get('memory', 1)]).state
      let n = 1
      while (true) try { story(quick, then, [0, get('memory', n + 1)]); n++ } catch { break }
      expect(rich.memory).toBe(s.memory + 1)
      return [gone, ...story(quick, then, [0, get('memory', n)]).events]
    }
    const { outcome } = await diverge(on([1000, { kind: 'planOff' }]), away, start) // A device with nothing but time never asks (MCH-MERGE-015).
    expect(outcome.status).toBe('review')
  })
})
