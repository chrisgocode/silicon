import { describe, expect, test } from 'vitest'
import type { NetworksCatalog, NetworksState, SkillsState } from '../../engine/src/contract'
import { activate, live, offer } from './support/catalog-checks'
import { Device, api, bindings, canonical, fixed, get, gentle, got, job, know, migrate, moved, networks, pick, quick, quick4, quick5, quick6, seconds, clock, staff, story, study, uid, wait, worth5, type Step } from './support/world'
import type { DesignsState } from '../../engine/src/contract'

const near = (edit: (c: NetworksCatalog) => void, c = quick6, catalogId = 'networks.3') => { const next = { ...structuredClone(c), catalogId }; edit(next); return next }
const thought: Step[] = [[1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [700], [2600]]

describe('checking a list with fixed prices', () => {
  // @spec CAT-PUB-069
  test('networks.2 is accepted, served byte for byte and follows networks.1', async () => {
    await staff.publish(gentle)
    await staff.publish(networks)
    await staff.publish({ ...fixed, minimumBuild: 1 })
    expect(await live()).toBe('networks.2')
    expect(canonical(got(await api('GET', '/v1/catalogs/networks.2'), 200))).toBe(canonical({ ...fixed, minimumBuild: 1 }))
  })
  // @spec CAT-PUB-068
  test('a stage that changes prices is refused, up or down', async () => {
    got(await offer(near(c => { c.stages[9]!.speed = 5 }, fixed)), 201)
    for (const prices of [2, 9]) expect(got(await offer(near(c => { c.stages[9]!.prices = prices }, fixed, 'networks.4')), 422, 'illegalAction')).toMatchObject({ reason: 'risingPrices' })
  })
  // @spec CAT-PUB-068
  test('designs that do not stand in the order of their prices are refused', async () => {
    got(await offer(near(c => { c.designs[8]!.baseCost = c.designs[7]!.baseCost }, fixed)), 201)
    expect(got(await offer(near(c => { c.designs[8]!.baseCost = String(BigInt(c.designs[7]!.baseCost) - 1n) }, fixed, 'networks.4')), 422, 'illegalAction')).toMatchObject({ reason: 'unorderedDesigns' })
    // Rule 5 has no such order.
    got(await offer(near(c => { c.designs.reverse() }, networks)), 201)
  })
  // @spec CAT-PUB-069
  test('nothing returns to rule 5', async () => {
    await staff.publish(quick6)
    expect(got(await activate(near(() => {}, quick5)), 409, 'conflict')).toMatchObject({ reason: 'noTestedMigration' })
  })
})

describe('moving a save to fixed prices', () => {
  /** Jobs, a Breakthrough, skills, a plan and every setting under rule 5. */
  const busy = async () => {
    await staff.publish(quick5)
    const d = await Device.guest({ catalogId: 'networks.1' })
    const { state } = await d.play(...story<NetworksState>(quick5, undefined, ...thought, [1, pick('stacked')], [1, know('labs')], [1, know('lanes')], [1, know('secondJob')], [1, job('weather')], [1, job('proteins')], [1, get('link', 3)], [1, get('copper')], [1, get('clock', 2)], [1, study('pipelining')], [1, { kind: 'planOn', order: ['parallelism'], ceiling: '5' }], [5]).events)
    return { d, s: state as NetworksState }
  }
  // Pins: speed, parts, Operations and Cycles change as the economy design says, and nothing else does (economy, Entering rule 6).
  // @spec CAT-MIG-032, CAT-MIG-033, CAT-MIG-001, MCH-MIG-001
  test('a save of networks.1 moves to fixed prices, loses nothing and takes no time', async () => {
    const { d, s } = await busy(), before = d.head
    // Other prices of projects would end a plan between two lists of rule 5.
    const c = near(c => { for (const p of c.research) p.baseCost = '4' }, quick6, 'networks.2')
    await staff.publish(c)
    const head = await migrate(d, 'networks.2'), is = head.state as NetworksState
    expect(head).toMatchObject({ catalog: { catalogId: 'networks.2' }, anchor: before.anchor })
    expect(is).toEqual(worth5([], s, c))
    const { cores, memory, supplies, links, cycles, cyclesRemainder, operations, opsRemainder, plan, goal, steps, insights, stateVersion, speed, priceLevel, ...same } = s
    expect(is).toMatchObject({ ...same, tick: s.tick, stateVersion: 6, priceLevel: '1', plan: { order: ['parallelism'] } })
    for (const k of ['cores', 'memory', 'supplies', 'links'] as const) expect(BigInt(is[k]), k).toBeGreaterThanOrEqual(BigInt(s[k]) * 20n)
    for (const k of ['cycles', 'operations'] as const) expect(BigInt(is[k]), k).toBeGreaterThanOrEqual(BigInt(s[k]))
    expect(BigInt(is.plan!.ceiling)).toBeGreaterThanOrEqual(BigInt(is.cycles)); expect(is.steps).toBeGreaterThanOrEqual(steps)
    expect((await d.play(wait(10))).state).toEqual(worth5([wait(10)], is, c))
  })
  // @spec CAT-MIG-032, CAT-MIG-033
  test('saves of earlier rules move straight to it, and that of rule 4 keeps its plan', async () => {
    await staff.publish(quick)
    const three = await Device.guest({ catalogId: 'machines.2' }), third = await three.play(...story<DesignsState>(quick, undefined, [1500, get('core', 5)], [5, get('copper')], [900]).events)
    await staff.publish(quick4)
    const four = await Device.guest({ catalogId: 'machines.3' }), fourth = await four.play(...story<SkillsState>(quick4, undefined, [1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [600], [0, know('labs')], [1, { kind: 'planOn', order: ['parallelism'], ceiling: '500' }], [1]).events)
    await staff.publish(quick6)
    expect(fourth.state.plan).toBeDefined()
    for (const [d, s] of [[three, third.state], [four, fourth.state]] as const) {
      const { state } = await migrate(d, 'networks.2')
      expect(state).toEqual(worth5([], s, quick6)); expect(state).toMatchObject({ stateVersion: 6, priceLevel: '1', tick: s.tick })
    }
    expect(four.head.state.plan).toMatchObject({ order: ['parallelism'] })
  })
  // @spec CAT-MIG-034
  test('between two lists with fixed prices only the share of the way stays', async () => {
    await staff.publish(quick6)
    const d = await Device.guest({ catalogId: 'networks.2' }), s = (await d.play(...story<NetworksState>(quick6, undefined, ...thought, [1, job('weather')], [9]).events)).state as NetworksState
    const c = near(c => { const last = c.stages.at(-1)!; last.operations = '7500000'; last.steps.forEach((x, i) => { x.operations = String(8_000_000 + i) }) })
    await staff.publish(c)
    const { state } = await migrate(d, 'networks.3'), milli = ((BigInt(s.operations) * 1000n + BigInt(s.opsRemainder)) * 7_500_000n + BigInt(s.goal.operations) - 1n) / BigInt(s.goal.operations)
    expect(state).toEqual({ ...s, steps: state.steps, insights: state.insights, operations: String(milli / 1000n), opsRemainder: Number(milli % 1000n), goal: { feature: 'neuralNetwork', operations: '7500000' } })
    expect(state).toEqual(worth5([], s, c))
  })
  // @spec CAT-MIG-012, CAT-PUB-005
  test('a save with fixed prices never goes back, and still plays', async () => {
    await staff.publish(quick5)
    await staff.publish(quick6)
    const d = await Device.guest({ catalogId: 'networks.2' }), head = await d.play(wait(5))
    await staff.apply('/ops/v1/policies', await staff.policy('rollback', 'networks.1'))
    got(await moved(d, 'networks.1'), 409, 'unsupportedVersion')
    expect((await d.play(wait(5))).state).toEqual(worth5([wait(5)], head.state, quick6))
  })
  // @spec MCH-POS-009
  test('an app that cannot read it is told which build it needs', async () => {
    bindings.RELEASED_BUILD = '8'
    const { d } = await busy()
    await staff.publish(near(c => { c.minimumBuild = 8 }, quick6, 'networks.2'))
    await migrate(d, 'networks.2')
    const sync = (build?: string) => d.call('GET', '/v1/sync', undefined, build ? { headers: { 'Silicon-Build': build } } : {})
    for (const build of [undefined, '7']) expect(got(await sync(build), 409, 'unsupportedVersion')).toMatchObject({ requiredBuild: 8 })
    expect(got(await sync('8'), 200).head.state.stateVersion).toBe(6)
  })
  // @spec MCH-UP-021, MCH-MERGE-014
  test('decisions that were made offline under networks.1 still count after the move', async () => {
    await staff.publish(quick5)
    const d = await Device.guest({ catalogId: 'networks.1' }), s = (await d.play(...story<NetworksState>(quick5, undefined, ...thought).events)).state as NetworksState
    const old = { ...d.head }, later = story<NetworksState>(quick5, s, [60, get('core', 3)], [5])
    await staff.publish(quick6)
    clock.advance(seconds(later.events))
    await migrate(d, 'networks.2')
    const o = await d.settle(await d.call('POST', '/v1/replays', await d.chunk(later.events, { base: old.position, catalogId: 'networks.1', uploadId: uid('late') })))
    expect(o.status).toBe('committed')
    expect((await d.sync()).head.state).toEqual(worth5([], later.state, quick6))
  })
})
