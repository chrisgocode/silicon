import { describe, expect, test } from 'vitest'
import type { NetworksCatalog, NetworksState } from '../src/index'
import { act, after, allOrders, ask, at, attempt, auto, begin, boost, broke, buying, choose, edited, finished, goalOf, gone, idle, inputOf, job, knows, learn, lengthOf, networks, normal, own, planOn, play, present, rebuild, rich, skillOf, start, take, wait } from './networks-support'
import type { NetworksEvent, Options } from './networks-support'
import { beyondOracle, bytes, engine, parse } from './support'

type Played = ReturnType<typeof play>
type Running = NetworksState['tasks']['running'][number]
const fault = (cause: string) => ({ result: 'fault', cause }), refused = (reason: string, index = 0) => ({ result: 'reject', index, reason }), no = (reason: string) => ({ allowed: false, reason })
const much = { insights: 1000 }, off = { parts: false, upgrades: false, designs: false, reserveBps: 0 }, HOUR = 3600, all = networks.tasks.kinds.map(k => k.item)
const before = (operations: string) => String(BigInt(operations) - 1n), of = (r: Played, kind: string) => r.effects.filter(e => e.kind === kind)
const started = (r: Played) => of(r, 'taskStarted').map(e => [e.targetId, e.tick]), ended = (r: Played) => of(r, 'taskFinished').map(e => [e.targetId, e.tick])
/** Parts never double here, so 200 of them make exactly 1,000 Operations and Cycles a second at speed 1. */
const flat = edited(c => { c.milestones = [`1${'0'.repeat(59)}`] })
const changed = (edit: (c: NetworksCatalog) => void) => { const c = structuredClone(flat); edit(c); return c }
const small = (changes: Partial<NetworksState> = {}, stage = 'edgeNetwork') => at(stage, { speed: '1', priceLevel: '1', cores: '100', memory: '100', supplies: '0', links: '0', orders: off, tasks: { ...idle, finished: finished(...all) }, ...changes })
const run = (events: NetworksEvent[], state: NetworksState, more: Options = {}) => play(events, { state, catalog: flat, ...more }), running = (...list: Partial<Running>[]) => ({ ...idle, finished: finished(...all), running: list.map((x, i) => ({ item: 'weather', startId: `r${i}`, seconds: 3600, size: '3600000000', done: '0', pay: '1000', ...x })) })
const milli = (n: number | bigint) => String(BigInt(n) * 1000n)
/** Skills that add slots, without the other things they do. */
const slots = (n: number) => ({ catalog: changed(c => { skillOf('secondJob', c).effects = [{ raises: 'taskSlots', bonus: n - 1 }] }), skills: [{ item: 'secondJob', cost: 14, bonuses: [n - 1] }] })

describe('starting a job', () => {
  // @spec ECO-TASK-001
  test('it costs nothing and is as large as its seconds of normal production', () => {
    const s = small({ tick: 7, cycles: '55' }), r = run([start('traffic')], { ...s, tasks: { ...idle, finished: finished('weather') } })
    expect(r.state).toEqual({ ...s, tasks: { running: [{ item: 'traffic', startId: expect.any(String), seconds: 3600, size: '3600000000', done: '0', pay: expect.any(String) }], finished: finished('weather'), labSeconds: 0, auto: true } })
    expect(r.effects).toEqual([{ sourceId: r.state.tasks.running[0]!.startId, kind: 'taskStarted', targetId: 'traffic', tick: 7, ordinal: 0 }])
    // Overclock and the bonuses of an absence do not make it larger.
    const strong = small({ boost: { startId: 'b', endTick: 99, cyclesBps: 90_000, opsBps: 90_000 }, skills: knows('nightMode', 'deepSleep') })
    for (const [i, length] of (['weather', 'proteins', 'primes'] as const).entries()) expect(run([start(length)], strong).state.tasks.running[0]!.size, length).toBe(milli(1000 * [3600, 10_800, 28_800][i]!))
    // Like every decision it ends an absence.
    expect(run([gone(50), start('weather')], s).state.away).toBeUndefined()
  })
  // @spec ECO-TASK-002, ECO-TASK-004
  test('the pay is a share of what the machine earns alone', () => {
    const pay = (item: string, changes: Partial<NetworksState> = {}, catalog = flat) => play([start(item)], { state: small(changes), catalog }).state.tasks.running[0]!.pay
    expect([pay('weather'), pay('primes')]).toEqual([milli(540_000), milli(3_456_000)])
    expect(play([start('crash')], { state: small({ tasks: { ...idle, finished: finished('proteins') } }), catalog: flat }).state.tasks.running[0]!.pay).toBe(milli(1_458_000))
    // What helps while away counts, Overclock that runs by hand does not.
    const night = changed(c => { skillOf('nightMode', c).effects[0]!.bonus = 10_000 })
    expect(pay('weather', { skills: [{ item: 'nightMode', cost: 3, bonuses: [10_000] }] }, night)).toBe(milli(2 * 540_000))
    expect(pay('weather', { boost: { startId: 'b', endTick: 9, cyclesBps: 90_000, opsBps: 90_000 } })).toBe(milli(540_000))
    // An Overclock that starts by itself: ×2 for 10 seconds, or longer than its whole interval.
    const every = (seconds: number, bonus = 100) => changed(c => { c.boost = { ...c.boost, duration: seconds, cyclesFactor: 3 }; skillOf('autoclock', c).effects[0]!.bonus = bonus }), clock = { skills: [{ item: 'autoclock', cost: 3, bonuses: [100] }] }
    expect(pay('weather', clock, every(10))).toBe(milli(540_000 * 12 / 10))
    expect(pay('weather', clock, every(50))).toBe(milli(540_000 * 2)); expect(pay('weather', clock, every(100))).toBe(milli(540_000 * 3)); expect(pay('weather', clock, every(900))).toBe(milli(540_000 * 3))
    // Rounded down once, at the very end: 7 parts of 0.005 a second for 3,600 seconds.
    const odd = changed(c => { for (const p of c.parts) p.rate = 1; c.tasks.lengths[0]!.cyclesBps = 1; c.tasks.lengths[0]!.seconds = 777 })
    expect(pay('weather', { cores: '6', memory: '1' }, odd)).toBe('543') // 7 × 777 × 0.0001 = 0.5439
  })
  // @spec ECO-TASK-003
  test('lab time is a share of its seconds', () => {
    const pay = (item: string, catalog = flat) => play([start(item)], { state: small({ tasks: { ...idle, finished: finished('weather', 'traffic', 'crash', 'speech', 'primes', 'galaxies') } }), catalog }).state.tasks.running[0]!.pay
    expect([pay('search'), pay('proteins'), pay('medicine')]).toEqual([milli(2880), milli(8640), milli(23_040)])
    expect(pay('search', changed(c => { c.tasks.lengths[0]!.labBps = 3333; c.tasks.lengths[0]!.seconds = 7 }))).toBe('2333') // 2.3331 seconds
  })
  // @spec ECO-TASK-011
  test('there is one offer for each length, the kind done least often', () => {
    const offers = (tasks: Partial<NetworksState['tasks']>, more = slots(6)) => all.filter(item => 'size' in ask(small({ skills: more.skills, tasks: { ...idle, ...tasks } }), { kind: 'startTask', item }, more.catalog))
    expect(offers({})).toEqual(['weather', 'proteins', 'primes'])
    expect(offers({ finished: finished('weather', 'proteins', 'primes') })).toEqual(['traffic', 'crash', 'galaxies'])
    expect(offers({ finished: finished(['weather', 5], ['traffic', 2], ['search', 2], ['proteins', 1], ['crash', 1], ['speech', 1], 'primes', 'galaxies') })).toEqual(['traffic', 'proteins', 'medicine'])
    // One that runs is not offered again, and does not count as done.
    const now = { finished: finished('weather'), running: running({ item: 'traffic' }, { item: 'proteins' }).running }
    expect(offers(now)).toEqual(['search', 'crash', 'primes'])
    expect(offers({ running: running({ item: 'weather' }, { item: 'traffic' }, { item: 'search' }).running })).toEqual(['proteins', 'primes'])
  })
  // @spec ECO-TASK-012, ECO-TASK-013
  test('it is locked before Edge Network and for other kinds, and waits for a free slot', () => {
    expect(attempt([start('weather')], { state: at('dataCenter') })).toEqual(refused('locked')); expect(ask(at('dataCenter'), { kind: 'startTask', item: 'weather' })).toEqual(no('locked'))
    expect(attempt([start('traffic')], { state: at('edgeNetwork') })).toEqual(refused('locked')); expect(attempt([start('weather')], { state: at('edgeNetwork') })).toMatchObject({ result: 'complete' })
    const busy = small({ tasks: running({}) })
    expect(attempt([start('proteins')], { state: busy })).toEqual(refused('slotBusy')); expect(attempt([start('weather')], { state: busy })).toEqual(refused('locked'))
    const three = slots(3), s = small({ skills: three.skills })
    expect(attempt([start('weather'), start('traffic'), start('primes'), start('proteins')], { state: s, catalog: three.catalog })).toEqual(refused('slotBusy', 3))
    // The slot is free on the tick on which a job ends.
    expect(run([wait(3600), start('proteins')], busy).state.tasks.running.map(t => t.item)).toEqual(['proteins'])
    expect(attempt([start('wing')], { state: s })).toEqual(fault('malformed'))
  })
  // @spec ECO-CON-029
  test('a quote says what it will bring, also while no slot is free', () => {
    const s = small({ tasks: idle }), offer = { size: milli(3_600_000), pay: milli(540_000), seconds: 3600, insights: 1 }
    expect(ask(s, { kind: 'startTask', item: 'weather' }, flat)).toEqual({ allowed: true, ...offer })
    expect(ask({ ...s, tasks: { ...idle, running: running({ item: 'primes' }).running } }, { kind: 'startTask', item: 'weather' }, flat)).toEqual({ allowed: false, reason: 'slotBusy', ...offer })
    expect(ask(s, { kind: 'startTask', item: 'traffic' }, flat)).toEqual(no('locked'))
    // Every bonus in force counts, Overclock does not, and what is known pays no Insights again.
    const good = small({ boost: { startId: 'b', endTick: 9, cyclesBps: 20_000, opsBps: 20_000 }, skills: [{ item: 'reputation', cost: 18, bonuses: [10_000] }], breakthroughs: broke('errorFree') })
    expect(job(good, 'weather', flat)).toEqual({ size: milli(3_600_000), pay: milli(540_000 * 2 * 25 / 10), seconds: 1800, insights: 0 })
    expect(job(good, 'proteins', flat)).toEqual({ size: milli(10_800_000), pay: milli(8640 * 5), seconds: 5400, insights: 0 })
    // Lab time comes in whole seconds: 17,280.864 here.
    expect(job(small({ skills: [{ item: 'reputation', cost: 18, bonuses: [10_001] }] }), 'proteins', flat).pay).toBe(milli(17_280))
    const third = changed(c => { skillOf('reputation', c).effects = [{ raises: 'taskWork', bonus: 5000 }] })
    expect(job(small({ skills: [{ item: 'reputation', cost: 18, bonuses: [5000] }] }), 'primes', third).seconds).toBe(19_200)
    expect(job(small({ skills: [{ item: 'reputation', cost: 18, bonuses: [5001] }] }), 'primes', third).seconds).toBe(19_199) // 19,198.7 rounded up
    // What was promised is what happens.
    const r = run([start('weather'), wait(job(good, 'weather', flat).seconds)], { ...good, boost: undefined } as never)
    expect(ended(r)).toEqual([['weather', 1800]]); expect(of(r, 'taskFinished')[0]!.cyclesMilli).toBe(job(good, 'weather', flat).pay)
  })
  // @spec ECO-TASK-020
  test('nothing takes a running job back', () => {
    const s = small({ tasks: running({}) })
    expect(attempt([wait(1)], { state: s })).toMatchObject({ result: 'complete' })
    for (const kind of ['stopTask', 'cancelTask', 'endTask']) expect(attempt([act({ kind, item: 'weather' } as never)], { state: s })).toEqual(fault('malformed'))
  })
})

describe('work', () => {
  // @spec ECO-TASK-005
  test('each second adds the work rate and leaves income alone', () => {
    const s = small({ tasks: running({}, { item: 'primes', seconds: 28_800, size: '28800000000' }) }), work = (r: Played) => r.state.tasks.running.map(t => t.done)
    for (const pass of [wait(10), gone(10)]) {
      const r = run([pass], s), without = run([pass], { ...s, tasks: idle })
      expect(work(r)).toEqual(['10000000', '10000000'])
      expect({ ...r.state, tasks: idle }).toEqual(without.state)
    }
    // Twice under Overclock, whatever its strength, and times what helps jobs.
    const on = { startId: 'b', endTick: 6, cyclesBps: 90_000, opsBps: 90_000 }
    expect(work(run([wait(10)], { ...s, boost: on }))).toEqual(['16000000', '16000000'])
    expect(work(run([wait(10)], { ...s, boost: on, breakthroughs: broke('errorFree') }))).toEqual(['32000000', '32000000'])
    // Bonuses that hold only while away do not count.
    expect(work(run([gone(10)], { ...s, skills: knows('nightMode', 'deepSleep') }))).toEqual(['10000000', '10000000'])
    // Rounded down once: 5,555 thousandths × 1.0001 × 2.
    const fine = changed(c => { for (const p of c.parts) p.rate = 1; c.breakthroughs[2]!.effects = [{ raises: 'taskWork', bonus: 1 }] })
    const odd = small({ cores: '4', memory: '1', tasks: running({ size: '99999999', seconds: 90_000 }), breakthroughs: [{ item: 'errorFree', bonuses: [1] }], boost: on, speed: '1' })
    expect(play([wait(1)], { state: odd, catalog: fine }).state.tasks.running[0]!.done).toBe('10001')
  })
  // @spec ECO-TASK-005, ECO-TASK-010
  test('a second counts at least its share, so a job never takes longer than promised', () => {
    // A size that does not divide evenly, on a machine that has become much weaker.
    const weak = small({ cores: '1', memory: '1', tasks: running({ size: '3600000001' }) })
    expect(run([wait(1)], weak).state.tasks.running[0]!.done).toBe('1000001')
    expect(ended(run([wait(4000)], weak))).toEqual([['weather', 3600]]); expect(ended(run([wait(3599)], weak))).toEqual([])
    for (const item of ['weather', 'proteins', 'primes']) {
      const s = small({ upgrades: [own('cooler', 24)] }), seconds = lengthOf(item).seconds, all_ = (r: Played) => ended(r)[0]![1] as number
      expect(all_(run([start(item), wait(seconds)], s))).toBeLessThanOrEqual(seconds)
      expect(all_(run([start(item), gone(seconds)], { ...s, unlocks: at('computeGrid').unlocks }, { catalog: changed(c => { c.awaySeconds = 40_000 }) }))).toBeLessThanOrEqual(seconds)
    }
  })
  // @spec ECO-TASK-006
  test('nothing counts without credited seconds', () => {
    const s = small({ tasks: running({}) }), r = run([gone(9000)], s, { catalog: changed(c => { c.awaySeconds = 100 }) })
    expect(r.state.tasks.running[0]!.done).toBe('100000000')
    expect(run([start('weather')], small()).state.tasks.running[0]!.done).toBe('0')
  })
  // @spec ECO-TASK-007
  test('it ends on the tick on which its work is done', () => {
    const s = small({ cycles: '5', tasks: { ...running({ done: '3597000000', startId: 'me', pay: '1234567' }), finished: finished(['weather', 4], 'traffic') } })
    expect(run([wait(2)], s).state.tasks.running).toHaveLength(1)
    const r = run([wait(3)], s)
    expect(r.state.tasks).toEqual({ ...idle, finished: finished(['weather', 5], 'traffic') })
    expect(r.effects).toEqual([{ sourceId: 'me', kind: 'taskFinished', targetId: 'weather', cyclesMilli: '1234567', tick: 3, ordinal: 0 }])
    expect([r.state.cycles, r.state.cyclesRemainder]).toEqual([String(5 + 3000 + 1234), 567])
    // Kinds are kept in catalog order, whichever came first.
    expect(run([wait(1)], small({ tasks: { ...running({ done: '3600000000', item: 'traffic' }), finished: finished('weather', 'primes') } })).state.tasks.finished.map(f => f.item)).toEqual(['weather', 'traffic', 'primes'])
  })
  // @spec ECO-TASK-008
  test('the pay is multiplied when it ends, and rounded down once', () => {
    const last = (item: string, pay: string, more: Partial<NetworksState> = {}, events: NetworksEvent[] = [wait(1)]) => run(events, small({ tasks: running({ item, done: '3599999999', pay }), ...more }))
    const pays = (r: Played) => { const { cyclesMilli, labSeconds } = of(r, 'taskFinished')[0]!; return cyclesMilli ?? labSeconds }
    const good = { skills: [{ item: 'reputation', cost: 18, bonuses: [10_000] }], breakthroughs: broke('errorFree') }
    expect(pays(last('weather', '333'))).toBe('333'); expect(pays(last('weather', '333', good))).toBe('1665')
    expect(pays(last('weather', '333', { breakthroughs: broke('errorFree') }))).toBe('832') // 832.5
    expect(pays(last('search', '1999'))).toBe(1); expect(pays(last('search', '1999', good))).toBe(9) // 9.995 seconds
    expect(last('search', '1999', good).state.tasks.labSeconds).toBe(9)
    // A bonus learned just before still counts.
    const open = { ...much, unlocks: at('computeGrid').unlocks, steps: at('computeGrid').steps, skills: knows('lanes', 'secondJob'), tasks: running({ done: '0', pay: '1000000' }) }
    expect(pays(run([wait(5), learn('reputation'), wait(3600)], small(open)))).toBe('2000000')
  })
  // @spec ECO-TASK-009
  test('the first of each kind pays Insights, once', () => {
    const s = small({ insights: 200, tasks: { ...running({ done: '3599999999', startId: 'me' }), finished: [] } }), r = run([wait(1)], s)
    expect(r.state.insights).toBe(201); expect(r.effects.map(e => [e.kind, e.sourceId, e.targetId, e.insights])).toEqual([['taskFinished', 'me', 'weather', undefined], ['insights', 'me', 'weather', 1]])
    const again = run([wait(1)], { ...s, tasks: { ...s.tasks, finished: finished('weather') } })
    expect(again.state.insights).toBe(200); expect(of(again, 'insights')).toEqual([])
    // A list that pays more later pays it for new kinds only.
    const rich_ = changed(c => { for (const k of c.tasks.kinds) k.insights = 7 })
    expect(play([wait(1)], { state: { ...s, tasks: { ...s.tasks, finished: finished('traffic') } }, catalog: rich_ }).state.insights).toBe(207); expect(play([wait(1)], { state: { ...s, tasks: { ...s.tasks, finished: finished('weather') } }, catalog: rich_ }).state.insights).toBe(200)
  })
  // @spec ECO-TASK-014
  test('jobs that end together end in the order in which they started', () => {
    for (const items of [['primes', 'weather'], ['weather', 'primes']]) {
      const r = run([wait(1)], small({ tasks: { ...running(...items.map(item => ({ item, done: '3599999999' }))), finished: [] } }))
      expect(r.effects.map(e => [e.kind, e.targetId])).toEqual(items.flatMap(i => [['taskFinished', i], ['insights', i]]))
    }
  })
  // @spec ECO-TASK-015, ECO-TASK-016
  test('a stage or a goal that moves multiplies what runs, but not lab time', () => {
    const jobs = running({ done: '1700000000', pay: '77' }, { item: 'proteins', size: '9000000007', done: '5', pay: '88' }), s = small({ tasks: jobs, operations: before(goalOf('computeGrid').operations) }), r = run([wait(1)], s)
    expect(r.state.unlocks.at(-1)!.feature).toBe('computeGrid')
    const times = (by: bigint, plus: bigint[]) => jobs.running.map((t, i) => ({ ...t, size: String(BigInt(t.size) * by), done: String((BigInt(t.done) + plus[i]!) * by), pay: t.item === 'proteins' ? t.pay : String(BigInt(t.pay) * by) }))
    expect(r.state.tasks.running).toEqual(times(80n, [1_000_000n, 2_500_001n]))
    const goal = small({ tasks: jobs, goal: { feature: 'computeGrid', operations: String(BigInt(goalOf('computeGrid').operations) / 4n) } })
    expect(run([], goal).state.tasks.running).toEqual(times(4n, [0n, 0n]))
  })
  // @spec ECO-TASK-017, ECO-TASK-022
  test('dropping skills and learning them again finishes nothing sooner', () => {
    const strong = small({ ...much, unlocks: at('computeGrid').unlocks, steps: at('computeGrid').steps, skills: knows('dense', 'wide', 'planes', 'lanes', 'autoJobs', 'priority') }, 'computeGrid'), begun = run([start('primes'), wait(60)], { ...strong, tasks: { ...idle, finished: finished(...all.filter(x => x !== 'primes')) } }).state
    const names_ = strong.skills.map(k => k.item), weaker = run([rebuild([])], begun).state
    expect(weaker.tasks).toEqual(begun.tasks); expect(normal(weaker, flat)).toBeLessThan(normal(begun, flat))
    const end = (events: NetworksEvent[]) => ended(run(events, begun))[0]![1] as number, plain = end([wait(30_000)])
    for (const pause of [0, 1, 500]) expect(end([rebuild([]), ...names_.map((x, i) => learn(x, i ? 0 : pause)), wait(30_000)]), `after ${pause} seconds`).toBeGreaterThanOrEqual(plain)
    expect(end([rebuild([]), wait(30_000)])).toBeLessThanOrEqual(60 + 28_800)
  })
  // @spec ECO-TASK-018
  test('jobs go on when their slot is dropped', () => {
    const s = small({ ...much, unlocks: at('computeGrid').unlocks, steps: at('computeGrid').steps, skills: knows('lanes', 'secondJob'), tasks: { ...running({ startId: 'a' }, { item: 'proteins', startId: 'b', done: '1000000000' }), finished: [] } }, 'computeGrid')
    const r = run([rebuild(['lanes'])], s)
    expect(r.state.tasks).toEqual(s.tasks); expect(ask(r.state, { kind: 'startTask', item: 'primes' }, flat)).toMatchObject({ allowed: false, reason: 'slotBusy' })
    // More lanes makes a second count 1.3 times. One of the two has ended, and one runs in the only slot.
    const later = run([wait(2100)], r.state), start_ = (state: NetworksState) => ask(state, { kind: 'startTask', item: 'primes' }, flat)
    expect(ended(later)).toEqual([['proteins', 2000]]); expect(later.state.tasks.running.map(t => t.startId)).toEqual(['a'])
    expect(start_(later.state)).toMatchObject({ allowed: false, reason: 'slotBusy' }); expect(start_(run([wait(2000)], later.state).state)).toMatchObject({ allowed: true })
  })
  // @spec ECO-TASK-019
  test('it does not matter how a history is divided', () => {
    const fine = changed(c => { for (const p of c.parts) p.rate = 1 }), s = small({ cores: '3', memory: '4', ...much, skills: knows('autoclock', 'autoJobs', 'priority', 'secondJob', 'reputation') }), o = { state: s, catalog: fine }
    const whole = play([start('weather'), gone(9000), wait(777)], o)
    let state: NetworksState = after([start('weather')], o); const effects = [...of(play([start('weather')], o), 'taskStarted')]
    for (const [seconds, away] of [[1, 1], [1799, 1], [1, 1], [3000, 1], [4199, 1], [77, 0], [700, 0]]) { const r = play([away ? gone(seconds!) : wait(seconds!)], { state, catalog: fine }); state = r.state; effects.push(...r.effects as never[]) }
    const clean = ({ tasks, ...rest }: NetworksState) => ({ ...rest, tasks: { ...tasks, running: tasks.running.map(({ startId, ...t }) => t) } })
    expect(clean(state)).toEqual(clean(whole.state)); expect(effects.map(e => [e.kind, e.targetId, e.tick])).toEqual(whole.effects.map(e => [e.kind, e.targetId, e.tick]))
  })
  // The numbers are those of the design, word for word.
  // @spec ECO-TASK-021
  test('the worked example', () => {
    const c = changed(c => {
      c.awaySeconds = 28_800; c.boost = { duration: 1800, cooldown: 120, cyclesFactor: 5, opsFactor: 5 }; skillOf('autoclock', c).effects[0]!.bonus = 3600
      c.designs.find(d => d.item === 'dualSocket')!.effects[0]!.bonus = 2500; c.designs.find(d => d.item === 'sleep')!.effects[0]!.bonus = 90_000
    })
    const s = small({ cores: '80', memory: '80', designs: [{ item: 'sleep', bonuses: [90_000] }, { item: 'dualSocket', bonuses: [2500] }], skills: [{ item: 'autoclock', cost: 3, bonuses: [3600] }], tasks: { ...idle, auto: false, finished: finished(...all.filter(x => x !== 'crash')) } })
    expect(present(s, c)).toMatchObject({ rates: { operationsMilli: milli(1000), cyclesMilli: milli(800) }, away: { rates: { cyclesMilli: milli(8000) } } })
    const begun = play([start('crash')], { state: s, catalog: c }).state
    expect(begun.tasks.running[0]).toMatchObject({ size: milli(10_800_000), pay: milli(34_992_000) })
    const hour = after([gone(HOUR)], { state: begun, catalog: c })
    expect(hour.tasks.running[0]!.done).toBe(milli(5_400_000))
    const two = play([gone(2 * HOUR)], { state: begun, catalog: c })
    expect(ended(two)).toEqual([['crash', 7200]]); expect(two.state.cycles).toBe(String(172_800_000 + 34_992_000))
    // With a stage after one hour.
    const stage = after([wait(1)], { state: { ...hour, operations: before(goalOf('computeGrid').operations), tasks: { ...hour.tasks, running: [{ ...hour.tasks.running[0]!, done: String(5_400_000_000n - 1_000_000n * (hour.boost ? 2n : 1n)) }] } }, catalog: c }), grown = stage.tasks.running[0]!
    expect([grown.size, grown.done, grown.pay]).toEqual([milli(864_000_000), milli(432_000_000), milli(34_992_000n * 80n)])
    expect(normal(stage, c)).toBe(100_000_000n)
    expect((BigInt(grown.size) - BigInt(grown.done)) / normal(stage, c)).toBe(4320n); expect((10_800_000_000n - 5_400_000_000n) / 1_000_000n).toBe(5400n)
  })
})

describe('lab time', () => {
  const study = (startId: string, dueTick: number, feature = 'cooling', level = 1) => ({ startId, feature, level, dueTick, paid: '1', bonusBps: 500 }), lab = (labSeconds: number, jobs: NetworksState['jobs'], more: Partial<NetworksState> = {}) => small({ jobs, ...more, tasks: { ...idle, finished: finished(...all), labSeconds } })
  const dues = (s: NetworksState) => [s.jobs.map(j => j.dueTick), s.tasks.labSeconds]
  // @spec ECO-HOURS-001
  test('it shortens the project that ends first to its last second, then the next', () => {
    const two = [study('a', 900), study('b', 500, 'pipelining')], at_ = (seconds: number, jobs = two) => dues(run([wait(1)], lab(seconds, jobs)).state)
    expect(at_(0)).toEqual([[900, 500], 0]); expect(at_(100)).toEqual([[900, 400], 0]); expect(at_(498)).toEqual([[900, 2], 0]); expect(at_(499)).toEqual([[899, 2], 0]); expect(at_(1397)).toEqual([[2, 2], 1])
    expect(at_(50, [study('a', 500), study('b', 500, 'pipelining')])).toEqual([[450, 500], 0])
    // A job that has just paid helps on the same tick.
    const paid = small({ jobs: [study('a', 5000)], tasks: running({ item: 'search', done: '3599999999', pay: milli(2880) }) })
    expect(dues(run([wait(1)], paid).state)).toEqual([[2120], 0])
  })
  // @spec ECO-HOURS-002
  test('what no project can use is kept', () => {
    expect(dues(run([wait(500)], lab(10 ** 9, [])).state)).toEqual([[], 10 ** 9])
    const s = lab(100_000, [], { cycles: rich, speed: '1' }), price = String(300_000n), begun = run([begin('cooling', price)], s)
    expect(dues(begun.state)).toEqual([[600], 100_000]); expect(dues(run([wait(1)], begun.state).state)).toEqual([[2], 100_000 - 598])
    // The plan starts one, and it is used from the next tick on.
    const plan = run([planOn(['cooling'], rich), wait(1)], s, { catalog: changed(c => { delete c.planSkill }) }).state
    expect(dues(plan)).toEqual([[601], 100_000]); expect(dues(run([wait(1)], plan).state)).toEqual([[3], 100_000 - 598])
    // It also helps while an absence is no longer paid.
    expect(dues(run([gone(1)], { ...lab(50, [study('a', 900)]), away: { used: 9, allowance: 9 } }).state)).toEqual([[850], 0])
  })
  // @spec ECO-HOURS-003
  test('the project ends on a later tick', () => {
    const r = run([wait(5)], lab(10_000, [study('a', 900)]))
    expect(of(r, 'jobFinished').map(e => e.tick)).toEqual([2]); expect(r.state.tasks.labSeconds).toBe(10_000 - 898)
    expect(of(run([wait(5)], lab(10_000, [study('a', 1)])), 'jobFinished').map(e => e.tick)).toEqual([1])
  })
})

describe('jobs that start by themselves', () => {
  const skills = [{ item: 'autoJobs', cost: 22, bonuses: [1, 3000] }], able = (changes: Partial<NetworksState> = {}) => small({ skills, ...changes })
  // @spec ECO-NEXT-001
  test('a free slot takes the offer that was done least often', () => {
    expect(started(run([gone(1)], able({ tasks: idle })))).toEqual([['weather', 1]])
    expect(started(run([gone(1)], able({ tasks: { ...idle, finished: finished('weather', 'traffic', 'search') } })))).toEqual([['proteins', 1]])
    expect(started(run([gone(1)], able({ tasks: { ...idle, finished: finished(['weather', 2], ['traffic', 2], ['search', 2], ['proteins', 2], ['crash', 2], ['speech', 2], ['primes', 1], ['galaxies', 1], ['medicine', 1]) } })))).toEqual([['primes', 1]])
    // One after the other, each on the second on which the slot is free.
    const r = run([gone(7200 + 7200)], able({ tasks: idle }), { catalog: changed(c => { c.awaySeconds = 20_000 }) })
    expect(started(r)).toEqual([['weather', 1], ['traffic', 3601], ['search', 7201], ['proteins', 10_801]]); expect(ended(r)).toEqual([['weather', 3601], ['traffic', 7201], ['search', 10_801]])
    // Not on the last paid second.
    const last = (used: number) => started(run([gone(9)], able({ away: { used, allowance: 100 } })))
    expect(last(98)).toEqual([[expect.any(String), 1]]); expect(last(99)).toEqual([]); expect(last(100)).toEqual([])
  })
  // @spec ECO-NEXT-002
  test('one on each tick', () => {
    const { catalog, skills: more } = slots(3), r = play([gone(5)], { state: able({ tasks: idle, skills: [...more, ...skills] }), catalog })
    expect(started(r)).toEqual([['weather', 1], ['traffic', 2], ['search', 3]])
  })
  // @spec ECO-NEXT-003
  test('it stays quiet when it should', () => {
    const none = (events: NetworksEvent[], s: NetworksState, more: Options = {}) => expect(started(run(events, s, more))).toEqual([])
    expect(started(run([gone(9)], able()))).toHaveLength(1)
    none([wait(9)], able()); none([gone(9)], able({ tasks: { ...idle, auto: false } })); none([gone(9)], small()); none([gone(9)], able(), { mode: 'season' }); none([gone(9)], able({ away: { used: 5, allowance: 5 } })); none([gone(9)], able({ tasks: running({}) }))
    expect(started(play([gone(9)], { state: at('dataCenter', { skills }) }))).toEqual([])
  })
  // @spec ECO-NEXT-004
  test('it is a start like any other, but the absence goes on', () => {
    const s = able({ tick: 40, away: { used: 3, allowance: 900 } }), r = run([gone(1)], s), hand = run([wait(1), start(started(r)[0]![0] as string)], s)
    expect(r.state.tasks.running).toEqual([{ ...hand.state.tasks.running[0], startId: 'auto.task.41' }]); expect(r.state.away).toEqual({ used: 4, allowance: 900 })
    expect(r.effects).toMatchObject([{ sourceId: 'auto.task.41', kind: 'taskStarted', tick: 41 }])
  })
  // @spec ECO-NEXT-005, ECO-NEXT-006, ECO-NEXT-007
  test('the switch', () => {
    const s = able({ tick: 3 }), out = run([auto(false)], s)
    expect(out.state).toEqual({ ...s, tasks: { ...s.tasks, auto: false } }); expect(out.effects).toEqual([])
    expect(run([auto(false), auto(false)], s).state).toEqual(out.state); expect(run([auto(true)], out.state).state).toEqual(s); expect(run([auto(true)], s).state).toEqual(s)
    expect(attempt([auto(false)], { state: small() })).toEqual(refused('locked')); expect(attempt([auto(true)], { state: at('neuralNetwork') })).toEqual(refused('locked'))
    for (const on of [1, 'on', null, undefined, {}]) expect(attempt([act({ kind: 'setAutoTasks', on } as never)], { state: s }), String(on)).toEqual(fault('malformed'))
  })
  // @spec ECO-NEXT-008
  test('dropping the skill keeps the jobs and the setting', () => {
    for (const setting of [true, false]) {
      const s = small({ ...much, unlocks: at('computeGrid').unlocks, steps: at('computeGrid').steps, skills: knows('lanes', 'autoJobs'), tasks: { ...running({}), auto: setting } }, 'computeGrid'), r = run([rebuild(['lanes']), gone(5000)], s)
      expect(r.state.tasks).toMatchObject({ auto: setting, running: [] }); expect(ended(r)).toHaveLength(1); expect(started(r)).toEqual([])
    }
  })
  // @spec ECO-NEXT-009
  test('an absence in pieces starts the same jobs', () => {
    const s = able({ tasks: idle, skills: knows('orders', 'autoclock', 'secondJob', 'autoJobs', 'priority'), upgrades: [own('cooler', 24)] }), o = { catalog: networks }, whole = run([gone(28_800)], s, o)
    expect(started(whole).length).toBeGreaterThan(4)
    let state = s; const seen: unknown[] = []
    for (const part of [1, 1, 3598, 1, 8000, 1, 10_000, 7198]) { const r = run([gone(part)], state, o); state = r.state; seen.push(...r.effects.map(({ ordinal, ...e }) => e)) }
    expect(state).toEqual(whole.state); expect(seen).toEqual(whole.effects.map(({ ordinal, ...e }) => e))
  })
})

describe('the Grand Challenge', () => {
  const goal = networks.challenges[0]!.operations, near = (changes: Partial<NetworksState> = {}) => small({ challenge: { item: 'firstThought', goal: milli(1_000_000), done: '0' }, ...changes }, 'quantumComputer')
  // @spec ECO-CHAL-001
  test('it starts by itself with Quantum Computer', () => {
    const r = play([wait(1)], { state: at('computeGrid', { tick: 5, operations: before(goalOf('quantumComputer').operations) }) })
    expect(r.state.challenge).toEqual({ item: 'firstThought', goal: `${goal}000`, done: '0' })
    expect(of(r, 'challengeStarted')).toEqual([{ sourceId: 'quantumComputer', kind: 'challengeStarted', targetId: 'firstThought', tick: 6, ordinal: expect.any(Number) }])
    expect(play([wait(3)], { state: at('computeGrid') }).state.challenge).toBeUndefined()
  })
  // @spec ECO-CHAL-002
  test('it counts normal production, twice under Overclock and without what helps jobs', () => {
    const count = (events: NetworksEvent[], changes: Partial<NetworksState> = {}, more: Options = {}) => run(events, near(changes), more).state.challenge!.done
    expect(count([wait(10)])).toBe(milli(10_000)); expect(count([gone(10)], { skills: knows('nightMode') })).toBe(milli(10_000))
    expect(count([wait(10)], { boost: { startId: 'b', endTick: 6, cyclesBps: 90_000, opsBps: 90_000 }, breakthroughs: broke('errorFree') })).toBe(milli(16_000))
    expect(count([gone(10)], { away: { used: 5, allowance: 9 } })).toBe(milli(4000)); expect(count([wait(10)], {}, { mode: 'season' })).toBe(milli(10_000))
  })
  // @spec ECO-CHAL-003
  test('every job adds its share', () => {
    const s = near({ tasks: running({ done: '3599999999' }) })
    expect(run([wait(1)], s).state.challenge!.done).toBe(milli(1000 + 5000))
    expect(run([wait(1)], { ...s, challenge: { ...s.challenge!, goal: '1000000333' } }).state.challenge!.done).toBe(String(1_000_000 + 5_000_001)) // 5,000,001.665
    const two = near({ tasks: running({ done: '3599999999' }, { item: 'primes', done: '3599999999' }) })
    expect(run([wait(1)], two).state.challenge!.done).toBe(milli(1000 + 10_000))
  })
  // @spec ECO-CHAL-004
  test('it ends on the tick on which its goal is reached', () => {
    const s = near({ challenge: { item: 'firstThought', goal: milli(1_000_000), done: milli(997_000) } })
    expect(run([wait(2)], s).state.challengesDone).toEqual([])
    const r = run([wait(3)], s)
    expect(r.state.challenge).toBeUndefined(); expect(r.state.challengesDone).toEqual(['firstThought'])
    expect(r.effects).toEqual([{ sourceId: 'firstThought', kind: 'challengeFinished', targetId: 'firstThought', tick: 3, ordinal: 0 }])
    // Also by the share of a job.
    const byJob = run([wait(1)], near({ challenge: { ...s.challenge!, done: milli(994_000) }, tasks: running({ done: '3599999999' }) }))
    expect(byJob.effects.map(e => e.kind)).toEqual(['taskFinished', 'challengeFinished'])
  })
  // @spec ECO-CHAL-005, ECO-CHAL-009
  test('a second one waits for the tick after the first', () => {
    const c = changed(c => { c.challenges.push({ item: 'second', name: 'Second', from: 'neuralNetwork', operations: '5000', taskBps: 0 }) }), s = small({ challenge: { item: 'firstThought', goal: milli(9000), done: '0' } }, 'neuralNetwork'), r = play([wait(30)], { state: s, catalog: c })
    expect(r.effects.map(e => [e.kind, e.targetId, e.tick])).toEqual([['challengeFinished', 'firstThought', 9], ['challengeStarted', 'second', 10], ['challengeFinished', 'second', 15]])
    expect(r.state.challengesDone).toEqual(['firstThought', 'second']); expect(r.state.challenge).toBeUndefined()
    let state = s; const seen: unknown[] = []
    for (let i = 0; i < 30; i++) { const x = play([wait(1)], { state, catalog: c }); state = x.state; seen.push(...x.effects.map(e => [e.kind, e.tick])) }
    expect(state).toEqual(r.state); expect(seen).toEqual(r.effects.map(e => [e.kind, e.tick]))
  })
  // @spec ECO-CHAL-006, ECO-CHAL-007, ECO-CHAL-008
  test('its goal stays, unless the whole machine moves', () => {
    const s = near({ challenge: { item: 'firstThought', goal: milli(1_000_000), done: milli(77) } })
    expect(run([], s, { catalog: changed(c => { c.challenges[0]!.operations = '5' }) }).state.challenge).toEqual(s.challenge)
    expect(run([], { ...s, goal: { feature: 'neuralNetwork', operations: String(BigInt(goalOf('neuralNetwork').operations) / 10n + 1n) } }).state.challenge).toEqual({ item: 'firstThought', goal: milli(10_000_000), done: milli(770) })
    const stage = run([wait(1)], { ...s, operations: before(goalOf('neuralNetwork').operations) })
    expect(stage.state.unlocks.at(-1)!.feature).toBe('neuralNetwork'); expect(stage.state.challenge).toEqual({ item: 'firstThought', goal: milli(1_000_000), done: milli(1077) })
  })
  // @spec ECO-CHAL-009
  test('no decision takes work from it', () => {
    let s = near({ ...much, cycles: rich, skills: knows('dense', 'wide'), steps: at('quantumComputer').steps, tasks: { ...idle, finished: [] } }), last = 0n
    for (const e of [start('weather'), rebuild([], 5), boost(5), learn('dense', 5), gone(9000), wait(5)]) { s = run([e], s).state; const now = BigInt(s.challenge?.done ?? 10n ** 90n); expect(now).toBeGreaterThanOrEqual(last); last = now }
    // One that was finished never comes back.
    expect(play([wait(20)], { state: small({ challengesDone: ['firstThought'] }, 'neuralNetwork') }).effects).toEqual([])
  })
})

describe('Breakthroughs', () => {
  const open = (changes: Partial<NetworksState> = {}) => small({ challengesDone: ['firstThought'], ...changes }, 'quantumComputer'), pick = (item: string) => ({ kind: 'chooseBreakthrough', item }) as const
  // @spec ECO-BREAK-001, ECO-BREAK-002, ECO-BREAK-003
  test('each finished Challenge opens one choice', () => {
    for (const { item } of networks.breakthroughs) { expect(ask(open(), pick(item))).toMatchObject({ allowed: true }); expect(ask(small({}, 'quantumComputer'), pick(item))).toEqual(no('locked')) }
    const one = open({ breakthroughs: broke('stacked') })
    expect(ask(one, pick('photonic'))).toEqual(no('locked')); expect(ask(one, pick('stacked'))).toEqual(no('maxLevel')); expect(attempt([choose('photonic'), choose('photonic')], { state: open() })).toEqual(refused('maxLevel', 1)); expect(attempt([choose('photonic'), choose('stacked')], { state: open() })).toEqual(refused('locked', 1))
    // A later Challenge offers its own and the two that are left, and none of another before it is finished.
    const later = changed(c => { c.challenges.push({ item: 'second', name: 'Second', from: 'neuralNetwork', operations: '5', taskBps: 0 }); c.breakthroughs.push({ item: 'new', name: 'New', from: 'second', effects: [{ raises: 'core', bonus: 5 }] }) })
    expect(ask(open(), pick('new'), later)).toEqual(no('locked'))
    for (const item of ['photonic', 'errorFree', 'new']) expect(ask(open({ challengesDone: ['firstThought', 'second'], breakthroughs: broke('stacked') }), pick(item), later)).toMatchObject({ allowed: true })
    expect(attempt([choose('wing')], { state: open() })).toEqual(fault('malformed'))
  })
  // @spec ECO-BREAK-004
  test('it is banked and multiplies at once', () => {
    const s = open({ cycles: '7', links: '100', tick: 4 }), r = run([choose('photonic')], s)
    expect(r.state).toEqual({ ...s, breakthroughs: [{ item: 'photonic', bonuses: [60_000] }] })
    expect(r.effects).toEqual([{ sourceId: expect.any(String), kind: 'breakthroughChosen', targetId: 'photonic', tick: 4, ordinal: 0 }])
    const links = (x: NetworksState) => normal(x, flat) - normal({ ...x, links: '0' }, flat)
    expect(links(r.state)).toBe(7n * links(s))
    // Stacked circuits make every doubling 5.6% stronger.
    const doubled = open({ cores: '100', memory: '1' }), up = after([choose('stacked')], { state: doubled }) // two doublings
    expect(normal(up)).toBe(BigInt(Math.floor((500_000 * 4 * 1.056 * 1.056) + 5000))); expect(normal(doubled)).toBe(2_005_000n)
    const both = run([choose('errorFree')], open({ challengesDone: ['firstThought', 'x'], breakthroughs: broke('photonic') })).state
    expect(both.breakthroughs.map(b => b.item)).toEqual(['photonic', 'errorFree']); expect(present(both, flat).tasks).toEqual({ slots: 1, pay: 2_500_000, work: 2_000_000 })
  })
  // @spec ECO-BREAK-005
  test('it acts on what runs and never against it', () => {
    const c = changed(c => { c.breakthroughs[0]!.effects = [{ raises: 'overclockLength', bonus: 10_000 }, { raises: 'researchTime', bonus: 5000 }]; c.breakthroughs[1]!.effects = [{ raises: 'overclock', bonus: 10_000 }] })
    const s = open({ boost: { startId: 'b', endTick: 9, cyclesBps: 20_000, opsBps: 30_000 }, jobs: [{ startId: 'j', feature: 'cooling', level: 1, dueTick: 601, paid: '1', bonusBps: 500 }], tasks: running({}) })
    const longer = play([choose('photonic')], { state: s, catalog: c }).state
    expect(longer.boost!.endTick).toBe(19); expect(longer.jobs[0]!.dueTick).toBe(301); expect(longer.tasks).toEqual(s.tasks)
    expect(play([choose('stacked')], { state: s, catalog: c }).state.boost).toEqual({ startId: 'b', endTick: 9, cyclesBps: 40_000, opsBps: 60_000 })
    // More pay and speed count for a job that already runs.
    const r = run([choose('errorFree'), wait(1800)], open({ tasks: running({}) }))
    expect(of(r, 'taskFinished')).toMatchObject([{ tick: 1800, cyclesMilli: '2500' }])
  })
  // @spec ECO-BREAK-006
  test('it cannot be taken back', () => {
    const s = open({ ...much, steps: at('quantumComputer').steps, breakthroughs: broke('photonic'), skills: knows('dense') })
    expect(run([rebuild([])], s).state.breakthroughs).toEqual(s.breakthroughs)
    for (const kind of ['dropBreakthrough', 'undoBreakthrough', 'swapBreakthrough']) expect(attempt([act({ kind, item: 'photonic' } as never)], { state: s })).toEqual(fault('malformed'))
    expect(attempt([choose('stacked')], { state: s })).toEqual(refused('locked'))
  })
})

describe('one tick', () => {
  // @spec ECO-ORDER-001
  test('everything happens in the same order', () => {
    const c = changed(c => { c.awaySeconds = 9999; skillOf('orders', c).effects = [{ raises: 'orders', bonus: 100 }]; skillOf('autoclock', c).effects[0]!.bonus = 200; c.boost.cooldown = 1; c.challenges[0]!.from = 'computeGrid'; c.challenges.push({ item: 'second', name: 'Second', from: 'quantumComputer', operations: '9', taskBps: 0 }) })
    const quantum = goalOf('quantumComputer').operations, s = small({
      tick: 899, ...much, insights: 200, cycles: `9${'0'.repeat(90)}`, operations: before(quantum), steps: at('quantumComputer').steps - 1, orders: { ...allOrders, reserveBps: 0 }, away: { used: 99, allowance: 9999 },
      boost: { startId: 'b', endTick: 900, cyclesBps: 20_000, opsBps: 20_000 }, cooldownUntil: 900, plan: { order: ['cooling'], ceiling: rich },
      jobs: [{ startId: 'j', feature: 'parallelism', level: 1, dueTick: 900, paid: '1', bonusBps: 500 }, { startId: 'k', feature: 'pipelining', level: 1, dueTick: 5000, paid: '1', bonusBps: 500 }],
      skills: [{ item: 'secondLab', cost: 4, bonuses: [1] }, { item: 'orders', cost: 2, bonuses: [100] }, { item: 'autoclock', cost: 3, bonuses: [200] }, { item: 'autoJobs', cost: 22, bonuses: [1, 3000] }],
      tasks: { ...running({ item: 'search', startId: 't', done: '3599999999', pay: milli(100) }), finished: finished(...all.filter(x => x !== 'search')) }, challenge: { item: 'firstThought', goal: milli(5000), done: milli(4990) }
    }, 'computeGrid')
    const o = { state: s, catalog: c }, passed = play([gone(1)], o), price = buying(passed.state, 'link', 1, c).price, r = play([{ ...take('link', 1, price, 1), activity: 'away' }], o)
    const kinds = r.effects.map(e => e.sourceId.startsWith('auto.orders.') ? 'orders' : `${e.kind} ${e.targetId}`).filter((k, i, l) => k !== l[i - 1])
    expect(kinds).toEqual(['boostEnded overclock', 'jobFinished parallelism', 'taskFinished search', 'insights search', 'challengeFinished firstThought', 'unlock quantumComputer', 'challengeStarted second', 'step quantumComputer', 'taskStarted weather', 'jobStarted cooling', 'boostStarted overclock', 'orders', 'purchase link'])
    expect(r.effects.every(e => e.tick === 900)).toBe(true)
    // Lab time comes after the stage and before the plan, so only the project that ran before is shorter.
    expect(passed.state.jobs.map(j => [j.feature, j.dueTick])).toEqual([['pipelining', 4900], ['cooling', 1500]])
    // The job that starts by itself is measured by the machine after the stage. No Challenge ran any more when the stage was reached, so the second one starts at once.
    expect(passed.state.tasks.running[0]!.size).toBe(String(3600n * normal({ ...passed.state, cores: '100', memory: '100', supplies: '0', links: '0', upgrades: [], designs: [] }, c)))
    expect(passed.state.challenge).toEqual({ item: 'second', goal: '9000', done: '0' })
  })
  // @spec ECO-ORDER-002
  test('a job that ends with a stage is paid before the balance is multiplied', () => {
    const s = small({ cycles: '1000', operations: before(goalOf('computeGrid').operations), tasks: running({ done: '3599999999', pay: milli(500) }) })
    expect(run([wait(1)], s).state.cycles).toBe(String((1000 + 1000 + 500) * 80))
  })
})

// The busiest absence that the rules allow: every order buys 100 levels, and jobs are as short as they can be.
// @spec ECO-PERF-008
test.skipIf(beyondOracle)('twelve hours alone are evaluated within 100 milliseconds', () => {
  const c = edited(c => { for (const u of c.upgrades) { u.baseCost = '1'; u.growth = 11 } for (const l of c.tasks.lengths) l.seconds = 3600 })
  const s = at('neuralNetwork', { ...much, cycles: '9'.repeat(200), cores: '9'.repeat(24), memory: '9'.repeat(24), supplies: '9'.repeat(24), links: '9'.repeat(24), upgrades: [own('cooler', 24)], skills: knows(...networks.tree.flatMap(b => b.places.map(p => p.at(-1)!.item))), challengesDone: ['firstThought'], breakthroughs: broke('errorFree') })
  const input = bytes(inputOf([gone(43_200)], { state: s, catalog: c })), took = Array.from({ length: 7 }, () => { const t = performance.now(), r = parse<Played>(engine.evaluate(input)); expect(r.result).toBe('complete'); return { ms: performance.now() - t, r } })
  const { r } = took[0]!, orders = Map.groupBy(r.effects.filter(e => e.sourceId.startsWith('auto.orders.')), e => e.sourceId)
  expect(orders.size).toBe(12); for (const list of orders.values()) expect(list.filter(e => c.upgrades.some(u => u.item === e.targetId)).reduce((n, e) => n + Number(e.bought), 0)).toBe(100)
  expect(of(r, 'boostStarted')).toHaveLength(12); expect(started(r).length).toBeGreaterThan(24)
  expect(Math.min(...took.map(t => t.ms))).toBeLessThan(100)
})
