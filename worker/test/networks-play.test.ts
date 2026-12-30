import { describe, expect, test } from 'vitest'
import type { DesignsState, NetworksCatalog, NetworksState, SkillsState } from '../../engine/src/contract'
import { Device, again, automatic, bindings, clock, get, got, job, know, machines, migrate, moved, networks, pair, pick, priced, quick, quick4, quick5, seconds, skillOf5, staff, story, study, uid, wait, worth5, type Event, type Step } from './support/world'

/** The quick catalog of rule 5 with changes. */
const near = (edit: (c: NetworksCatalog) => void = () => {}, catalogId = 'networks.2') => { const c = structuredClone(quick5); c.catalogId = catalogId; edit(c); return c }
const orders = (o: object = {}) => ({ kind: 'setOrders' as const, orders: { parts: true, upgrades: true, designs: true, reserveBps: 5000, ...o } })
/** A machine with every part, at Compute Grid with jobs on offer, or later at Quantum Computer with the Challenge begun. */
const grid: Step[] = [[1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [700]], quantum: Step[] = [...grid, [1200]], thought: Step[] = [...grid, [2600]]
const tell = (base: NetworksState | undefined, ...steps: Step[]) => story<NetworksState>(quick5, base, ...steps)
/** The most Cores that the balance pays for after these steps. */
function most(from: NetworksState, ...steps: Step[]) {
  const { state } = tell(from, ...steps)
  let n = 1
  while (priced(quick5, state, { ...get('core', n + 1) })) n++
  return n
}
/** The quick catalog with every goal of its last stage two and a half times as far, so a machine that was heading for it moves by 3. */
const further = (more: (c: NetworksCatalog) => void = () => {}) => near(c => { const last = c.stages.at(-1)!; last.operations = '7500001'; last.steps.forEach((s, i) => { s.operations = String(8_000_000 + i) }); more(c) })
const times = (n: string, by = 3n) => String(BigInt(n) * by)
/** Thousandths move with the balance they belong to. */
const moves = (s: NetworksState | SkillsState) => { const of = (whole: string, rest: number) => (BigInt(whole) * 1000n + BigInt(rest)) * 3n, o = of(s.operations, s.opsRemainder), y = of(s.cycles, s.cyclesRemainder); return { operations: String(o / 1000n), opsRemainder: Number(o % 1000n), cycles: String(y / 1000n), cyclesRemainder: Number(y % 1000n), speed: times(s.speed), priceLevel: times(s.priceLevel) } }

describe('playing rule 5 on the server', () => {
  // @spec CAT-PUB-049, MCH-RUN-002, MCH-RUN-009
  test('the server confirms a history with every kind of decision, and refuses a job that is not on offer', async () => {
    await staff.publish(quick5)
    const d = await Device.guest({ catalogId: 'networks.1' })
    const all = tell(undefined, ...thought, [1, pick('photonic')], [1, know('lanes')], [1, know('secondJob')], [1, job('weather')], [1, job('proteins')], [1, get('link', 5)], [1, get('backbone')], [1, study('networkTheory')], [1, { kind: 'overclock' }], [1, know('reputation')], [1, know('autoJobs')], [1, automatic(false)], [1, automatic(true)], [2500, undefined, 'away'], [1, again('lanes')], [3])
    const wrong = all.events.map(e => e.action.kind === 'startTask' && e.action.item === 'proteins' ? { ...e, action: { ...e.action, item: 'crash' } } : e)
    clock.advance(seconds(all.events))
    got(await d.send(wrong), 422, 'illegalAction')
    const o = await d.upload(all.events)
    expect(o).toMatchObject({ status: 'committed', head: { catalog: { catalogId: 'networks.1' } } })
    expect(o.head.state).toEqual(all.state)
    expect(o.head.state).toMatchObject({ stateVersion: 5, challengesDone: ['firstThought'], breakthroughs: [{ item: 'photonic' }], links: '11', skills: [{ item: 'lanes' }] })
    expect(o.head.state.tasks.finished.length).toBeGreaterThan(0)
    for (const e of all.events) expect(got(await d.call('GET', `/v1/decisions/${e.eventId}`), 200).status).toBe('accepted')
  })
  // @spec MCH-RUN-005
  test('an absence with many jobs is worth the same when the server works in slices', async () => {
    const c = near(c => { c.awaySeconds = 60_000; for (const s of c.stages) delete s.awaySeconds }, 'networks.1')
    await staff.publish(c)
    const d = await Device.guest({ catalogId: 'networks.1' }), all = story<NetworksState>(c, undefined, ...quantum, [0, know('lanes')], [0, know('secondJob')], [0, know('autoJobs')], [0, know('orders')], [0, know('autoclock')], [50_000, undefined, 'away'], [5, know('dense')])
    expect(all.state.tasks.finished.reduce((n, k) => n + k.count, 0)).toBeGreaterThan(25)
    clock.advance(seconds(all.events))
    expect((await d.upload(all.events)).head.state).toEqual(all.state)
  }, 60_000)
  // @spec MCH-POS-009
  test('an app that cannot read a save of rule 5 is told which build it needs, and gets no state', async () => {
    await staff.publish(quick4)
    const d = await Device.guest({ catalogId: 'machines.3' }), sync = (build?: string) => d.call('GET', '/v1/sync', undefined, build ? { headers: { 'Silicon-Build': build } } : {})
    await d.play(wait(5))
    for (const build of [undefined, '1', '6', '7']) got(await sync(build), 200) // Every build reads rule 4.
    bindings.RELEASED_BUILD = '7'
    await staff.publish(near(c => { c.minimumBuild = 7 }, 'networks.1'))
    got(await sync(), 200) // The save itself has not moved yet.
    await migrate(d, 'networks.1')
    for (const build of [undefined, '1', '6']) {
      const r = await sync(build)
      expect(got(r, 409, 'unsupportedVersion')).toMatchObject({ requiredBuild: 7 })
      expect(r.text).not.toContain('cycles')
    }
    for (const build of ['7', '30000100']) expect(got(await sync(build), 200).head.state.stateVersion).toBe(5)
    got(await sync('seven'), 400, 'badInput')
    // Its unsent decisions are still taken.
    expect(await d.upload([wait(0)])).toMatchObject({ status: 'committed' })
  })
})

describe('moving a save to rule 5', () => {
  // Pins: a version 4 state enters rule 5 in one step without elapsed time and moves with its goal (economy, Networks rules).
  // @spec CAT-MIG-026, CAT-MIG-027, CAT-MIG-031, MCH-MIG-001
  test('a save of rule 4 keeps everything it has, moves with its goal, and its plan goes on', async () => {
    await staff.publish(quick4)
    const d = await Device.guest({ catalogId: 'machines.3' }), learnt = ['dense', 'wide', 'planes', 'masks', 'twin', 'labs', 'notes', 'orders']
    const before = await d.play(...story<SkillsState>(quick4, undefined, [1500, get('core', 5)], [0, get('memory', 5)], [0, get('supply', 5)], [600], ...learnt.map((s): Step => [0, know(s)]), [1, orders({ parts: false, reserveBps: 1000 })], [1, get('copper')], [1, get('clock', 2)], [1, study('pipelining')], [1, { kind: 'planOn', order: ['parallelism', 'pipelining'], ceiling: '500' }], [1, { kind: 'overclock' }], [1]).events), s: SkillsState = before.state
    expect(s).toMatchObject({ boost: { endTick: expect.any(Number) }, jobs: [{ feature: 'pipelining' }], plan: { order: ['parallelism', 'pipelining'] }, goal: { feature: 'supercomputer' } })
    // Supercomputer, which it has reached and still had as its goal, is 3 times as far, and no other stage comes within reach.
    const c = near(c => { const i = 7; c.stages.forEach((x, k) => { if (k < i) return; const goal = 180_000 * 4 ** (k - i); x.operations = String(goal); x.steps.forEach((y, n) => { y.operations = String(goal + 1000 * (n + 1)) }) }) }, 'networks.1')
    await staff.publish(c)
    const after = await migrate(d, 'networks.1')
    expect(after).toMatchObject({ catalog: { catalogId: 'networks.1' }, anchor: before.anchor, position: { generation: 1, revision: before.position.revision + 1 } })
    expect(after.state).toEqual(worth5([], s, c))
    const { cores, memory, supplies, designs, stateVersion, skills, plan, goal, insights, upgrades, ...same } = s
    expect(after.state).toMatchObject({ ...same, ...moves(s), stateVersion: 5, cores: String(cores), memory: String(memory), supplies: String(supplies), links: '0', designs: designs.map(x => ({ item: x.item, bonuses: [x.bonus] })), goal: { feature: 'dataCenter', operations: '720000' } })
    // Twin circuits became stronger. Everything else is as it was, and the new projects are not in the plan.
    expect(after.state.plan).toEqual({ order: ['parallelism', 'pipelining'], ceiling: '1500' })
    expect(after.state.skills).toEqual(skills.map(k => ({ ...k, bonuses: k.bonuses.map((b, i) => Math.max(b, skillOf5(k.item, c).effects[i]!.bonus)) })))
    expect(after.state.skills.find((k: { item: string }) => k.item === 'twin').bonuses[0]).toBeGreaterThan(skills.find(k => k.item === 'twin')!.bonuses[0]!)
    expect(after.state).toMatchObject({ tasks: { running: [], finished: [], labSeconds: 0, auto: true }, challengesDone: [], breakthroughs: [] })
    expect(after.state).not.toHaveProperty('challenge')
    expect(insights).toBeLessThanOrEqual(after.state.insights)
    expect((await d.play(wait(10))).state).toEqual(worth5([wait(10)], after.state, c))
  })
  // @spec CAT-MIG-026, CAT-MIG-001
  test('saves of the first three rules move straight to rule 5', async () => {
    await staff.publish(machines)
    const two = await Device.guest({ catalogId: 'machines.1' }), second = await two.play(...story(machines, undefined, [1_100_000, get('core', 3)], [5, get('cooler', 2)], [5, study('parallelism')]).events)
    await staff.publish(quick)
    const three = await Device.guest({ catalogId: 'machines.2' }), third = await three.play(...story<DesignsState>(quick, undefined, [1500, get('core', 5)], [5, get('copper')], [900]).events)
    await staff.publish(quick5)
    for (const [d, s] of [[two, second.state], [three, third.state]] as const) {
      const { state } = await migrate(d, 'networks.1')
      expect(state).toEqual(worth5([], s, quick5))
      expect(state).toMatchObject({ stateVersion: 5, tick: s.tick, cores: String(s.cores) })
    }
  })
  /** Two jobs, a Breakthrough, skills, links and every setting, under networks.1. */
  const busy = async () => {
    await staff.publish(quick5)
    const d = await Device.guest({ catalogId: 'networks.1' })
    const { state } = await d.play(...tell(undefined, ...thought, [1, pick('stacked')], [1, know('labs')], [1, know('lanes')], [1, know('secondJob')], [1, know('autoJobs')], [1, job('weather')], [1, job('proteins')], [3700], [1, job('traffic')], [1, job('primes')], [1, automatic(false)], [1, get('link', 3)], [1, { kind: 'planOn', order: ['parallelism'], ceiling: '500' }], [5]).events)
    expect(state).toMatchObject({ tasks: { auto: false, running: [{ item: 'traffic' }, { item: 'primes' }], finished: [{ item: 'weather', count: 1 }, { item: 'proteins', count: 1 }] }, breakthroughs: [{ item: 'stacked' }], challengesDone: ['firstThought'], plan: {} })
    return { d, s: state as NetworksState }
  }
  // @spec CAT-MIG-026, CAT-MIG-028, CAT-MIG-030, CAT-MIG-031
  test('between two catalogs of rule 5 jobs, links, Breakthroughs and settings stay, and only the factor of the goal moves them', async () => {
    const { d, s } = await busy(), c = further(c => { c.tasks.lengths.forEach(l => { l.seconds += 600; l.cyclesBps *= 2; l.labBps *= 2 }); for (const k of c.tasks.kinds) k.insights = 3; skillOf5('lanes', c).effects[0]!.bonus = 5; skillOf5('secondJob', c).effects[1]!.bonus = 4000; c.breakthroughs[1]!.effects[0]!.bonus = 5 })
    await staff.publish(c)
    const { state } = await migrate(d, 'networks.2'), was = s.tasks
    expect(state).toEqual(worth5([], s, c))
    expect(state).toEqual({
      ...s, ...moves(s), goal: { feature: 'neuralNetwork', operations: '7500001' }, plan: { order: ['parallelism'], ceiling: '1500' },
      // The pay of a running job moves too, but neither its length nor the Insights of a kind that is done.
      tasks: { ...was, running: was.running.map(t => ({ ...t, size: times(t.size), done: times(t.done), pay: times(t.pay) })) },
      skills: s.skills.map(k => k.item === 'secondJob' ? { ...k, bonuses: [1, 4000] } : k)
    })
    // From now on: a kind that ends for the first time pays the new Insights, and a new start has the new length.
    const more = story<NetworksState>(c, state, [2400], [1, job('search')], [1])
    expect(more.state).toMatchObject({ insights: s.insights + 3, tasks: { running: [{ item: 'primes', seconds: 7200 }, { item: 'search', seconds: 3000 }] } })
    expect((await d.play(...more.events)).state).toEqual(more.state)
  })
  // @spec CAT-MIG-026, CAT-MIG-028
  test('a running Challenge moves with the goal and keeps its share of the work', async () => {
    await staff.publish(quick5)
    const d = await Device.guest({ catalogId: 'networks.1' }), s: NetworksState = (await d.play(...tell(undefined, ...quantum).events)).state
    expect(s.challenge).toMatchObject({ item: 'firstThought' })
    await staff.publish(further(c => { c.challenges[0]!.operations = '5' }))
    expect((await migrate(d, 'networks.2')).state.challenge).toEqual({ item: 'firstThought', goal: times(s.challenge!.goal), done: times(s.challenge!.done) })
  })
  // @spec CAT-MIG-027
  test.each<[string, boolean, (c: NetworksCatalog) => void]>([
    ['another project', true, c => { c.research.push({ ...c.research[0]!, feature: 'optics', name: 'Optics' }) }], ['another price of a project outside the plan', true, c => { c.research.find(p => p.feature === 'cooling')!.baseCost = '7' }],
    ['another price', false, c => { c.research.find(p => p.feature === 'parallelism')!.baseCost = '7' }], ['more levels', false, c => { c.research.find(p => p.feature === 'parallelism')!.limit += 1 }]
  ])('a plan and rules with %s: kept is %s', async (_name, kept, edit) => {
    const { d, s } = await busy()
    await staff.publish(near(edit))
    const { state } = await migrate(d, 'networks.2')
    if (kept) expect(state.plan).toEqual(s.plan); else expect(state.plan).toBeUndefined()
  })
  // @spec CAT-MIG-012, CAT-PUB-005
  test('a save on rule 5 never goes back to rule 4, and still plays', async () => {
    await staff.publish(quick4)
    await staff.publish(quick5)
    const d = await Device.guest({ catalogId: 'networks.1' }), head = await d.play(wait(5))
    await staff.apply('/ops/v1/policies', await staff.policy('rollback', 'machines.3'))
    got(await moved(d, 'machines.3'), 409, 'unsupportedVersion')
    expect((await d.play(wait(5))).state).toEqual(worth5([wait(5)], head.state, quick5))
  })
  // @spec MCH-UP-021
  test('decisions that were sent before the move can be sent again in their old form', async () => {
    await staff.publish(quick4)
    const d = await Device.guest({ catalogId: 'machines.3' }), { events } = story<SkillsState>(quick4, undefined, [1500, get('core', 5)], [3, get('memory', 2)], [2]), key = uid('repeat')
    clock.advance(seconds(events))
    const chunk = await d.chunk(events, { uploadId: 'sent-twice' }), first = await d.settle(await d.call('POST', '/v1/replays', chunk, { key }))
    expect(first.status).toBe('committed')
    expect(events[0]!.action).toHaveProperty('levels', 5)
    await staff.publish(quick5)
    await d.sync()
    const { state } = await migrate(d, 'networks.1')
    // With the same key, and with another one after the app was restarted.
    for (const again of [key, uid('repeat')]) expect(await d.settle(await d.call('POST', '/v1/replays', chunk, { key: again }))).toMatchObject({ status: 'committed', uploadId: 'sent-twice' })
    expect((await d.sync()).head.state).toEqual(state)
    // The same decision with its number as text is another content.
    const altered = { ...chunk, uploadId: 'sent-otherwise', events: chunk.events.map(e => 'levels' in e.action ? { ...e, action: { ...e.action, levels: String(e.action.levels) } } : e) }
    expect((await d.call('POST', '/v1/replays', altered)).status).toBe(409)
  })
})

describe('time that has not passed under rule 5', () => {
  async function claim(available: number, start: Step[], ...steps: Step[]) {
    await staff.publish(quick5)
    const d = await Device.guest({ catalogId: 'networks.1' }), base: NetworksState = (await d.play(...tell(undefined, ...start).events)).state, all = tell(base, ...steps)
    clock.advance(available)
    return { base, all, outcome: await d.upload(all.events) }
  }
  // @spec MCH-TIME-016, MCH-TIME-004
  test.each<[string, Step[], number, Step[], (s: NetworksState) => unknown]>([
    ['the end of a job', [...grid, [0, job('weather')]], 2300, [[2500]], s => s.tasks.finished.length],
    ['an automatic start', [...grid, [0, know('lanes')], [0, know('autoJobs')], [0, job('weather')]], 2300, [[2500, undefined, 'away']], s => s.tasks.running[0]?.item],
    ['the end of a Challenge', [...grid, [2350]], 100, [[250]], s => s.challengesDone.length],
    // Lab time from the job ends the project a second later.
    ['the end of a project that lab time shortens', [...grid, [0, job('weather')], [2400], [0, job('traffic')], [2400], [0, study('cooling')], [0, job('search')]], 300, [[2500]], s => s.jobs.length]
  ])('%s that needs the extra time holds nothing up', async (_name, start, available, steps, differs) => {
    const { outcome, base, all } = await claim(available, start, ...steps), short = tell(base, steps[0]![2] ? [available, undefined, 'away'] : [available])
    expect(differs(all.state)).not.toEqual(differs(short.state))
    expect(outcome).toMatchObject({ status: 'committed', trimmedSeconds: steps[0]![0] - available })
    expect(outcome.head.state).toEqual(short.state)
  })
  // @spec MCH-TIME-016, MCH-TIME-005
  test('the end of a project that no lab time shortened still asks', async () => {
    // Nothing else happens in the seconds that are taken away.
    const { outcome, base, all } = await claim(500, [...grid, [0, study('cooling')]], [700]), short = tell(base, [500]).state
    expect([short.jobs.length, all.state.jobs.length]).toEqual([1, 0]); expect([all.state.steps, all.state.tasks.finished]).toEqual([short.steps, []])
    expect(outcome.status).toBe('review')
  })
  // @spec MCH-TIME-016, MCH-TIME-005
  test('a purchase that only the pay of such a job allows still asks', async () => {
    const poor: Step[] = [...grid, [0, know('lanes')], [0, job('weather')]]
    await staff.publish(quick5)
    const d = await Device.guest({ catalogId: 'networks.1' }), base: NetworksState = (await d.play(...tell(undefined, ...poor).events)).state
    const n = most(base, [2500])
    expect(n).toBeGreaterThan(most(tell(undefined, ...poor.slice(0, -1)).state, [2500]))
    clock.advance(2300)
    expect((await d.upload(tell(base, [2500, get('core', n)]).events)).status).toBe('review')
  })
})

describe('two devices under rule 5', () => {
  /** Both devices play from one save. The iPad's version arrives second. */
  async function diverge(phone: Step[], ipad: Step[], start: Step[] = grid) {
    await staff.publish(quick5)
    const p = await pair({ catalogId: 'networks.1', play: tell(undefined, ...start).events }), base: NetworksState = p.phone.head.state, old = p.ipad.head
    clock.advance(20_000)
    const mine = tell(base, ...phone).events, theirs = tell(base, ...ipad).events, first = await p.phone.upload(mine)
    expect(first.status).toBe('committed')
    return { ...p, base, old, first, mine, theirs, outcome: await p.ipad.upload(theirs) }
  }
  const nameless = ({ boost, jobs, tasks, ...s }: any) => ({ ...s, jobs: jobs.map((j: object) => ({ ...j, startId: '' })), tasks: { ...tasks, running: tasks.running.map((t: object) => ({ ...t, startId: '' })) }, ...(boost ? { boost: { ...boost, startId: '' } } : {}) })
  /** The combined save is worth the same as that history, whose decisions have other IDs. */
  const combined = (outcome: any, base: NetworksState, ...steps: Step[]) => {
    expect(outcome.status).toBe('committed')
    expect(nameless(outcome.head.state)).toEqual(nameless(tell(base, ...steps).state))
  }
  const receipt = async (d: Device, e: Event) => got(await d.call('GET', `/v1/decisions/${e.eventId}`), 200)
  const network: Step[] = [...grid, [0, know('lanes')]], two: Step[] = [...network, [0, know('secondJob')]], alone: Step[] = [...network, [0, know('autoJobs')]]
  const none = async (d: Device) => expect((await d.sync()).conflicts).toEqual([])

  // @spec MCH-MERGE-019
  test('a job that is bigger, later or not yet done in the combined history is not a conflict', async () => {
    // The phone's job runs while the iPad makes the machine faster. Its Overclock would have shortened the job.
    const { outcome, base, ipad } = await diverge([[5, get('memory', 3)], [1, job('weather')], [2399]], [[2, get('core', 3)], [1000, { kind: 'overclock' }], [100]])
    combined(outcome, base, [2, get('core', 3)], [3, get('memory', 3)], [1, job('weather')], [996, { kind: 'overclock' }], [1403])
    await none(ipad)
  })
  // @spec MCH-MERGE-019
  test('a job that ended on one device only is not a conflict', async () => {
    const { outcome, base } = await diverge([[5, know('dense')], [2700]], [[3, know('longBurst')], [2300]], [...grid, [0, job('weather')]])
    combined(outcome, base, [3, know('longBurst')], [2, know('dense')], [2700])
  })
  // @spec MCH-MERGE-019
  test.each<[string, Step[], number]>([['starts', [...grid, [700]], 200], ['ends', [...grid, [2100]], 200]])('a Challenge that %s sooner together is not a conflict', async (_name, start, wait) => {
    const { outcome, base } = await diverge([[5, get('core', 9)], [wait]], [[8, get('memory', 9)], [wait - 3]], start), all: Step[] = [[5, get('core', 9)], [3, get('memory', 9)], [wait - 3]]
    const seen = (s: Step[]) => { const { challenge, challengesDone } = tell(base, ...s).state; return [challenge?.done, challengesDone.length] }
    expect(seen(all)).not.toEqual(seen([[5, get('core', 9)], [wait]]))
    combined(outcome, base, ...all)
  })
  // Pins: lab time shortens the project that runs, so its end moves with the job (economy, Jobs).
  // @spec MCH-MERGE-019
  test('a project that lab time from a job shortens may end at another time', async () => {
    const lab: Step[] = [...two, [0, job('weather')], [2400], [0, job('traffic')], [2400], [0, study('cooling')], [0, job('search')]], { outcome, base } = await diverge([[5, get('core', 2)], [2450]], [[3, get('memory', 2)], [2430]], lab)
    combined(outcome, base, [3, get('memory', 2)], [2, get('core', 2)], [2450])
  })
  // @spec MCH-MERGE-019, MCH-MERGE-004
  test('a purchase that only a missing pay allowed still asks the player', async () => {
    const start = tell(undefined, ...network).state, n = most(start, [5, job('weather')], [2420])
    expect(n).toBeGreaterThan(most(start, [2425]))
    const { outcome } = await diverge([[2, job('proteins')], [5]], [[5, job('weather')], [2420, get('core', n)], [1]], network)
    expect(outcome.status).toBe('review')
  })

  // @spec MCH-MERGE-020, MCH-MERGE-026
  test.each<[string, Step[], Step, Step, string]>([
    ['the same job on both devices', network, [5, job('weather')], [8, job('weather')], 'locked'], ['two jobs for one slot', network, [5, job('weather')], [8, job('proteins')], 'slotBusy'],
    ['the same job although two can run', two, [5, job('weather')], [8, job('weather')], 'locked']
  ])('%s: the later start is left out, and the rest is combined', async (_name, start, phone, ipad, reason) => {
    const { outcome, base, ipad: d, phone: p, theirs, mine } = await diverge([phone, [10, know('dense')]], [ipad, [4, know('longBurst')]], start)
    combined(outcome, base, phone, [7, know('longBurst')], [3, know('dense')])
    expect(await receipt(d, theirs[0]!)).toMatchObject({ status: 'leftOut', reason })
    expect(await receipt(d, theirs[1]!)).toMatchObject({ status: 'accepted' })
    for (const e of mine) expect(await receipt(p, e)).toMatchObject({ status: 'accepted' })
    const page = got(await d.call('GET', `/v1/replays/${outcome.uploadId}/receipts`), 200)
    expect(page.items.map((r: { status: string }) => r.status)).toEqual(['leftOut', 'accepted'])
    await none(d)
  })
  // @spec MCH-MERGE-020
  test('a start of the confirmed version that comes later is the one left out', async () => {
    const { outcome, base, phone, mine } = await diverge([[8, job('proteins')], [9, know('dense')]], [[5, job('weather')], [2, know('longBurst')]], network)
    combined(outcome, base, [5, job('weather')], [2, know('longBurst')], [10, know('dense')])
    expect(await receipt(phone, mine[0]!)).toMatchObject({ status: 'leftOut', reason: 'slotBusy' })
  })
  // Pins: the server works through 128 decisions at a time, and starts again from the first after leaving one out (machine, Replay).
  // @spec MCH-MERGE-020
  test('a start is also left out after more than a hundred other decisions', async () => {
    const set = (i: number): Step => [1, orders({ reserveBps: i })], buy = (i: number): Step => [1, i % 9 ? orders({ reserveBps: 100 * i }) : get('core')], ticks = Array.from({ length: 80 }, (_, i) => i)
    const { outcome, base } = await diverge([...ticks.map(buy), [5, job('weather')], [60]], [...ticks.map(set), [8, job('weather')], [40]], [...network, [0, know('orders')]])
    combined(outcome, base, ...ticks.flatMap(i => [buy(i), [0, set(i)[1]] as Step]), [5, job('weather')], [60])
  })
  // @spec MCH-MERGE-020
  test('two different jobs with two slots are both kept', async () => {
    const { outcome, base } = await diverge([[5, job('weather')], [10]], [[8, job('proteins')], [7]], two)
    combined(outcome, base, [5, job('weather')], [3, job('proteins')], [7])
  })
  // @spec MCH-MERGE-021, MCH-MERGE-019
  test.each<[string, Step[], Step[], Step[]]>([
    ['comes a little later', [[2600, know('dense'), 'away']], [[100, know('longBurst')], [2500, undefined, 'away']], [[100, know('longBurst')], [2500, know('dense'), 'away']]],
    ['is missing, because the other device was in use', [[2600, know('dense')]], [[2600, know('longBurst'), 'away']], [[2600, know('dense')], [0, know('longBurst')]]],
    ['is of another kind', [[5, job('proteins')], [2600, know('dense'), 'away']], [[2605, know('longBurst'), 'away']], [[5, job('proteins')], [2600, know('dense'), 'away'], [0, know('longBurst')]]]
  ])('a job started by the machine itself that %s is not a conflict', async (_name, phone, ipad, all) => {
    const { outcome, base, ipad: d } = await diverge(phone, ipad, alone)
    const own = (s: Step[]) => JSON.stringify(tell(base, ...s).state.tasks.running.map(({ item, size, done }) => [item, size, done]))
    expect(own(phone) === own(all) && own(ipad) === own(all)).toBe(false)
    combined(outcome, base, ...all)
    await none(d)
  })

  // @spec MCH-MERGE-022, MCH-MERGE-004
  test('different Breakthroughs for one choice ask the player', async () => {
    const { outcome, ipad } = await diverge([[5, pick('photonic')], [3]], [[8, pick('stacked')], [3]], thought)
    expect(outcome.status).toBe('review')
    const c = await ipad.conflict(outcome.conflictId)
    expect(c).toMatchObject({ reason: 'divergence', cloud: { state: { breakthroughs: [{ item: 'photonic' }] } }, proposed: { state: { breakthroughs: [{ item: 'stacked' }] } } })
    expect(await ipad.finish(await ipad.resolve(c, 'proposed'))).toMatchObject({ status: 'succeeded' })
    expect((await ipad.sync()).head.state.breakthroughs).toMatchObject([{ item: 'stacked' }])
  })
  // @spec MCH-MERGE-027, MCH-MERGE-026
  test.each<[string, number, number]>([['the second device', 5, 8], ['the first device', 8, 5]])('the same Breakthrough on both devices counts once, and the later choice of %s is left out', async (_name, one, other) => {
    const { outcome, base, phone, ipad, mine, theirs } = await diverge([[one, pick('stacked')], [20 - one, know('dense')]], [[other, pick('stacked')], [15 - other, know('longBurst')]], thought)
    combined(outcome, base, [5, pick('stacked')], [10, know('longBurst')], [5, know('dense')])
    const [first, late] = [await receipt(phone, mine[0]!), await receipt(ipad, theirs[0]!)].sort((a, b) => a.status.localeCompare(b.status))
    expect([first.status, late.status]).toEqual(['accepted', 'leftOut'])
    expect((one > other ? await receipt(phone, mine[0]!) : await receipt(ipad, theirs[0]!)).status).toBe('leftOut')
  })
  // @spec MCH-MERGE-023
  test.each<[string, number, number]>([['the second device', 5, 8], ['the first device', 8, 5]])('the later switch for automatic jobs counts: from %s', async (_name, one, other) => {
    const { outcome, base } = await diverge([[one, automatic(false)], [20 - one]], [[other, automatic(true)], [20 - other]], alone)
    combined(outcome, base, [8, automatic(one < other)], [12])
    expect(outcome.head.state.tasks.auto).toBe(one < other)
  })
  // @spec MCH-MERGE-028, MCH-MERGE-026
  test.each<[string, Step[], Step, Step]>([
    ['orders', [...grid, [0, know('orders')], [0, know('dense')]], [5, again('dense')], [8, orders({ parts: false })]], ['automatic jobs', [...alone, [0, know('dense')]], [5, again('dense')], [8, automatic(false)]]
  ])('a setting for %s whose skill the other device took back is left out', async (_name, start, phone, ipad) => {
    const { outcome, base, ipad: d, theirs } = await diverge([phone, [20]], [ipad, [2, get('core')], [10]], start)
    combined(outcome, base, phone, [5, get('core')], [15])
    expect(await receipt(d, theirs[0]!)).toMatchObject({ status: 'leftOut', reason: 'locked' })
    await none(d)
  })
  // @spec MCH-MERGE-024
  test('another number of links that come with a stage is not a conflict', async () => {
    const theirs: Step[] = [[8, get('memory', 9)], [497]], all: Step[] = [[5, get('core', 9)], [3, get('memory', 9)], [497]]
    const { outcome, base, ipad } = await diverge([[5, get('core', 9)], [500]], theirs, [[1500, get('core', 5)], [0, get('memory', 5)]])
    expect([tell(base, ...theirs), tell(base, ...all)].map(h => h.state.links)).toEqual(['6', '15'])
    combined(outcome, base, ...all)
    await none(ipad)
  })
  // @spec MCH-MERGE-025
  test('jobs that the machine started do not count as purchases of the player', async () => {
    const { outcome, ipad, base } = await diverge([[1, get('core')], [1, get('copper')], [9000, undefined, 'away']], [[2, get('memory')], [1, get('clock')], [1, get('copper')], [9000, undefined, 'away']], alone)
    expect(tell(base, [9000, undefined, 'away']).state.tasks.finished.length).toBeGreaterThan(0)
    expect(outcome.status).toBe('review')
    expect(await ipad.conflict(outcome.conflictId)).toMatchObject({ cloud: { purchaseCount: 2 }, proposed: { purchaseCount: 3 } })
  })

  // Pins: what a combination left out goes back to its place when the device builds on it (machine, Jobs never split a save).
  // @spec MCH-UP-020
  test('a device that never saw the combination can go on from the job that was left out', async () => {
    const { outcome, base, ipad, old, theirs } = await diverge([[3, job('weather')], [2500, know('dense')]], [[5, job('weather')], [10, know('longBurst')]], network)
    expect(await receipt(ipad, theirs[0]!)).toMatchObject({ status: 'leftOut' })
    expect(outcome.status).toBe('committed')
    // Its own weather job is done by then, so Traffic is next. Without that job the server would find Traffic locked.
    const own = tell(tell(base, [5, job('weather')], [10, know('longBurst')]).state, [2600, job('traffic')], [4])
    const later = await ipad.upload(own.events, { base: old.position, catalogId: 'networks.1' })
    combined(later, base, [3, job('weather')], [12, know('longBurst')], [2488, know('dense')], [112, job('traffic')], [4])
    expect(await receipt(ipad, own.events[0]!)).toMatchObject({ status: 'accepted' })
  })
  // @spec MCH-MERGE-026
  test('a job that was left out counts as accepted once the player keeps the version that has it', async () => {
    const { outcome, base, phone, ipad, old, theirs } = await diverge([[3, job('weather')], [2500, know('dense')]], [[5, job('weather')], [10, know('longBurst')]], network)
    expect(outcome.status).toBe('committed')
    expect(await receipt(ipad, theirs[0]!)).toMatchObject({ status: 'leftOut', reason: 'locked' })
    // Both buy the same Core now, which nobody can combine.
    await phone.sync(); const now = (await phone.sync()).head
    expect(await phone.upload(tell(now.state, [40, get('core')]).events, { base: now.position, catalogId: 'networks.1' })).toMatchObject({ status: 'committed' })
    const own = tell(tell(base, [5, job('weather')], [10, know('longBurst')]).state, [2600, get('core')]), later = await ipad.upload(own.events, { base: old.position, catalogId: 'networks.1' })
    expect(later.status).toBe('review')
    const shown = await ipad.conflict(later.conflictId)
    expect(shown.proposed.state).toEqual(own.state)
    expect(await receipt(ipad, theirs[0]!)).toMatchObject({ status: 'leftOut' })
    expect(await ipad.finish(await ipad.resolve(shown, 'proposed'))).toMatchObject({ status: 'succeeded' })
    const kept = await receipt(ipad, theirs[0]!)
    expect(kept.status).toBe('accepted'); expect(kept.reason).toBeUndefined()
  })
  // Pins: a device that adopted the combined save does not build on the left-out decision any more.
  // @spec MCH-UP-020
  test('a device that adopted the combination goes on without the job that was left out', async () => {
    const { base, first, phone, ipad } = await diverge([[3, job('weather')], [2500, know('dense')]], [[5, job('proteins')], [10, know('longBurst')]], network)
    const seen = ipad.head, step = (from: NetworksState, ...steps: Step[]) => tell(from, ...steps).events
    // The phone has not heard of the combination and is confirmed first, so the iPad's save is no longer part of the confirmed line.
    combined(await phone.upload(step(first.head.state, [40, know('wide')]), { base: first.head.position, catalogId: 'networks.1' }), base, [3, job('weather')], [12, know('longBurst')], [2488, know('dense')], [40, know('wide')])
    // Had the Proteins job run, it would hold the only slot here.
    const later = await ipad.upload(step(seen.state, [50, job('traffic')], [2]), { base: seen.position, catalogId: 'networks.1' })
    combined(later, base, [3, job('weather')], [12, know('longBurst')], [2488, know('dense')], [40, know('wide')], [10, job('traffic')], [2])
  })
})

describe('two devices on different catalogs', () => {
  const c = further()
  /** The phone moves to networks.2 and may go on. The iPad has not heard of it. */
  async function apart(phone: Step[], ipad: Step[], before: Step[] = [], start: Step[] = grid) {
    await staff.publish(quick5)
    const p = await pair({ catalogId: 'networks.1', play: tell(undefined, ...start).events }), base: NetworksState = p.phone.head.state, old = p.ipad.head
    clock.advance(20_000)
    if (before.length) await p.phone.upload(tell(base, ...before).events)
    await staff.publish(c)
    await migrate(p.phone, 'networks.2')
    if (phone.length) expect(await p.phone.upload(story<NetworksState>(c, p.phone.head.state, ...phone).events)).toMatchObject({ status: 'committed' })
    const cloud = (await p.phone.sync()).head, theirs = tell(base, ...ipad)
    return { ...p, base, cloud, theirs, outcome: await p.ipad.upload(theirs.events, { base: old.position, catalogId: 'networks.1' }) }
  }
  // @spec MCH-MERGE-029
  test.each<[string, Step[], Step[]]>([['only moved', [], []], ['only moved and waited', [[600]], []], ['waited, moved and waited', [[600]], [[300, undefined, 'away']]]])('a confirmed save that %s takes in the decisions of the other device and moves the result', async (_name, phone, before) => {
    const { outcome, theirs, ipad, base } = await apart(phone, [[5, know('lanes')], [2, job('weather')], [3000, get('core', 3)], [4]], before)
    expect(outcome).toMatchObject({ status: 'committed', head: { catalog: { catalogId: 'networks.2' } } })
    expect(outcome.head.state).toEqual(worth5([], theirs.state, c))
    // Time is neither invented nor lost, so the rest can still be claimed.
    expect(Date.parse(outcome.head.anchor) - outcome.head.state.tick * 1000).toBe(Date.parse(ipad.head.anchor!) - ipad.head.state.tick * 1000)
    expect(outcome.head.state.tick).toBe(base.tick + 3011)
    const s = await ipad.sync()
    expect(s.conflicts).toEqual([])
    for (const e of theirs.events) expect(got(await ipad.call('GET', `/v1/decisions/${e.eventId}`), 200)).toMatchObject({ status: 'accepted', catalogId: 'networks.1' })
    expect((await ipad.play(...story<NetworksState>(c, s.head.state, [5, know('dense')]).events)).state.skills).toHaveLength(2)
  })
  // Pins: one phone alone, whose reply to a move was lost (machine, Different rules on two devices).
  // @spec MCH-MERGE-029
  test('one phone that never heard of its own move keeps everything it did offline', async () => {
    await staff.publish(quick4)
    const d = await Device.guest({ catalogId: 'machines.3' })
    await d.play(...story<SkillsState>(quick4, undefined, [1500, get('core', 5)], [100]).events)
    const old = d.head
    await staff.publish(quick5)
    await migrate(d, 'networks.1')
    const mine = story<SkillsState>(quick4, old.state, [60, know('dense')], [3, get('memory', 4)])
    clock.advance(100)
    const o = await d.upload(mine.events, { base: old.position, catalogId: 'machines.3' })
    expect(o).toMatchObject({ status: 'committed', head: { catalog: { catalogId: 'networks.1' } } })
    expect(o.head.state).toEqual(worth5([], mine.state, quick5))
  })
  // @spec MCH-MERGE-030
  test('a device that only waited adopts the save that has moved', async () => {
    const { outcome, cloud, ipad } = await apart([[5, know('lanes')]], [[3000, undefined, 'away'], [20]])
    expect(outcome.status).toBe('committed')
    expect((await ipad.sync()).head).toMatchObject({ position: cloud.position, state: cloud.state })
    expect((await ipad.sync()).conflicts).toEqual([])
  })
  // The phone moved first and plays on without a connection, while the iPad's older decisions are confirmed behind its move.
  // @spec MCH-MERGE-005, MCH-MERGE-030
  test.each([['a decision', true], ['only time', false]] as const)('a device that moved by itself and brings %s after the other device was confirmed', async (_, decided) => {
    const { phone, ipad, cloud, outcome } = await apart([], [[5, know('lanes')], [4]]), mine = story<NetworksState>(c, cloud.state, decided ? [7, know('dense')] : [7])
    expect(outcome.status).toBe('committed')
    const o = await phone.upload(mine.events, { base: cloud.position, catalogId: 'networks.2' })
    if (!decided) { expect(o.status).toBe('committed'); return void expect((await phone.sync()).head).toMatchObject({ position: outcome.head.position, state: outcome.head.state }) }
    expect(o.status).toBe('review')
    const shown = await phone.conflict(o.conflictId)
    expect(shown).toMatchObject({ reason: 'migration', cloud: { catalog: { catalogId: 'networks.2' }, state: outcome.head.state, purchaseCount: 0 }, proposed: { catalog: { catalogId: 'networks.2' }, state: mine.state, purchaseCount: 0 } })
    expect(await phone.finish(await phone.resolve(shown, 'proposed'))).toMatchObject({ status: 'succeeded' })
    expect((await ipad.sync()).head).toMatchObject({ catalog: { catalogId: 'networks.2' }, state: mine.state })
  })
  // @spec MCH-CONF-018
  test.each(['proposed', 'cloud'] as const)('with decisions on both sides the comparison speaks the later rules, and %s can be kept', async choice => {
    const { outcome, cloud, theirs, ipad, base } = await apart([[5, know('lanes')]], [[8, know('dense')], [40, job('weather')], [3]])
    expect(outcome.status).toBe('review')
    const shown = await ipad.conflict(outcome.conflictId), form = worth5([], theirs.state, c)
    expect(shown).toMatchObject({ reason: 'migration', cloud: { catalog: { catalogId: 'networks.2' }, state: cloud.state }, proposed: { catalog: { catalogId: 'networks.2' } } })
    expect(shown.proposed.state).toEqual(form)
    expect(form.tick).toBe(base.tick + 51)
    expect(await ipad.finish(await ipad.resolve(shown, choice))).toMatchObject({ status: 'succeeded' })
    const { head } = await ipad.sync(), archives = got(await ipad.call('GET', '/v1/archives'), 200).items
    expect(head).toMatchObject({ catalog: { catalogId: 'networks.2' }, state: choice === 'cloud' ? cloud.state : form })
    expect(archives).toHaveLength(1)
    expect(archives[0].branch).toMatchObject({ catalog: { catalogId: 'networks.2' }, state: choice === 'cloud' ? form : cloud.state })
    // The history itself stays as it was sent.
    for (const e of theirs.events) expect(got(await ipad.call('GET', `/v1/decisions/${e.eventId}`), 200)).toMatchObject({ status: choice === 'cloud' ? 'archived' : 'accepted', catalogId: 'networks.1' })
  })  // An older version that was archived before the move comes back, while the phone plays on under the newer rules.
  // @spec MCH-CONF-018
  test('a restored version with older rules is shown under the later ones beside a device that has moved', async () => {
    await staff.publish(quick5)
    const { phone, ipad } = await pair({ catalogId: 'networks.1', play: tell(undefined, ...grid).events }), base: NetworksState = phone.head.state, old = ipad.head
    clock.advance(20_000)
    await phone.upload(tell(base, [5, get('core')]).events)
    const theirs = tell(base, [8, get('core', 2)]), clash = await ipad.upload(theirs.events, { base: old.position, catalogId: 'networks.1' })
    expect(await ipad.finish(await ipad.resolve(await ipad.conflict(clash.conflictId), 'cloud'))).toMatchObject({ status: 'succeeded' })
    const [archive] = got(await ipad.call('GET', '/v1/archives'), 200).items
    await phone.sync(); await staff.publish(c); await migrate(phone, 'networks.2')
    const seen = (await phone.sync()).head
    await ipad.finish(await ipad.call('POST', `/v1/archives/${archive.archiveId}/restore`, { expected: (await ipad.sync()).head.position }))
    expect((await ipad.sync()).head).toMatchObject({ catalog: { catalogId: 'networks.1' }, state: theirs.state })
    const mine = story<NetworksState>(c, seen.state, [7, know('dense')]), o = await phone.upload(mine.events, { base: seen.position, catalogId: 'networks.2' })
    expect(o.status).toBe('review')
    const shown = await phone.conflict(o.conflictId)
    expect(shown.cloud).toMatchObject({ catalog: { catalogId: 'networks.2' } }); expect(shown.cloud.state).toEqual(worth5([], theirs.state, c))
    expect(shown.proposed).toMatchObject({ catalog: { catalogId: 'networks.2' }, state: mine.state })
  })
})
