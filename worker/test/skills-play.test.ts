import { describe, expect, test } from 'vitest'
import type { DesignsState, SkillsCatalog, SkillsState } from '../../engine/src/contract'
import { Device, active, again, api, buy, clock, designs, edited4, get, got, know, knows, machines, migrate, moved, pair, planOn, quick, quick4, repeatOn, research, seconds, setOrders, skills, staff, story, study, uid, wait, worth4, type Event, type Step } from './support/world'

/** The quick catalog of rule 4 with changes. */
const near = (edit: (c: SkillsCatalog) => void, catalogId = 'machines.4') => { const c = structuredClone(quick4); c.catalogId = catalogId; edit(c); return c }
const last = (c: SkillsCatalog) => c.stages.at(-1)!
/** Late in the game with the quick catalog: every stage but the last, every part, 38 Insights and enough Cycles for anything. */
const opening: Step[] = [[1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [200]]
const orders = (o: object) => ({ kind: 'setOrders' as const, orders: { parts: true, upgrades: true, designs: true, reserveBps: 5000, ...o } })

describe('playing rule 4 on the server', () => {
  // @spec CAT-DIST-009, CAT-PUB-031
  test('a new save starts on machines.3 once it is active', async () => {
    await staff.stage(skills)
    const start = () => api('POST', '/v1/guests', { ip: uid('ip'), body: { deviceName: 'Phone', registrationSecret: 'c'.repeat(43), catalogId: 'machines.3' } })
    got(await start(), 409, 'unsupportedVersion')
    await staff.apply('/ops/v1/policies', await staff.policy('activate', 'machines.3'))
    got(await start(), 201)
  })
  // @spec MCH-RUN-002, MCH-RUN-009
  test('the server confirms a history with every kind of decision, and refuses a skill at a wrong price', async () => {
    await staff.publish(quick4)
    const d = await Device.guest({ catalogId: 'machines.3' })
    const all = story<SkillsState>(quick4, undefined, ...opening, [1, know('dense')], [1, get('copper')], [1, know('labs')], [1, know('notes')], [1, get('clock')], [1, know('refinement')], [1, know('secondLab')], [1, study('cooling')], [1, study('parallelism')], [1, { kind: 'overclock' }],
      [1, know('orders')], [1, know('autoclock')], [1, orders({ designs: false })], [4000, get('clock', 2), 'away'], [1, again('dense', 'orders')], [1, know('longBurst')], [1, { kind: 'planOn', order: ['pipelining'], ceiling: '500' }], [50, { kind: 'planOff' }])
    const wrong = all.events.map(e => e.action.kind === 'learn' && e.action.item === 'dense' ? { ...e, action: { ...e.action, quotedInsights: 1 } } : e)
    clock.advance(seconds(all.events))
    got(await d.send(wrong), 422, 'illegalAction')
    const o = await d.upload(all.events)
    expect(o).toMatchObject({ status: 'committed', head: { catalog: { catalogId: 'machines.3' } } })
    expect(o.head.state).toEqual(all.state)
    expect(o.head.state).toMatchObject({ stateVersion: 4, orders: { designs: false }, insights: 58, rebuild: false })
    expect(o.head.state.skills.map((s: { item: string }) => s.item)).toEqual(['dense', 'longBurst', 'orders'])
    for (const e of all.events) expect(got(await d.call('GET', `/v1/decisions/${e.eventId}`), 200).status).toBe('accepted')
  })
  // Pins: a slice of work can end between any two seconds, but never inside an order (economy, Automation).
  // @spec MCH-RUN-005
  test('an absence with many orders is worth the same when the server works in slices', async () => {
    const c = near(c => { c.awaySeconds = 60_000 })
    await staff.publish(c)
    const d = await Device.guest({ catalogId: 'machines.4' }), all = story<SkillsState>(c, undefined, ...opening, [0, know('orders')], [0, know('autoclock')], [50_000, undefined, 'away'], [5, know('dense')])
    expect(all.state.memory).toBeGreaterThan(1000)
    clock.advance(seconds(all.events))
    expect((await d.upload(all.events)).head.state).toEqual(all.state)
  })
})

describe('moving a save to rule 4', () => {
  /** A higher goal for the last stage, which a machine at the opening is heading for. 60,000 becomes 150,001, so the factor is 3. */
  const further = near(c => { last(c).operations = '150001'; last(c).steps.forEach((s, i) => { s.operations = String(160_000 + i) }) }, 'machines.3')
  const times = (n: string, by: bigint) => String(BigInt(n) * by)
  /** Thousandths move with the balance they belong to. */
  const remainders = (s: SkillsState | DesignsState) => { const of = (whole: string, rest: number) => (BigInt(whole) * 1000n + BigInt(rest)) * 3n; const o = of(s.operations, s.opsRemainder), y = of(s.cycles, s.cyclesRemainder); return { operations: String(o / 1000n), opsRemainder: Number(o % 1000n), cycles: String(y / 1000n), cyclesRemainder: Number(y % 1000n) } }
  // Pins: a version 3 state enters rule 4 in one step without elapsed time and moves with its goal (economy, Goals that move).
  // @spec CAT-MIG-001, CAT-MIG-019, CAT-MIG-004, MCH-MIG-001, MCH-MIG-002
  test('a save of machines.2 keeps everything it has, moves with its goal and takes no time', async () => {
    await staff.publish(quick)
    const d = await Device.guest({ catalogId: 'machines.2' })
    const before = await d.play(...story<DesignsState>(quick, undefined, ...opening, [5, get('copper')], [1, get('bus')], [1, get('clock', 2)], [1, get('cooler')], [1, study('cooling')], [600], [1, study('pipelining')], [1, planOn(['parallelism'], '500').action], [1, { kind: 'overclock' }], [1]).events), s: DesignsState = before.state
    expect(s).toMatchObject({ boost: { endTick: expect.any(Number) }, job: { feature: 'pipelining' }, plan: { order: ['parallelism'] }, research: [{ feature: 'cooling' }] })
    await staff.publish(further)
    const after = await migrate(d, 'machines.3'), { plan, ...kept } = s
    expect(after).toMatchObject({ catalog: { catalogId: 'machines.3' }, anchor: before.anchor, position: { generation: 1, revision: before.position.revision + 1 } })
    expect(after.state).toEqual(worth4([], kept as DesignsState, further))
    const { stateVersion, job, designs: built, ...same } = kept
    expect(after.state).toMatchObject({ ...same, stateVersion: 4, jobs: [job], ...remainders(s), speed: times(s.speed, 3n), priceLevel: times(s.priceLevel, 3n) })
    expect(after.state).toMatchObject({ steps: 24, insights: 58, skills: [], rebuild: true, orders: { parts: true, upgrades: true, designs: true, reserveBps: 5000 }, goal: { feature: 'supercomputer', operations: '150001' } })
    expect(after.state.designs).toEqual(built)
    expect(after.state).not.toHaveProperty('plan')
    expect(after.state).not.toHaveProperty('job')
    expect((await d.play(wait(10))).state).toEqual(worth4([wait(10)], after.state, further))
  })
  // @spec CAT-MIG-001, CAT-MIG-019
  test('an open absence goes on after the move, with the seconds it has used', async () => {
    await staff.publish(quick)
    const d = await Device.guest({ catalogId: 'machines.2' }), before = await d.play(...story<DesignsState>(quick, undefined, ...opening, [3000, undefined, 'away']).events)
    expect(before.state.away).toMatchObject({ used: 3000 })
    await staff.publish(near(c => { c.awaySeconds = 9000 }, 'machines.3'))
    const after = await migrate(d, 'machines.3')
    expect(after.state.away).toEqual(before.state.away)
    const later = await d.play({ ...wait(6000), activity: 'away' })
    expect(later.state.away).toMatchObject({ used: 7200, allowance: 7200 })
  })
  // @spec CAT-MIG-001, CAT-MIG-006, CAT-MIG-019
  test('saves of the first two rules move straight to machines.3', async () => {
    const one = await Device.guest(), first = await one.play(active(126_000), buy('memory', '30'), research('200', 100), repeatOn('2000')), { repeatCeiling, ...kept } = first.state
    expect(repeatCeiling).toBe('2000')
    await staff.publish(machines)
    const two = await Device.guest({ catalogId: 'machines.1' }), second = await two.play(...story(machines, undefined, [1_100_000, get('core', 3)], [5, get('cooler', 2)], [5, study('parallelism')], [5, { kind: 'overclock' }]).events)
    await staff.publish(designs)
    await staff.publish(skills)
    const from1 = await migrate(one, 'machines.3'), from2 = await migrate(two, 'machines.3')
    expect(from1.state).toEqual(worth4([], kept))
    expect(from1.state).toMatchObject({ stateVersion: 4, memory: 2, jobs: [{ feature: 'parallelism', level: 1 }] })
    expect(from2.state).toEqual(worth4([], second.state))
    expect(second.state.unlocks.at(-1).feature).toBe('computer') // So it moves with the goal of Workstation, by 280.
    expect(from2.state).toMatchObject({ tick: second.state.tick, cycles: times(second.state.cycles, 280n), cores: 4, jobs: [second.state.job], boost: { opsBps: 30_000 } })
  })
  // @spec CAT-MIG-019, CAT-MIG-020, CAT-MIG-021, CAT-MIG-024
  test('the next rule 4 catalog keeps skills, steps, settings and an open rebuild, and moves the machine with its goal', async () => {
    await staff.publish(quick4)
    const d = await Device.guest({ catalogId: 'machines.3' })
    const before = await d.play(...story<SkillsState>(quick4, undefined, ...opening, [1, know('orders')], [1, orders({ parts: false, reserveBps: 1000 })], [1, know('longBurst')], [1, know('labs')], [1, know('notes')], [1, study('pipelining')], [1, { kind: 'planOn', order: ['parallelism'], ceiling: '500' }]).events)
    const c = near(c => { last(c).operations = '150001'; last(c).steps.forEach((s, i) => { s.operations = String(160_000 + i) }); Object.assign(last(c), { speed: 7, prices: 5 }); Object.assign(c.stages[2]!, { speed: 9, prices: 9 }) })
    await staff.publish(c)
    const kept = before.state as SkillsState, after = await migrate(d, 'machines.4')
    expect(kept.plan).toBeDefined()
    expect(after.state).toEqual({ ...kept, speed: '3', priceLevel: '3', plan: { order: ['parallelism'], ceiling: '1500' }, goal: { feature: 'supercomputer', operations: '150001' }, ...remainders(kept) })
    expect(after.state).toMatchObject({ steps: 19, insights: 38, rebuild: true, orders: { parts: false, reserveBps: 1000 }, skills: [{ item: 'longBurst' }, { item: 'labs' }, { item: 'notes' }, { item: 'orders' }] })
    const later = await d.play(wait(4000))
    expect(later.state).toMatchObject({ speed: '21', priceLevel: '15', steps: 24 }) // The last stage brings its new factors. That of Adder changed too late.
    expect(later.state).toEqual(worth4([wait(4000)], after.state, c))
  })
  // @spec CAT-MIG-004, CAT-MIG-024
  test.each<[string, boolean, (c: SkillsCatalog) => void]>([
    ['the same prices and a skill for plans', true, c => { c.planSkill = 'labs' }],
    ['another price', false, c => { c.research[0]!.baseCost += '0' }], ['steeper prices', false, c => { const p = c.research[1]!; p.costPower = 3 - p.costPower }], ['more levels', false, c => { c.research[2]!.limit += 1 }]
  ])('a research plan and rules with %s: kept is %s', async (_name, kept, edit) => {
    await staff.publish(quick4)
    const d = await Device.guest({ catalogId: 'machines.3' }), c = near(edit), plan = { order: ['parallelism'], ceiling: '90' }
    await d.play(...story<SkillsState>(quick4, undefined, ...opening, [1, { kind: 'planOn', ...plan }]).events)
    await staff.publish(c)
    const { state } = await migrate(d, 'machines.4')
    if (!kept) return expect(state.plan).toBeUndefined()
    expect(state.plan.order).toEqual(plan.order)
    const changed = story<SkillsState>(c, state, [5, { kind: 'planOn', order: ['pipelining'], ceiling: '70' }])
    expect((await d.play(...changed.events)).state).toMatchObject({ plan: { order: ['pipelining'], ceiling: '70' }, skills: [] })
  })
  // Pins: levels rise to what their points are worth, and the next ones compound (economy, Levels that compound).
  // @spec CAT-MIG-019, ECO-COMP-001, ECO-COMP-004
  test('a save with levels that added up goes on with levels that compound', async () => {
    await staff.publish(quick4)
    const d = await Device.guest({ catalogId: 'machines.3' }), before = await d.play(...story<SkillsState>(quick4, undefined, ...opening, [900, get('clock', 2)], [900, get('clock', 2)]).events), own = before.state.upgrades[0]
    const c = near(c => { Object.assign(c.upgrades.find(u => u.item === 'clock')!, { bonus: 200, compounds: true, growth: 13, limit: 1000 }) })
    await staff.publish(c)
    const after = await migrate(d, 'machines.4'), clock = after.state.upgrades[0]
    expect([own.level, own.bonus]).toEqual([4, 4000])
    expect(clock.level).toBeGreaterThan(4)
    expect(clock.bonus).toBeGreaterThanOrEqual(own.bonus)
    expect(clock.bonus).toBeLessThan(own.bonus + 400)
    expect(after.state).toEqual(worth4([], before.state, c))
    const more = story<SkillsState>(c, after.state, [5, get('clock', 3)])
    expect((await d.play(...more.events)).state).toEqual(more.state)
    expect(more.state.upgrades[0]!.level).toBe(clock.level + 3)
  })
  // @spec CAT-MIG-019, CAT-MIG-020
  test('a rebuild that was used stays used, and the same goals change no balance', async () => {
    await staff.publish(quick4)
    const d = await Device.guest({ catalogId: 'machines.3' }), before = await d.play(...story<SkillsState>(quick4, undefined, ...opening, [1, know('dense')], [1, know('wide')], [1, again('dense')]).events)
    expect(before.state.rebuild).toBe(false)
    await staff.publish(near(() => {}))
    expect((await migrate(d, 'machines.4')).state).toEqual(before.state)
  })
  // @spec CAT-MIG-012, CAT-ACT-004, CAT-PUB-005
  test('a save on rule 4 never goes back to rule 3', async () => {
    await staff.publish(designs)
    const d = await Device.guest({ catalogId: 'machines.2' })
    await d.play(wait(5))
    await staff.publish(skills)
    const head = await migrate(d, 'machines.3')
    await staff.apply('/ops/v1/policies', await staff.policy('rollback', 'machines.2'))
    got(await moved(d, 'machines.2'), 409, 'unsupportedVersion')
    expect((await d.sync()).head).toEqual(head)
    expect((await d.play(wait(5))).state).toEqual(worth4([wait(5)], head.state)) // It still plays and syncs.
  })
})

describe('time that has not passed under rule 4', () => {
  /** A machine that does things by itself, and a claim that is longer than the time that was available. */
  async function claim(available: number, build: (s: SkillsState) => Event[], start: Step[] = [...opening, [0, know('orders')], [0, know('autoclock')]]) {
    await staff.publish(quick4)
    const d = await Device.guest({ catalogId: 'machines.3' }), base: SkillsState = (await d.play(...story<SkillsState>(quick4, undefined, ...start).events)).state, events = build(base)
    clock.advance(available)
    return { d, base, events, outcome: await d.upload(events) }
  }
  // Pins: with the quick catalog Overclock starts after 1,200 seconds away, and an order comes after 1,800.
  // @spec MCH-TIME-015, MCH-TIME-005
  test.each<[string, number, number, Step[]?]>([['an automatic order', 2000, 1700], ['an automatic start of Overclock', 1300, 1100, [...opening, [0, know('orders')], [0, know('autoclock')], [0, orders({ parts: false, upgrades: false, designs: false })]]], ['the second start of Overclock', 3700, 3500]])('%s that needs the extra time holds the upload', async (_name, claimed, available, start) => {
    const { d, outcome } = await claim(available, s => story(quick4, s, [claimed, undefined, 'away']).events, start)
    expect(outcome.status).toBe('review')
    expect(await d.conflict(outcome.conflictId)).toMatchObject({ reason: 'clock', claimedSeconds: claimed, availableSeconds: available })
  })
  // @spec MCH-TIME-015, MCH-TIME-005
  test('a step that needs the extra time holds the upload', async () => {
    const slow: Step[] = [[480]], on = (s: SkillsState, t: number) => story(quick4, s, [t])
    let reach = 1
    const { d, outcome, base } = await claim(1, s => { while (on(s, reach).state.steps === s.steps) reach++; return on(s, reach).events }, slow)
    // Only a step came, no stage, so nothing but the step can be the reason.
    expect(on(base, reach).state).toMatchObject({ steps: base.steps + 1, unlocks: base.unlocks })
    expect(outcome.status).toBe('review')
    expect(await d.conflict(outcome.conflictId)).toMatchObject({ reason: 'clock' })
  })
  // @spec MCH-TIME-015, MCH-TIME-004
  test('extra time after the last order that changes nothing is removed and reported', async () => {
    const { outcome, base } = await claim(2100, s => story(quick4, s, [2300, undefined, 'away']).events)
    expect(outcome).toMatchObject({ status: 'committed', trimmedSeconds: 200 })
    expect(outcome.head.state).toEqual(story(quick4, base, [2100, undefined, 'away']).state)
  })
})

describe('two devices under rule 4', () => {
  type Told = (base: SkillsState) => Event[]
  /** Both devices play from one save. The iPad's version arrives second. */
  async function diverge(phone: Told, ipad: Told, start: Step[] = opening) {
    await staff.publish(quick4)
    const p = await pair({ catalogId: 'machines.3', play: story<SkillsState>(quick4, undefined, ...start).events }), base: SkillsState = p.phone.head.state
    clock.advance(6000)
    const first = await p.phone.upload(phone(base))
    expect(first.status).toBe('committed')
    return { ...p, base, first, outcome: await p.ipad.upload(ipad(base)) }
  }
  const on = (...steps: Step[]): Told => base => story(quick4, base, ...steps).events
  /** What a history is worth. */
  const told = (base: SkillsState, ...steps: Step[]) => story(quick4, base, ...steps).state
  const nameless = ({ boost, jobs, ...s }: any) => ({ ...s, jobs: jobs.map((j: object) => ({ ...j, startId: '' })), ...(boost ? { boost: { ...boost, startId: '' } } : {}) })
  /** The combined save is worth the same as that history, whose decisions have other IDs. */
  const combined = (outcome: any, all: SkillsState) => {
    expect(outcome.status).toBe('committed')
    expect(nameless(outcome.head.state)).toEqual(nameless(all))
  }

  // @spec MCH-MERGE-011
  test('the same skill learned on both devices is never combined, and either version can be kept', async () => {
    const { outcome, ipad, base } = await diverge(on([5, know('dense')], [5]), on([8, know('dense')], [40]))
    expect(outcome.status).toBe('review')
    const c = await ipad.conflict(outcome.conflictId)
    expect(c.reason).toBe('divergence')
    expect(await ipad.finish(await ipad.resolve(c, 'proposed'))).toMatchObject({ status: 'succeeded' })
    expect((await ipad.sync()).head.state).toEqual(told(base, [8, know('dense')], [40]))
  })
  /** Two skills are learned, and the rebuild is still free. */
  const learned: Step[] = [...opening, [0, know('dense')], [0, know('labs')]]
  // Every one of these would be lawful as one history, so only the rule keeps them apart.
  // @spec MCH-MERGE-012
  test.each<[string, Step[], Step[]]>([
    ['a rebuild before a skill', [[5, again('dense')]], [[8, know('longBurst')]]], ['a skill before a rebuild', [[5, know('longBurst')]], [[8, again('dense')]]],
    ['a rebuild that came first on the second device', [[8, know('longBurst')]], [[5, again('dense')]]], ['two rebuilds that drop nothing', [[5, again('dense', 'labs')]], [[8, again('dense', 'labs', 'longBurst')]]],
    ['a skill that the rebuild includes too', [[5, again('dense', 'labs', 'longBurst')]], [[8, know('orders')]]]
  ])('%s asks the player', async (_name, phone, ipad) => {
    const { outcome, base } = await diverge(on(...phone), on(...ipad), learned)
    const [a, b] = [phone[0]!, ipad[0]!].sort((x, y) => x[0] - y[0]) as [Step, Step]
    expect(told(base, a, [3, b[1]]).skills.length).toBeGreaterThan(0)
    expect(outcome.status).toBe('review')
  })
  // @spec MCH-MERGE-012, MCH-MERGE-002
  test('a rebuild and a purchase on the other device are combined', async () => {
    const { outcome, base } = await diverge(on([5, again('dense')]), on([8, get('copper')], [3]), learned)
    combined(outcome, told(base, [5, again('dense')], [3, get('copper')], [3]))
  })

  // @spec MCH-MERGE-013
  test('different skills from both devices are combined', async () => {
    const { outcome, base } = await diverge(on([5, know('dense')], [10, know('wide')]), on([7, know('longBurst')], [9, know('orders')], [4]))
    const all = told(base, [5, know('dense')], [2, know('longBurst')], [8, know('wide')], [1, know('orders')], [4])
    expect(all.skills).toEqual(knows('dense', 'wide', 'longBurst', 'orders').map(s => s.item === 'orders' ? { ...s, bonuses: [1800, 2500] } : s))
    combined(outcome, all)
  })
  // @spec MCH-MERGE-013, MCH-MERGE-004
  test.each<[string, Step[], Step[], Step[]]>([
    ['cost more Insights than there are', ['dense', 'wide', 'planes', 'masks', 'twin', 'longBurst', 'hotBurst', 'nightMode', 'recovery', 'deepSleep'].map((s): Step => [0, know(s)]), [[5, know('labs')], [1, know('notes')]], [[8, know('orders')], [1, know('autoclock')]]],
    ['are the two choices of one place', ['longBurst', 'hotBurst', 'nightMode', 'recovery'].map((s): Step => [0, know(s)]), [[5, know('deepSleep')]], [[8, know('redline')]]]
  ])('different skills that %s ask the player', async (_name, start, phone, ipad) => {
    const { outcome } = await diverge(on(...phone), on(...ipad), [...opening, ...start])
    expect(outcome.status).toBe('review')
  })
  // Pins: learned skills act at once on a running Overclock and on running projects (economy, Skills).
  // @spec MCH-MERGE-013, MCH-MERGE-009
  test('a skill that makes the Overclock and the project of the other device better is not a conflict', async () => {
    const { outcome, base } = await diverge(on([5, study('pipelining')], [1, { kind: 'overclock' }], [6]), on([8, know('longBurst')], [1, know('labs')], [3]))
    const all = told(base, [5, study('pipelining')], [1, { kind: 'overclock' }], [2, know('longBurst')], [1, know('labs')], [3])
    expect(all.boost!.endTick).toBe(base.tick + 6 + 17)
    combined(outcome, all)
  })

  /** A machine that orders by itself, or that also starts Overclock by itself. */
  const orderly: Step[] = [...opening, [0, know('orders')]], both: Step[] = [...orderly, [0, know('autoclock')], [0, orders({ parts: false, upgrades: false, designs: false })]]
  // @spec MCH-MERGE-014, MCH-MERGE-004
  test.each<[string, Step[], Step[], Step[]]>([
    ['an order is missing, because the other device was in use', orderly, [[2000, know('dense')]], [[2000, know('longBurst'), 'away']]],
    ['an order falls on another second', orderly, [[2000, know('dense'), 'away']], [[100, know('longBurst')], [1950, undefined, 'away']]],
    ['an order costs another amount', orderly, [[0, get('core', 5)], [2000, know('dense'), 'away']], [[2000, know('longBurst'), 'away']]],
    ['an order comes that neither device had', opening, [[5, know('orders')]], [[2500, know('dense'), 'away']]],
    ['a start of Overclock is missing', both, [[1300, know('dense')]], [[1300, know('longBurst'), 'away']]],
    ['Overclock starts on another second', both, [[1300, know('dense'), 'away']], [[100, know('longBurst')], [1250, undefined, 'away']]]
  ])('%s, so the player is asked', async (_name, start, phone, ipad) => {
    const { outcome, ipad: d } = await diverge(on(...phone), on(...ipad), start)
    expect(outcome.status).toBe('review')
    expect((await d.conflict(outcome.conflictId)).reason).toBe('divergence')
  })
  // @spec MCH-MERGE-014, MCH-MERGE-002
  test('the same orders on both devices are combined', async () => {
    const { outcome, base } = await diverge(on([2000, know('dense'), 'away']), on([2000, know('longBurst'), 'away'], [5]), [...orderly, [0, know('autoclock')]])
    const all = told(base, [2000, know('dense'), 'away'], [0, know('longBurst')], [5])
    expect(all.upgrades.length).toBeGreaterThan(0)
    combined(outcome, all)
  })

  const none = async (d: Device) => expect((await d.sync()).conflicts).toEqual([])
  // Pins: a device that was only away has made no decision (machine, Combining two versions).
  // @spec MCH-MERGE-015
  test('a device that was only away adopts the history with the decision', async () => {
    const { outcome, ipad, first } = await diverge(on([5, know('dense')], [2000]), on([2500, undefined, 'away']), orderly)
    expect(outcome.status).toBe('committed')
    expect((await ipad.sync()).head).toMatchObject({ position: first.head.position, state: first.head.state, anchor: first.head.anchor })
    await none(ipad)
  })
  // @spec MCH-MERGE-015
  test('a confirmed version that was only away gives way to the one with the decision', async () => {
    const { outcome, phone, base, first } = await diverge(on([2500, undefined, 'away']), on([5, know('dense')], [2000]), orderly)
    expect(first.head.state.upgrades.length).toBeGreaterThan(0)
    expect(outcome.status).toBe('committed')
    const { head } = await phone.sync()
    expect(head.state).toEqual(told(base, [5, know('dense')], [2000]))
    expect(Date.parse(head.anchor!) - head.state.tick * 1000).toBe(Date.parse(first.head.anchor) - first.head.state.tick * 1000) // The rest of the time can still be claimed.
    await none(phone)
  })
  // @spec MCH-MERGE-015
  test('two versions without a decision never ask, and the confirmed one stays', async () => {
    const { outcome, ipad, first } = await diverge(on([2000]), on([2500, undefined, 'away']), orderly)
    expect(outcome.status).toBe('committed')
    expect((await ipad.sync()).head).toMatchObject({ position: first.head.position, state: first.head.state, anchor: first.head.anchor })
    await none(ipad)
  })
  // @spec MCH-MERGE-015, MCH-MERGE-002
  test('time that fits is still added to a version with a decision', async () => {
    const { outcome, base } = await diverge(on([5, know('dense')]), on([900, undefined, 'away']), orderly)
    combined(outcome, told(base, [5, know('dense')], [895, undefined, 'away']))
  })

  // @spec MCH-MERGE-016
  test.each<[string, number, number]>([['the second device', 5, 8], ['the first device', 8, 5]])('the later settings for orders count: from %s', async (_name, phone, ipad) => {
    const { outcome, base } = await diverge(on([phone, orders({ parts: false })]), on([ipad, orders({ designs: false, reserveBps: 100 })]), orderly)
    const late = phone > ipad ? orders({ parts: false }) : orders({ designs: false, reserveBps: 100 })
    combined(outcome, told(base, [8, late]))
    expect(outcome.head.state.orders).toEqual(late.orders)
  })
  /** Close to the next step, with money for a few parts. */
  const early: Step[] = [[400]]
  // @spec MCH-MERGE-017, MCH-MERGE-003
  test('steps that come sooner, or only together, are not a conflict', async () => {
    const phone: Step[] = [[5, get('core', 6)], [40]], ipad: Step[] = [[8, get('memory', 6)], [37]], all: Step[] = [[5, get('core', 6)], [3, get('memory', 6)], [37]]
    const { outcome, base } = await diverge(on(...phone), on(...ipad), early)
    const alone = [phone, ipad].map(s => told(base, ...s).steps), together = told(base, ...all)
    expect(Math.max(...alone)).toBeLessThan(together.steps)
    combined(outcome, together)
  })
  // @spec MCH-MERGE-017
  test('Insights that both devices earned are paid once', async () => {
    const t = 300, { outcome, base } = await diverge(on([5, get('core', 2)], [t]), on([8, get('memory', 2)], [t]), early), all = told(base, [5, get('core', 2)], [3, get('memory', 2)], [t])
    expect(told(base, [5, get('core', 2)], [t]).insights).toBeGreaterThan(base.insights)
    expect(all.steps).toBeGreaterThan(base.steps)
    combined(outcome, all)
  })
  // @spec MCH-MERGE-018
  test('automatic orders do not count as purchases of the player', async () => {
    const { outcome, ipad, base } = await diverge(on([1, get('core')], [1, know('dense')], [2000, undefined, 'away']), on([2, get('memory')], [1, get('clock')], [1, know('dense')], [4000, undefined, 'away']), orderly)
    expect(told(base, [2, get('memory')], [1, get('clock')], [1, know('dense')], [4000, undefined, 'away']).upgrades.length).toBeGreaterThan(1)
    expect(outcome.status).toBe('review')
    expect(await ipad.conflict(outcome.conflictId)).toMatchObject({ cloud: { purchaseCount: 1 }, proposed: { purchaseCount: 2 } })
  })
})
