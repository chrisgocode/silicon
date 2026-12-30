import { beforeEach, describe, expect, test } from 'vitest'
import type { MachinesCatalog } from '../../engine/src/contract'
import { Device, active, api, away, boost as overclock, buy, canonical, clock, event, expected, foundation, got, machines, migrate, moved, pair, planOn, repeatOn, research, staff, take, uid, wait, worth, type Event } from './support/world'

const current = async () => got(await api('GET', '/v1/bootstrap?build=1'), 200)
const offer = async (catalog: object) => staff.call('POST', '/ops/v1/catalogs', undefined, { raw: JSON.stringify({ catalog, digest: await staff.digest(catalog), reason: 'Published in a test' }) })
const next = (changes: object = {}): MachinesCatalog => ({ ...machines, catalogId: 'machines.2', ...changes })
const change = <T extends object>(list: T[], at: number, changes: object): T[] => list.map((x, i) => i === at ? { ...x, ...changes } : x)
const { parts, upgrades, research: projects, stages, cooler, boost } = machines

describe('checking a rule 2 catalog', () => {
  // machines.1 itself has capacitors that make Overclock longer than its cooldown, which is allowed.
  // @spec CAT-PUB-004, CAT-PUB-008, CAT-PUB-009, CAT-PUB-010, CAT-PUB-011
  test('machines.1 is accepted and served byte for byte', async () => {
    await staff.stage(machines)
    expect(canonical(got(await api('GET', '/v1/catalogs/machines.1'), 200))).toBe(canonical(machines))
  })
  const refused = (name: string, changes: object, code = 422) => [name, changes, code] as const
  async function check(changes: object, code: number) {
    got(await offer(next()), 201) // Without the mistake it is accepted.
    got(await offer(next(changes)), code, code === 400 ? 'badInput' : 'illegalAction')
    got(await api('GET', '/v1/catalogs/machines.2'), 404)
  }
  // @spec CAT-PUB-004
  test.each([
    refused('an upgrade twice', { upgrades: [...upgrades, upgrades[0]] }),
    refused('a project twice', { research: [...projects, projects[0]] }),
    refused('a stage twice', { stages: [...stages, { ...stages[7], operations: `1${'0'.repeat(30)}` }] }),
    refused('one ID for an upgrade and a stage', { stages: [...stages, { ...stages[7], feature: 'shared', operations: `1${'0'.repeat(30)}` }], upgrades: [...upgrades, { ...upgrades[0], item: 'shared' }] }),
    refused('unordered thresholds', { stages: change(stages, 2, { operations: '10000' }) }),
    refused('a cooldown shorter than Overclock without capacitors', { boost: { ...boost, cooldown: 9 } }),
    refused('a project without a duration', { research: change(projects, 0, { seconds: 0 }) }, 400),
    refused('a cooler that adds no time', { cooler: { ...cooler, seconds: 0 } }, 400),
    refused('an upgrade with an unknown effect', { upgrades: change(upgrades, 0, { raises: 'luck' }) }, 400),
    refused('a price below zero', { parts: change(parts, 0, { baseCost: '-40' }) }, 400)
  ])('%s is refused', async (_name, changes, code) => check(changes, code))
  // @spec CAT-PUB-007
  test.each([
    refused('an upgrade called core', { upgrades: change(upgrades, 0, { item: 'core' }) }),
    refused('a project called clock', { upgrades: upgrades.slice(1), research: change(projects, 1, { feature: 'clock' }) }),
    refused('an upgrade called lowPower', { research: projects.slice(0, 1), upgrades: change(upgrades, 0, { item: 'lowPower' }) }),
    refused('a stage called pipelining', { research: projects.slice(0, 2), stages: change(stages, 7, { feature: 'pipelining' }) }),
    refused('an upgrade called overclock', { upgrades: change(upgrades, 0, { item: 'overclock' }) }),
    refused('a clock that raises memory', { upgrades: change(upgrades, 0, { raises: 'memory' }) }),
    refused('a low-power design that raises production', { research: change(projects, 1, { raises: 'production' }) }),
    refused('a project called supercomputer', { stages: stages.slice(0, 7), research: change(projects, 2, { feature: 'supercomputer' }) }),
    refused('two stages that trade places', { stages: change(change(stages, 6, { feature: 'supercomputer' }), 7, { feature: 'server' }) })
  ])('a known ID keeps its meaning: %s is refused', async (_name, changes, code) => check(changes, code))
  // @spec CAT-PUB-008
  test.each([
    refused('power', { parts: change(parts, 2, { from: 'atlantis' }) }), refused('coolers', { cooler: { ...cooler, from: 'atlantis' } }),
    refused('an upgrade', { upgrades: change(upgrades, 3, { from: 'atlantis' }) }), refused('a project', { research: change(projects, 1, { from: 'atlantis' }) }), refused('plans', { planFrom: 'atlantis' }),
    // Another kind of ID is not a stage either.
    refused('an upgrade behind a project', { upgrades: change(upgrades, 3, { from: 'parallelism' }) })
  ])('nothing can wait for a stage that does not exist: %s', async (_name, changes, code) => check(changes, code))
  // @spec CAT-PUB-009
  test('a stage never slows a player down', async () => {
    got(await offer(next({ stages: change(stages, 3, { prices: 100 }) })), 201) // Equal is allowed.
    await check({ stages: change(stages, 3, { prices: 101 }) }, 422)
  })
  // @spec CAT-PUB-010
  test.each([
    refused('core twice and no memory', { parts: change(parts, 1, { item: 'core' }) }), refused('supply twice and no core', { parts: change(parts, 0, { item: 'supply' }) }),
    refused('no power supply', { parts: parts.slice(0, 2) }, 400), refused('a fourth part', { parts: [...parts, parts[0]] }, 400)
  ])('every machine has the three parts once: %s is refused', async (_name, changes, code) => check(changes, code))
  // @spec CAT-PUB-011
  test.each([['speed', 0], ['prices', 0], ['speed', 1.5], ['prices', 1.5], ['speed', -1]])('a stage with %s %s is refused', async (field, value) => check({ stages: change(stages, 3, { [field]: value }) }, 400))
  // Pins: no purchase is ever empty (economy, Parts).
  // @spec CAT-PUB-014
  test.each([
    refused('power from the start, without supplies', { parts: change(parts, 2, { from: undefined }) }), refused('regulators before power', { upgrades: change(upgrades, 4, { from: 'register' }) }),
    refused('low-power design before power', { research: change(projects, 1, { from: 'register' }) })
  ])('nothing for power opens before there is power: %s is refused', async (_name, changes, code) => {
    got(await offer(next({ catalogId: 'machines.3', upgrades: change(upgrades, 4, { from: 'adder' }), research: change(projects, 1, { from: 'adder' }) })), 201) // Together with power is early enough.
    await check(changes, code)
  })
  // @spec CAT-PUB-015
  test.each([
    ['clock speed', (bonus: number) => ({ upgrades: change(upgrades, 0, { bonus }) }), 2], ['regulators', (bonus: number) => ({ upgrades: change(upgrades, 4, { bonus }) }), 2], ['low-power design', (bonusBps: number) => ({ research: change(projects, 1, { bonusBps }) }), 2],
    ['vector units on slow parts', (bonus: number) => ({ parts: parts.map(p => ({ ...p, rate: 1 })), upgrades: upgrades.map(u => ({ ...u, bonus: u.item === 'vector' ? bonus : 500 })) }), 5]
  ] as const)('a bonus that rounding could hide is refused: %s', async (_name, changes, enough) => {
    got(await offer(next({ catalogId: 'machines.3', ...changes(enough) })), 201)
    await check(changes(enough - 1), 422)
  })
})

describe('replacing a rule 2 catalog', () => {
  beforeEach(async () => { await staff.publish(machines) })
  const activate = async (changes: object) => { await staff.stage(next(changes)); return staff.call('POST', '/ops/v1/policies', await staff.policy('activate', 'machines.2')) }
  // @spec CAT-PUB-012
  test.each([
    ['a slower core', { parts: change(parts, 0, { rate: 4 }) }], ['slower memory', { parts: change(parts, 1, { rate: 4 }) }], ['a weaker supply', { parts: change(parts, 2, { rate: 4 }) }],
    ['a shorter cooler', { cooler: { ...cooler, seconds: 899 } }], ['less time away', { awaySeconds: 7199 }], ['less from Overclock', { boost: { ...boost, opsFactor: 2 } }], ['fewer Cycles from Overclock', { boost: { ...boost, cyclesFactor: 1 } }]
  ])('%s would set machines back, so it cannot go live', async (_name, changes) => {
    got(await activate(changes), 409, 'conflict')
    expect((await current()).active.catalogId).toBe('machines.1')
  })
  // @spec CAT-PUB-013
  test.each([
    ['an upgrade', { upgrades: upgrades.slice(1) }], ['a project', { research: projects.slice(0, 2) }], ['a stage', { stages: stages.slice(0, 7) }]
  ])('%s that players may own cannot disappear', async (_name, changes) => {
    got(await activate(changes), 409, 'conflict')
    expect((await current()).active.catalogId).toBe('machines.1')
  })
  // @spec CAT-PUB-012, CAT-PUB-013
  test('new prices, better parts and another stage can go live', async () => {
    const catalog = next({ parts: change(parts, 0, { rate: 9, baseCost: '90' }), awaySeconds: 9000, stages: [...stages, { feature: 'dataCenter', operations: `1${'0'.repeat(27)}`, speed: 100, prices: 80 }] })
    await staff.publish(catalog)
    expect((await current()).active.catalogId).toBe('machines.2')
  })
})

describe('starting on rule 2', () => {
  // @spec CAT-DIST-009
  test('a new save cannot start on rules that were never active', async () => {
    await staff.stage(machines)
    const start = (catalogId: string) => api('POST', '/v1/guests', { ip: uid('ip'), body: { deviceName: 'Phone', registrationSecret: 'c'.repeat(43), catalogId } })
    for (const catalogId of ['machines.1', 'machines.9']) expect(got(await start(catalogId), 409, 'unsupportedVersion').catalogId).toBe('foundation.1')
    await staff.apply('/ops/v1/policies', await staff.policy('activate', 'machines.1'))
    got(await start('machines.1'), 201)
  })
  // The bytes of an app that has not been updated yet stay valid.
  // @spec CAT-DIST-009
  test('a new save can start on replaced rules', async () => {
    await staff.publish(machines)
    expect((await (await Device.guest()).play(active(5))).catalog.catalogId).toBe('foundation.1')
  })
  // Pins: a purchase of several levels is one decision, and stages multiply production and prices (economy, Machines rules).
  // @spec MCH-RUN-002, MCH-RUN-009
  test('the server confirms a rule 2 history with every kind of decision', async () => {
    await staff.publish(machines)
    const d = await Device.guest({ catalogId: 'machines.1' }), batch = take('core', 3, '4480', 1000)
    const events = [wait(1300), batch, take('clock', 1, '6400', 100), wait(12_000), take('supply', 2, '1000', 60)]
    // The last price is wrong, so the server refuses it like any other.
    clock.advance(20_000)
    got(await d.send(events), 422, 'illegalAction')
    const legal = events.slice(0, 4), o = await d.upload(legal)
    expect(o).toMatchObject({ status: 'committed', head: { catalog: { catalogId: 'machines.1' } } })
    expect(o.head.state).toEqual(worth(legal))
    expect(o.head.state).toMatchObject({ cores: 4, speed: '1000', upgrades: [{ item: 'clock', level: 1, bonus: 500 }] })
    expect(got(await d.call('GET', `/v1/decisions/${batch.eventId}`), 200)).toMatchObject({ status: 'accepted', price: '4480' })
  })
})

describe('moving a save to rule 2', () => {
  const busy: Event[] = [active(200), buy('memory', '30'), research('200', 100), repeatOn('2000'), event(150, { kind: 'overclock' }), away(5)]
  // Pins: a version 1 state enters rule 2 in one step without elapsed time (economy, entering from foundation.1).
  // @spec CAT-MIG-001, CAT-MIG-004, MCH-MIG-001
  test('keeps everything the player has and takes no time', async () => {
    const d = await Device.guest(), before = await d.play(...busy), { repeatCeiling, ...kept } = before.state
    expect(before.state).toMatchObject({ job: { level: 1 }, boost: { opsFactor: 3 }, away: { used: 5 }, memory: 2 })
    expect(repeatCeiling).toBe('2000')
    await staff.publish(machines)
    clock.advance(900)
    const after = await migrate(d, 'machines.1')
    expect(after).toMatchObject({ catalog: { catalogId: 'machines.1' }, anchor: before.anchor, position: { generation: 1, revision: before.position.revision + 1 } })
    expect(after.state).toEqual(worth([], kept))
    expect(after.state).toMatchObject({ tick: before.state.tick, cycles: before.state.cycles, operations: before.state.operations, memory: 2, boost: before.state.boost, away: before.state.away, job: { feature: 'parallelism', level: 1 } })
    expect(after.state).not.toHaveProperty('plan')
  })
  // @spec CAT-MIG-001
  test('a machine that passed later goals reaches those stages with the move and plays on', async () => {
    const d = await Device.guest(), before = await d.play(active(126_000))
    await staff.publish(machines)
    const after = await migrate(d, 'machines.1')
    expect(after.state).toMatchObject({ speed: '1000', priceLevel: '640', supplies: 1, cycles: String(640n * BigInt(before.state.cycles)) })
    expect((await d.play(wait(10))).state).toEqual(worth([wait(10)], after.state as never))
  })
  // @spec CAT-MIG-013, CAT-MIG-014, CAT-MIG-004
  test('the next rule 2 catalog keeps speed, prices and points, and stops the plan', async () => {
    await staff.publish(machines)
    const d = await Device.guest({ catalogId: 'machines.1' })
    const before = await d.play(wait(1300), take('clock', 1, '6400', 900), planOn(['parallelism'], '100000', 10)), { plan, ...kept } = before.state
    expect(plan).toEqual({ order: ['parallelism'], ceiling: '100000' })
    const catalog = next({ upgrades: upgrades.map(u => ({ ...u, bonus: u.bonus * 2 })), stages: change(change(stages, 1, { speed: 20, prices: 20 }), 2, { speed: 300, prices: 200 }) })
    await staff.publish(catalog)
    const after = await migrate(d, 'machines.2')
    expect(after.state).toEqual(kept)
    expect(after.state).toMatchObject({ speed: '10', priceLevel: '8', upgrades: [{ item: 'clock', level: 1, bonus: 500 }] })
    const later = await d.play(wait(13_000))
    expect(later.state).toMatchObject({ speed: '3000', priceLevel: '1600' })
    expect(later.state).toEqual(worth([wait(13_000)], after.state as never, catalog))
  })
  // @spec CAT-MIG-012, CAT-ACT-004
  test('a save on rule 2 never goes back to rule 1', async () => {
    const d = await Device.guest()
    await d.play(active(5))
    await staff.publish(machines)
    const head = await migrate(d, 'machines.1')
    await staff.apply('/ops/v1/policies', await staff.policy('rollback', 'foundation.1'))
    got(await moved(d, 'foundation.1'), 409, 'unsupportedVersion')
    expect((await d.sync()).head).toEqual(head)
  })
})

describe('two devices under rule 2', () => {
  /** Both devices play from one save on machines.1. The iPad's version arrives second. */
  async function diverge(start: Event[], phone: Event[], ipad: Event[], passed = 5000) {
    await staff.publish(machines)
    const p = await pair({ catalogId: 'machines.1', play: start }), base = p.phone.head.state
    clock.advance(passed)
    expect((await p.phone.upload(phone)).status).toBe('committed')
    return { ...p, base, outcome: await p.ipad.upload(ipad) }
  }
  const nearAdder = [wait(10_875)]
  // Pins: a stage grants as many power supplies as the machine has cores at that moment (economy, Machines rules).
  // @spec MCH-MERGE-003
  test('a different number of granted supplies is not a conflict', async () => {
    const core = take('core', 1, '320', 5), more = take('core', 1, '1280', 1), bank = take('memory', 1, '240', 1), alone = wait(1000)
    const { outcome, base, phone } = await diverge(nearAdder, [core, more, bank], [alone])
    expect(phone.head.state.supplies).toBe(0) // The phone had not reached Adder yet.
    expect(worth([alone], base).supplies).toBe(1)
    const both = worth([core, more, bank, wait(993)], base)
    expect(both.supplies).toBe(3)
    expect(outcome).toMatchObject({ status: 'committed', head: { state: both } })
  })
  // @spec MCH-MERGE-002, MCH-MERGE-003
  test('a stage that only both devices together reach is not a conflict', async () => {
    const core = take('core', 1, '320', 5), bank = take('memory', 1, '240', 1)
    const { outcome, base, phone } = await diverge(nearAdder, [core, wait(11)], [bank, wait(15)])
    expect([phone.head.state.supplies, worth([bank, wait(15)], base).supplies]).toEqual([0, 0]) // Neither reached Adder alone.
    const both = worth([bank, take('core', 1, '320', 4), wait(11)], base)
    expect(both.supplies).toBe(2)
    expect(outcome).toMatchObject({ status: 'committed', head: { state: both } })
  })
  // Pins: a capacitor bought during Overclock makes it longer at once (economy, Upgrades).
  // @spec MCH-MERGE-003
  test('a capacitor from one device that lengthens the Overclock of the other is not a conflict', async () => {
    const start = overclock(5), longer = take('capacitor', 1, '102400000', 8)
    const { outcome, base } = await diverge([wait(80_000)], [start, wait(30)], [longer, wait(10)])
    expect(worth([start, wait(30)], base)).not.toHaveProperty('boost') // The phone saw it end.
    const both = worth([start, { ...longer, deltaSeconds: 3 }, wait(27)], base)
    expect(both.boost!.endTick).toBe(base.tick + 5 + 70)
    expect(outcome).toMatchObject({ status: 'committed', head: { state: both } })
  })
  // Pins: reaching a stage changes every price at once (economy, Machines rules).
  // @spec MCH-MERGE-002, MCH-MERGE-004
  test('a stage reached sooner together, before a purchase at the old price, asks the player', async () => {
    const early = take('core', 1, '40', 5), late = take('memory', 1, '30', 950)
    const { outcome, base } = await diverge([wait(10)], [early], [late])
    expect(worth([late], base).priceLevel).toBe('1')
    expect(worth([early, wait(945)], base).priceLevel).toBe('8')
    expect(outcome.status).toBe('review')
  })
  // @spec MCH-TIME-004
  test('extra time after a stage and its power supplies is removed without a question', async () => {
    await staff.publish(machines)
    const d = await Device.guest({ catalogId: 'machines.1' })
    await d.play(...nearAdder)
    clock.advance(1000)
    const o = await d.upload([wait(4000)])
    expect(o).toMatchObject({ status: 'committed', trimmedSeconds: 3000, head: { state: { supplies: 1, speed: '1000' } } })
    expect(o.head.state).toEqual(worth([...nearAdder, wait(1000)]))
  })
  // @spec MCH-TIME-005
  test('a stage that needs the missing time holds the whole upload', async () => {
    await staff.publish(machines)
    const d = await Device.guest({ catalogId: 'machines.1' })
    await d.play(...nearAdder)
    clock.advance(10)
    const o = await d.upload([wait(4000)])
    expect(o.status).toBe('review')
    expect((await d.conflict(o.conflictId)).reason).toBe('clock')
  })
  // @spec MCH-CONF-017, MCH-CONF-018
  test('a comparison across rules names the rules of each side, and the older one can be chosen in its moved form', async () => {
    const { phone, ipad } = await pair()
    await staff.publish(machines)
    await migrate(phone, 'machines.1')
    clock.advance(20)
    await phone.upload([overclock(1)])
    const o = await ipad.upload([buy('core', '40', 10)]), c = await ipad.conflict(o.conflictId)
    expect(c).toMatchObject({ reason: 'migration', cloud: { catalog: { catalogId: 'machines.1', digest: await staff.digest(machines) } }, proposed: { catalog: { catalogId: 'machines.1', digest: await staff.digest(machines) } } })
    expect(await ipad.finish(await ipad.resolve(c, 'proposed'))).toMatchObject({ status: 'succeeded' })
    const chosen = (await ipad.sync()).head
    expect(chosen).toMatchObject({ catalog: { catalogId: 'machines.1' }, state: { cores: 2 } })
    expect(chosen.state).toEqual(worth([], expected([active(10), buy('core', '40', 10)])))
  })
})
