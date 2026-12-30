import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { URL, fileURLToPath } from 'node:url'
import { describe, expect, test } from 'vitest'
import { createEngine } from '../src/index'
import type { NetworksCatalog, NetworksState } from '../src/index'
import { after, arrived, ask, at, attempt, awake, edited, join, later, mates, normal, place, play, present, price, result, rung, rungs, train } from './awakening-support'
import * as D from './designs-support'
import * as F from './fixed-support'
import * as K from './skills-support'
import * as M from './machines-support'
import * as N from './networks-support'
import { act, boost, buying, done, gone, idle, knows, learn, lengthOf, own, planOn, take, wait } from './networks-support'
import { beyondOracle, bytes, canonical, engine, foundation, machine, parse, text } from './support'

const file = (path: string) => fileURLToPath(new URL(`../../${path}`, import.meta.url))
const fault = (cause: string) => ({ result: 'fault', cause }), refused = (reason: string, index = 0) => ({ result: 'reject', index, reason }), no = (reason: string) => ({ allowed: false, reason })
const rules = awake.companions!, kind = (id: string, c = awake) => c.companions!.kinds.find(k => k.item === id)!, before = (step: string) => String(BigInt(rung(step).operations) - 1n)
/** How many times as much, to a millionth. */
const times = (is: bigint | string, was: bigint | string) => Number(BigInt(is) * 1_000_000_000n / BigInt(was)) / 1e9
const LAST = 'planetaryComputer.5', FIRST = 'artificialIntelligence.1', kinds = awake.tasks.kinds
const of = (r: ReturnType<typeof play>, k: string) => r.effects.filter(e => e.kind === k)
/** What a companion gives at a level, before anything else makes it stronger. */
const points = (id: string, level = 1) => Math.floor(kind(id).effects[0]!.bonus * (10_000 + rules.levelBps * (level - 1)) / 10_000)
/** One second before a job that trains somebody ends. */
const ending = (companion: string | undefined, item = 'weather', more: object = {}) => ({ item, startId: 'r', seconds: 1, size: '1', done: '0', pay: '1000', ...(companion ? { companion } : {}), ...more })
const busy = (s: NetworksState, ...running: object[]) => ({ ...s, tasks: { ...s.tasks, running: [...s.tasks.running, ...running] } }) as NetworksState

describe('rule version 7', () => {
  // @spec ECO-VER-032
  test('companions belong to rule 7 and to nothing else', () => {
    const wrong = (edit: (c: NetworksCatalog) => void) => expect(attempt([wait(1)], { catalog: edited(edit) })).toEqual(fault('malformed'))
    wrong(c => { delete c.companions }); wrong(c => { kind('void', c).from = 'adder.9' }); wrong(c => { kind('void', c).effects[0]!.raises = 'companions' })
    wrong(c => { c.companions!.pairs[0]!.companions = ['pulse', 'nobody'] }); wrong(c => { c.tasks.kinds.at(-1)!.by = 'nobody' })
    expect(N.attempt([wait(1)], { catalog: F.edited(c => { c.companions = structuredClone(rules) }) })).toEqual(fault('malformed'))
    for (const s of [at(LAST, { companions: mates(['nobody', 1]) }), at(LAST, { pairs: [{ item: 'nothing', cost: 6, bonuses: [1] }] }), { ...at(LAST), companions: undefined }, { ...at(LAST), pairs: undefined }, { ...at(LAST), exchange: undefined }]) expect(attempt([wait(1)], { state: JSON.parse(JSON.stringify(s)) })).toEqual(fault('invalidState'))
    expect(F.attempt([wait(1)], { state: { ...F.at('server'), companions: [] } })).toEqual(fault('invalidState'))
  })
  // @spec ECO-VER-034
  test.skipIf(beyondOracle)('the engine still returns the published bytes of networks.2', () => {
    // The digests of older lists stand in fixed.test.ts and networks.test.ts.
    const published = readFileSync(file('engine/corpus/networks-2.json'), 'utf8')
    expect(createHash('sha256').update(published).digest('hex')).toBe('fa07b9f0cc7180b3a5a12538630ec142cdc53405e2555ab46e284151cab774eb')
    for (const c of JSON.parse(published) as { name: string; call: 'evaluate' | 'quote'; input: string; output: string }[]) expect(text(engine[c.call](bytes(c.input))), c.name).toBe(c.output)
  })
  // @spec ECO-VER-035
  test('a save cannot go back, and a quote never moves an older one', () => {
    for (const catalog of [foundation, M.machines, D.designs, K.skills, N.networks, F.fixed]) expect(attempt([wait(1)], { state: at(FIRST), catalog: catalog as never })).toEqual(fault('versionMismatch'))
    expect(ask(at(FIRST), { kind: 'overclock' })).toMatchObject({ allowed: true })
    for (const old of [machine(), M.at('register'), D.at('register'), K.at('register'), N.at('register'), F.at('register')]) expect(ask(old as never, { kind: 'overclock' })).toEqual(fault('versionMismatch'))
  })
  // @spec ECO-VER-036
  test('a new machine starts as under networks.2, without companions', () => {
    expect(after([])).toEqual({ ...F.after([]), stateVersion: 7, companions: [], pairs: [], exchange: false })
  })
})

describe('companions', () => {
  // @spec ECO-MATE-001, ECO-MATE-002
  test('one arrives with its step and knows as much as the others do on average', () => {
    const s = at('artificialIntelligence.2', { operations: before('artificialIntelligence.3'), companions: mates(['dynamo', 41]) }), r = play([wait(1)], { state: s })
    expect(r.state.companions).toEqual(mates(['dynamo', 41], ['frost', 41]))
    expect(of(r, 'companionArrived')).toMatchObject([{ sourceId: 'artificialIntelligence.3', targetId: 'frost', lessons: 41 }])
    // The first knows nothing, and an average is rounded down.
    expect(after([wait(1)], { state: at('neuralNetwork.5', { operations: before(FIRST) }) }).companions).toEqual(mates(['dynamo', 0]))
    expect(after([wait(1)], { state: at('generalIntelligence.2', { operations: before('generalIntelligence.3'), companions: mates(['dynamo', 5], ['frost', 3], ['pulse', 2]) }) }).companions!.at(-1)).toEqual({ item: 'hunch', lessons: 3 })
    // Several on one tick get the same.
    const all = play([wait(1)], { state: at('artificialIntelligence.2', { operations: before('generalIntelligence.3'), companions: mates(['dynamo', 40]) }) })
    expect(all.state.companions).toEqual(mates(['dynamo', 40], ['frost', 40], ['pulse', 40], ['hunch', 40]))
    expect(of(all, 'companionArrived').map(e => e.targetId)).toEqual(['frost', 'pulse', 'hunch'])
  })
  // @spec ECO-MATE-003, ECO-MATE-005
  test('each is a factor of its own from the tick on which it arrives', () => {
    const s = at(LAST, { companions: [] }), alone = (id: string, changes: Partial<NetworksState> = {}) => { const x = { ...s, ...changes }; return times(normal({ ...x, companions: mates([id, 0]) }), normal(x)) }
    expect(alone('dynamo')).toBeCloseTo(1 + points('dynamo') / 10_000, 6)
    const both = times(normal({ ...s, companions: mates(['dynamo', 0], ['frost', 0]) }), normal(s))
    expect(both).toBeCloseTo((1 + points('dynamo') / 10_000) * (1 + points('frost') / 10_000), 6)
    // One more is always counted.
    expect(alone('frost')).toBeCloseTo(1 + points('frost') / 10_000, 6); expect(alone('frost', { upgrades: [own('cooler', 9)] })).toBeCloseTo(1 + 10 * points('frost') / 10_000, 6)
    expect(alone('quirk')).toBeCloseTo(1 + points('quirk') / 10_000, 6)
    const chips = awake.designs.filter(d => ['attention', 'oneMind', 'layers'].includes(d.item)).map(d => ({ item: d.item, bonuses: d.effects.map(e => e.bonus) }))
    expect(alone('quirk', { designs: chips })).toBeCloseTo(1 + 3 * points('quirk') / 10_000, 6) // Layers is older.
    expect(alone('void')).toBeCloseTo(1 + 30 * points('void') / 10_000, 6); expect(alone('void', at('artificialIntelligence.4', { companions: [] }))).toBeCloseTo(1 + 4 * points('void') / 10_000, 6)
    const cycles = (x: NetworksState) => BigInt(present(x).rates.cyclesMilli), run = [{ startId: 'j', feature: 'robotics', level: 1, dueTick: 9999, paid: '1', bonusBps: 1 }]
    expect(times(cycles({ ...s, jobs: run, companions: mates(['hunch', 0]) }), cycles({ ...s, jobs: run }))).toBeCloseTo(1 + 2 * points('hunch') / 10_000, 6)
    expect(times(cycles({ ...s, companions: mates(['hunch', 0]) }), cycles(s))).toBeCloseTo(1 + points('hunch') / 10_000, 6)
    // The second on which Dynamo arrives still counts without it, the next one with it.
    const eve = at('neuralNetwork.5', { operations: before(FIRST) }), one = after([wait(1)], { state: eve }), two = after([wait(1)], { state: one })
    expect(times(BigInt(two.operations) - BigInt(one.operations), normal(one) / 1000n)).toBeCloseTo(1, 6)
  })
  // @spec ECO-MATE-004
  test('nothing that a player can decide takes one away', () => {
    const s = at(LAST, { skills: knows('dense'), rebuild: true, companions: arrived(LAST).map((k, i) => ({ ...k, lessons: i })) })
    for (const e of [boost(), N.rebuild([]), join('hotStart'), act({ kind: 'setAutoTasks', on: false }), train('weather', 'echo')]) { const r = attempt([e], { state: s }); if (r.result === 'complete') expect(r.state.companions).toEqual(s.companions) }
  })
  // @spec ECO-MATE-006
  test('Pulse turns every second that Overclock adds into lab time', () => {
    const s = at(LAST, { companions: mates(['pulse', 0]) }), r = play([boost()], { state: s }), seconds = r.state.boost!.endTick, lab = Math.floor(seconds * points('pulse') / 10_000)
    expect(of(r, 'boostStarted')).toMatchObject([{ labSeconds: lab }]); expect(r.state.tasks.labSeconds).toBe(lab)
    // One that still runs only adds what is new.
    const second = play([boost()], { state: { ...s, boost: { startId: 'b', endTick: seconds - 4, cyclesBps: 30_000, opsBps: 30_000 }, cooldownUntil: 0 } })
    expect(second.state.tasks.labSeconds).toBe(Math.floor(4 * points('pulse') / 10_000))
    // It shortens the project that runs, like the lab time of a job.
    const jobs = [{ startId: 'j', feature: 'robotics', level: 1, dueTick: 5000, paid: '1', bonusBps: 1 }]
    expect(after([boost(), wait(1)], { state: { ...s, jobs } })).toMatchObject({ jobs: [{ dueTick: 5000 - lab }], tasks: { labSeconds: 0 } })
  })
  // @spec ECO-MATE-007
  test('an Overclock that something else makes longer gives none', () => {
    const s = at(LAST, { companions: mates(['pulse', 0]), boost: { startId: 'b', endTick: 100, cyclesBps: 30_000, opsBps: 30_000 }, cooldownUntil: 900, cycles: '9'.repeat(99) }), r = after([take('capacitor', 1, buying(s, 'capacitor', 1, awake).price)], { state: s })
    expect(r.boost!.endTick).toBeGreaterThan(100); expect(r.tasks.labSeconds).toBe(0)
  })
  // @spec ECO-MATE-008
  test('Atlas gives back a part of what an upgrade costs, also to orders, and the whole price is needed', () => {
    const s = at(LAST, { companions: mates(['atlas', 0]) }), { price } = buying(s, 'neurons', 3, awake), p = BigInt(price), part = BigInt(10_000 + points('atlas')), back = p * (part - 10_000n) / part
    const r = play([take('neurons', 3, price)], { state: { ...s, cycles: price } })
    expect(r.state.cycles).toBe(String(back)); expect(of(r, 'purchase')).toMatchObject([{ cyclesDelta: `-${price}`, cyclesBack: String(back) }])
    expect(ask({ ...s, cycles: price }, { kind: 'buy', item: 'neurons', levels: '3' })).toMatchObject({ allowed: true, price, back: String(back) })
    expect(attempt([take('neurons', 3, price)], { state: { ...s, cycles: String(p - 1n) } })).toEqual(refused('insufficientCycles'))
    // Parts and designs cost what they cost.
    const core = buying(s, 'core', 1, awake).price; expect(after([take('core', 1, core)], { state: { ...s, cycles: core } }).cycles).toBe('0')
    const lazy = at(LAST, { companions: mates(['atlas', 0]), cycles: `2${'0'.repeat(60)}`, skills: knows(...N.path('orders')), orders: { parts: false, upgrades: true, designs: false, reserveBps: 0 } }), bought = of(play([gone(20_000)], { state: lazy }), 'purchase')
    expect(bought.length).toBeGreaterThan(0); 
    // An order buys level after level, and each time the part is rounded down.
    for (const e of bought) { const c = -BigInt(e.cyclesDelta!), short = c * (part - 10_000n) / part - BigInt(e.cyclesBack!); expect(short).toBeGreaterThanOrEqual(0n); expect(short).toBeLessThanOrEqual(1000n) }
  })
  // @spec ECO-MATE-009
  test('Joined minds multiplies the points of every companion', () => {
    const { effects } = awake.breakthroughs.find(b => b.item === 'joinedMinds')!, minds = [{ item: 'joinedMinds', bonuses: effects.map(e => e.bonus) }], s = at(LAST, { challengesDone: ['firstThought', 'firstChoice'], breakthroughs: minds, companions: arrived(LAST).map(k => ({ ...k, lessons: rules.every })) })
    expect(present(s).companions).toEqual(rules.kinds.map(k => ({ item: k.item, bonuses: k.effects.map(() => Math.floor(points(k.item, 2) * (10_000 + effects[0]!.bonus) / 10_000) * (k.item === 'void' ? 30 : 1)) })))
  })
  // @spec ECO-MATE-010
  test('a quote says what every companion gives before and after, also those to come', () => {
    const s = at('artificialIntelligence.3', { cycles: '9'.repeat(200) }), q = ask(s, { kind: 'buy', item: 'cooler', levels: '1' })
    if (!('present' in q)) throw new Error('no offer')
    expect(q.present.companions!.map(k => k.item)).toEqual(rules.kinds.map(k => k.item)); expect(q.companions).toEqual(q.present.companions!.map(k => k.item === 'frost' ? { ...k, bonuses: [2 * points('frost')] } : k))
    expect(q.present.companions!.map(k => k.bonuses)).toEqual(rules.kinds.map(k => [points(k.item) * (k.item === 'void' ? 3 : 1)])); expect(q).toHaveProperty('price'); expect(q).not.toHaveProperty('back')
    expect(BigInt(q.rates.operationsMilli)).toBeGreaterThan(BigInt(q.present.rates.operationsMilli)) // Frost likes coolers.
  })
})

describe('lessons', () => {
  // @spec ECO-LESSON-001
  test.each(['weather', 'proteins', 'primes'])('a finished %s teaches its companion as much as its length says', item => {
    const lessons = lengthOf(item, awake).lessons!, s = busy(at(LAST), ending('echo', item)), r = play([wait(1)], { state: s })
    expect(r.state.companions!.find(k => k.item === 'echo')!.lessons).toBe(lessons); expect(r.state.companions!.filter(k => k.lessons).length).toBe(1)
    expect(of(r, 'taskFinished')).toMatchObject([{ targetId: item, companion: 'echo', lessons }])
  })
  // @spec ECO-LESSON-002, ECO-LESSON-003
  test('level L needs every × L × (L − 1) ÷ 2 lessons and adds levelBps', () => {
    const level = (lessons: number) => present(at(LAST, { companions: mates(['dynamo', lessons]) })).companions![0]!.bonuses[0]!
    for (const L of [2, 3, 9, 40]) { const n = rules.every * L * (L - 1) / 2; expect(level(n), `${L}`).toBe(points('dynamo', L)); expect(level(n - 1), `${L}`).toBe(points('dynamo', L - 1)) }
    const s = (lessons: number) => busy(at(LAST, { companions: mates(['dynamo', lessons]) }), ending('dynamo'))
    expect(of(play([wait(1)], { state: s(rules.every - 2) }), 'companionLevel')).toMatchObject([{ targetId: 'dynamo', level: 2 }]); expect(of(play([wait(1)], { state: s(rules.every - 3) }), 'companionLevel')).toEqual([])
    // Many levels at once are told once.
    const quick = edited(c => { c.companions!.every = 1; c.tasks.lengths[0]!.lessons = 10 })
    expect(of(play([wait(1)], { state: s(0), catalog: quick }), 'companionLevel')).toMatchObject([{ level: 5 }])
  })
  /** Whom each offer trains, as a quote says. */
  const faces = (s: NetworksState, c = awake) => c.tasks.kinds.flatMap(k => { const q = ask(s, { kind: 'startTask', item: k.item }, c) as { size?: string; companion?: string }; return q.size ? [[k.item, q.companion]] : [] })
  const counted = (finished: [string, number][], changes: Partial<NetworksState> = {}) => at(LAST, { ...changes, tasks: { ...at(LAST).tasks, finished: kinds.map(k => ({ item: k.item, count: finished.find(f => f[0] === k.item)?.[1] ?? 99 })) } })
  // @spec ECO-LESSON-004
  test('the face of an offer follows from how often its kind was done', () => {
    const name = (n: number) => rules.kinds[n % 9]!.item, index = (item: string) => kinds.findIndex(k => k.item === item)
    expect(faces(counted([['weather', 1], ['proteins', 2], ['galaxies', 0]]))).toEqual([['weather', name(1)], ['proteins', name(3 + 2)], ['galaxies', name(index('galaxies'))]])
    // Two offers never show the same one while another is free.
    expect(faces(counted([['weather', 3], ['proteins', 0], ['galaxies', 5]]))).toEqual([['weather', name(3)], ['proteins', name(4)], ['galaxies', name(5)]])
    expect(faces(counted([['weather', 4]], { companions: mates(['frost', 0]) })).map(f => f[1])).toEqual(['frost', 'frost', 'frost'])
    // Whoever takes the offers of one kind meets everybody within nine.
    expect(new Set(Array.from({ length: 9 }, (_, n) => faces(counted([['weather', n]]))[0]![1])).size).toBe(9)
  })
  // @spec ECO-LESSON-005, ECO-LESSON-006
  test('a job trains whom the decision names, and otherwise the face', () => {
    const s = counted([['weather', 1]]), trains = (e: ReturnType<typeof train>, x = s) => after([e], { state: x }).tasks
    expect(faces(s)[0]).toEqual(['weather', 'frost'])
    expect(trains(train('weather')).running.at(-1)).toMatchObject({ companion: 'frost' }); expect(trains(train('weather'))).not.toHaveProperty('favorite')
    expect(trains(train('weather', 'void'))).toMatchObject({ favorite: 'void', running: [{}, { companion: 'void' }] })
    expect(trains(train('weather'), at('neuralNetwork.5')).running[0]).not.toHaveProperty('companion')
  })
  // @spec ECO-LESSON-007
  test('nobody can be named who is not there', () => {
    const s = at('artificialIntelligence.2')
    for (const e of [train('weather', 'frost'), later('weather', 'frost')]) expect(attempt([e], { state: s })).toEqual(refused('locked'))
    for (const e of [train('weather', 'nobody'), later('weather', 'nobody')]) expect(attempt([e], { state: s })).toEqual(fault('malformed'))
  })
  // @spec ECO-LESSON-008
  test('the quote of a job says whom it trains and how much', () => {
    expect(ask(counted([['weather', 1]]), { kind: 'startTask', item: 'weather' })).toMatchObject({ allowed: true, companion: 'frost', lessons: 2, size: expect.any(String), pay: expect.any(String), insights: 0 })
    const full = busy(counted([['weather', 1]]), ending('dynamo', 'traffic', { size: '9'.repeat(99), seconds: 9999 }))
    expect(ask(full, { kind: 'startTask', item: 'weather' })).toMatchObject({ allowed: false, reason: 'slotBusy', companion: 'frost' })
  })
})

describe('the next job', () => {
  const long = { size: '9'.repeat(200), seconds: 99_999 }, full = (changes: Partial<NetworksState> = {}) => busy(at(LAST, changes), ending('echo', 'weather', long))
  // @spec ECO-QUEUE-001
  test('one choice waits while every slot is busy, and a later one replaces it', () => {
    const e = later('proteins', 'frost'), f = later('primes'), s = after([e], { state: full() })
    expect(s.tasks).toMatchObject({ next: { item: 'proteins', companion: 'frost', startId: e.eventId }, favorite: 'frost' })
    const face = (ask(full(), { kind: 'startTask', item: 'primes' }) as { companion: string }).companion
    expect(after([f], { state: s }).tasks.next).toEqual({ item: 'primes', companion: face, startId: f.eventId })
  })
  // @spec ECO-QUEUE-002, ECO-QUEUE-011
  test('only a kind on offer can wait, and one comes with its stage', () => {
    expect(attempt([later('traffic')], { state: { ...full(), tasks: { ...full().tasks, finished: [] } } })).toMatchObject({ result: 'complete' })
    for (const item of ['weather', 'search', 'harmony']) expect(attempt([later(item)], { state: full() }), item).toEqual(refused('locked'))
    const fresh = (step: string) => { const s = at(step); return kinds.filter(k => k.from && 'size' in ask({ ...s, tasks: { ...s.tasks, finished: s.tasks.finished.filter(f => !kinds.find(k => k.item === f.item)!.from) } }, { kind: 'startTask', item: k.item })).map(k => k.item) }
    expect([fresh('neuralNetwork.5'), fresh(FIRST), fresh('superintelligence.5'), fresh('autonomousFactory.1'), fresh('planetaryNetwork.1')]).toEqual([[], ['translation'], ['translation'], ['translation', 'robotWalk'], ['translation', 'robotWalk', 'climate']])
    expect(attempt([wait(1)], { catalog: edited(c => { c.tasks.kinds[0]!.from = 'nowhere' }) })).toEqual(fault('malformed'))
    expect(F.attempt([wait(1)], { catalog: F.edited(c => { c.tasks.kinds[0]!.from = 'computeGrid' }) })).toEqual(fault('malformed'))
  })
  // @spec ECO-QUEUE-003, ECO-QUEUE-004, ECO-ORDER-003
  test.each([['while the app is open', wait], ['while away', gone]] as const)('it starts in the first free slot, before any automatic job, %s', (_name, time) => {
    const base = at(LAST, { skills: knows('lanes', 'secondJob', 'autoJobs') }), s = busy(base, ending('echo', 'weather', { size: String(normal(base) * 3n - 1n), seconds: 99 }), ending('echo', 'traffic', long)), e = later('proteins', 'frost'), r = play([e, time(9)], { state: s })
    const started = of(r, 'taskStarted'), over = of(r, 'taskFinished')[0]!.tick
    expect(started[0]).toMatchObject({ sourceId: e.eventId, targetId: 'proteins', companion: 'frost', tick: over }); expect(r.state.tasks).not.toHaveProperty('next')
  })
  // @spec ECO-QUEUE-004
  test('an automatic job never takes the kind that waits', () => {
    const s = at(LAST, { skills: knows(...N.path('autoJobs')), tasks: { ...at(LAST).tasks, next: { item: 'weather', companion: 'echo', startId: 'n' } } }), both = play([gone(3)], { state: s })
    expect(of(both, 'taskStarted').filter(e => e.targetId === 'weather')).toMatchObject([{ sourceId: 'n' }])
    expect(of(both, 'taskStarted').filter(e => e.targetId !== 'weather').every(e => e.sourceId.startsWith('auto.'))).toBe(true)
  })
  // @spec ECO-QUEUE-005
  test('starting it by hand starts it once', () => {
    const s = at(LAST, { tasks: { ...at(LAST).tasks, next: { item: 'weather', companion: 'echo', startId: 'n' } } }), r = after([train('weather', 'void'), wait(3)], { state: s })
    expect(r.tasks.running.filter(t => t.item === 'weather')).toMatchObject([{ companion: 'void' }]); expect(r.tasks).not.toHaveProperty('next')
  })
  // @spec ECO-QUEUE-006
  test('automatic jobs stay with the companion that was chosen last', () => {
    const s = at(LAST, { skills: knows('lanes', 'autoJobs') }), offers = ['weather', 'proteins', 'primes'].map(item => (ask(s, { kind: 'startTask', item }) as { companion: string }).companion), first = (favorite?: string) => of(play([gone(1)], { state: { ...s, tasks: { ...s.tasks, ...(favorite ? { favorite } : {}) } } }), 'taskStarted')[0]
    expect(new Set(offers).size).toBe(3)
    for (const [i, item] of ['weather', 'proteins', 'primes'].entries()) expect(first(offers[i]!)).toMatchObject({ targetId: item, companion: offers[i] })
    const absent = rules.kinds.map(k => k.item).find(k => !offers.includes(k))!
    expect(first(absent)).toMatchObject({ targetId: 'weather' }); expect(first()).toMatchObject({ targetId: 'weather' })
  })
  // @spec ECO-QUEUE-007
  test.each([['while the app is open', wait], ['while away', gone]] as const)('Chorus does its own job without a break, %s', (_name, time) => {
    const s = at(LAST, { companions: arrived(LAST).map((k, i) => ({ ...k, lessons: [3, 1, 4, 1, 5, 9, 2, 6, 5][i]! })) }), free = { ...s, tasks: { ...s.tasks, running: [] } }, r = play([time(1)], { state: free })
    expect(of(r, 'taskStarted')).toMatchObject([{ sourceId: 'own.task.1', targetId: 'harmony', companion: 'frost' }])
    // Not in a season, not before Chorus is there, and not without paid time.
    expect(of(play([time(1)], { state: free, mode: 'season' }), 'taskStarted')).toEqual([])
    expect(of(play([time(1)], { state: at('generalIntelligence.5') }), 'taskStarted')).toEqual([])
    expect(of(play([gone(50)], { state: { ...free, away: { used: 100, allowance: 100 } } }), 'taskStarted')).toEqual([])
    // It goes on by itself.
    const again = play([wait(3)], { state: { ...free, tasks: { ...free.tasks, running: [ending('dynamo', 'harmony')] } } as NetworksState })
    expect(of(again, 'taskFinished')).toMatchObject([{ targetId: 'harmony', companion: 'dynamo' }]); expect(of(again, 'taskStarted')).toHaveLength(1)
  })
  // @spec ECO-QUEUE-008
  test('its job takes no slot and is never on offer', () => {
    const s = at(LAST)
    expect(s.tasks.running.map(t => t.item)).toEqual(['harmony'])
    expect(attempt([train('weather')], { state: s })).toMatchObject({ result: 'complete' })
    for (const e of [train('harmony'), later('harmony')]) expect(attempt([e], { state: { ...s, tasks: { ...s.tasks, running: [] } } })).toEqual(refused('locked'))
  })
  // @spec ECO-QUEUE-009
  test('Chorus is paid more for it', () => {
    const paid = (companions: NetworksState['companions'], item: string) => of(play([wait(1)], { state: { ...at(companions!.length > 5 ? 'autonomousFactory.3' : 'superintelligence.1', { companions: companions! }), tasks: { ...at(LAST).tasks, running: [ending(undefined, item, { pay: '10000000' })] } } as NetworksState }), 'taskFinished')[0]!.cyclesMilli
    expect(paid(arrived('superintelligence.1'), 'harmony')).toBe(String(1000 * (10_000 + points('chorus')))); expect(paid(arrived('superintelligence.1'), 'weather')).toBe('10000000')
    const both = BigInt(paid(arrived('autonomousFactory.3'), 'harmony')!)
    expect(both).toBe(10_000_000n * BigInt(10_000 + points('chorus')) * BigInt(10_000 + points('echo')) / 100_000_000n)
  })
  // @spec ECO-QUEUE-010
  test('the same jobs start on the same ticks in any number of pieces', () => {
    const skills = knows(...N.path('autoJobs')), s = busy(at(LAST, { skills, companions: arrived(LAST).map((k, i) => ({ ...k, lessons: 30 * i })), tasks: { ...at(LAST).tasks, favorite: 'echo', next: { item: 'primes', companion: 'void', startId: 'n' } } }), ending('echo', 'weather'))
    for (const time of [gone, wait]) {
      const whole = play([time(30_000)], { state: s }); let state = s; const seen = []
      for (const n of [1, 6, 700, 9293, 1, 19_999]) { const r = play([time(n)], { state }); state = r.state; seen.push(...of(r, 'taskStarted'), ...of(r, 'taskFinished')) }
      const told = (all: { targetId: string; tick: number; companion?: string }[]) => all.map(e => [e.tick, e.targetId, e.companion].join()).sort()
      expect(told(seen)).toEqual(told([...of(whole, 'taskStarted'), ...of(whole, 'taskFinished')])); expect(state).toEqual(whole.state); expect(seen.length).toBeGreaterThan(2)
    }
  })
})

describe('pairs', () => {
  const s = at(LAST), order = rules.pairs.flatMap(p => p.results.map(r => r.item))
  /** A list on which 'Full speed' costs so much that a machine that chose it has only this many Insights left. */
  const dear = (n: number, pairs: NonNullable<NetworksState['pairs']> = [], changes: Partial<NetworksState> = {}) => {
    const cost = 500 - n - pairs.reduce((sum, p) => sum + p.cost, 0), catalog = edited(c => { c.companions!.pairs.flatMap(p => p.results).find(r => r.item === 'fullSpeed')!.cost = cost })
    return { catalog, state: at(LAST, { ...changes, pairs: [...pairs, { ...result('fullSpeed'), cost }].sort((a, b) => order.indexOf(a.item) - order.indexOf(b.item)) }) }
  }
  // @spec ECO-PAIR-001
  test.each(rules.pairs.flatMap(p => p.results.map(r => [r.item] as const)))('%s holds its Insights, keeps its bonus and is a factor of its own', item => {
    const e = join(item), r = play([e], { state: s }), { cost, effects } = rules.pairs.flatMap(p => p.results).find(x => x.item === item)!
    expect(r.state).toEqual({ ...s, pairs: [{ item, cost, bonuses: effects.map(x => x.bonus) }] }); expect(of(r, 'pairChosen')).toMatchObject([{ sourceId: e.eventId, targetId: item }])
    const q = ask(s, { kind: 'choosePair', item }); if (!('present' in q)) throw new Error('no offer')
    expect(q).toMatchObject({ allowed: true, insights: cost }); expect(canonical(q)).not.toBe(canonical({ ...q, ...q.present }))
    if (item === 'fullSpeed') expect(times(normal(r.state), normal(s))).toBeCloseTo(1 + effects[0]!.bonus / 10_000, 6)
    if (item === 'coldRooms') { const cool = (x: NetworksState) => normal({ ...x, upgrades: [own('cooler', 4)] }); expect(times(cool(r.state), cool(s))).toBeCloseTo(1 + 5 * effects[0]!.bonus / 10_000, 6) }
  })
  // @spec ECO-PAIR-002, ECO-PAIR-003, ECO-PAIR-005
  test('a companion that is missing, the same result again and an exchange that is not free are refused', () => {
    expect(attempt([join('hotStart')], { state: at('artificialIntelligence.5') })).toEqual(refused('locked')); expect(attempt([join('hotStart')], { state: at('generalIntelligence.1') })).toMatchObject({ result: 'complete' })
    const held = { ...s, pairs: [result('hotStart')] }
    for (const exchange of [true, false]) expect(attempt([join('hotStart', 0)], { state: { ...held, exchange } })).toEqual(refused('maxLevel'))
    expect(attempt([join('coldRooms', 0)], { state: held })).toEqual(refused('locked')); expect(ask(held, { kind: 'choosePair', item: 'coldRooms' })).toEqual(no('locked'))
  })
  // @spec ECO-PAIR-004, ECO-PAIR-008
  test('an exchange costs nothing, keeps what is held and is used up', () => {
    const o = dear(0, [{ ...result('hotStart'), cost: 4 }], { exchange: true }), held = o.state, other = held.pairs!.slice(1), r = play([join('coldRooms', 0)], o)
    expect(r.state).toEqual({ ...held, exchange: false, pairs: [{ ...result('coldRooms'), cost: 4 }, ...other] }); expect(of(r, 'pairExchanged')).toMatchObject([{ targetId: 'coldRooms' }])
    expect(ask(held, { kind: 'choosePair', item: 'coldRooms' }, o.catalog)).toMatchObject({ insights: 0 }); expect(attempt([join('coldRooms')], o)).toEqual(refused('priceChanged'))
    // Another pair is a new choice.
    expect(attempt([join('encore', 0)], o)).toEqual(refused('priceChanged'))
  })
  // @spec ECO-PAIR-006
  test('each stage makes one exchange free, a step does not', () => {
    const reach = (from: string, to: string) => after([wait(1)], { state: at(from, { operations: before(to) }) }).exchange
    expect(reach('superintelligence.5', 'autonomousFactory.1')).toBe(true); expect(reach('superintelligence.4', 'superintelligence.5')).toBe(false)
  })
  // @spec ECO-PAIR-007
  test('what pairs hold can be spent neither on skills nor by a rebuild', () => {
    const cost = N.skillOf('dense').cost, x = (n: number) => dear(n, [result('hotStart')], { rebuild: true })
    expect(attempt([learn('dense')], x(cost))).toMatchObject({ result: 'complete' }); expect(attempt([learn('dense')], x(cost - 1))).toEqual(refused('insufficientInsights'))
    expect(after([N.rebuild([])], x(6)).pairs).toEqual(x(6).state.pairs)
    // A rebuild frees what the skills hold, and nothing of what the pairs do.
    expect(attempt([N.rebuild(['dense'])], x(cost - 1))).toEqual(refused('insufficientInsights')); expect(attempt([N.rebuild(['dense'])], x(cost))).toMatchObject({ result: 'complete' })
    // And the skills that are learned leave the rest for pairs.
    expect(attempt([join('encore')], dear(5))).toEqual(refused('insufficientInsights'))
  })
  // @spec ECO-PAIR-008
  test('the Insights must be there and as quoted', () => {
    expect(attempt([join('hotStart', 5)], { state: s })).toEqual(refused('priceChanged')); expect(attempt([join('hotStart')], dear(price('hotStart') - 1))).toEqual(refused('insufficientInsights'))
  })
  // @spec ECO-PAIR-009
  test('a result acts at once on what runs', () => {
    const jobs = [{ startId: 'j', feature: 'robotics', level: 1, dueTick: 10_000, paid: '1', bonusBps: 1 }], run = { ...s, jobs, boost: { startId: 'b', endTick: 100, cyclesBps: 1, opsBps: 1 }, cooldownUntil: 900 }
    const left = after([join('goodGuess')], { state: run }).jobs[0]!.dueTick; expect(left).toBeLessThan(10_000); expect(left).toBeGreaterThan(1)
    expect(after([join('hotStart')], { state: run }).boost!.opsBps).toBeGreaterThan(1)
  })
})

describe('moving a save to rule 7', () => {
  // @spec ECO-MOVE-044
  test('one of networks.2 keeps everything and meets whom it has earned', () => {
    const s = F.at('neuralNetwork', { cores: '123', memory: '45', supplies: '6', links: '7', cycles: '89', operations: rung('neuralNetwork.4').operations, steps: place('neuralNetwork.4'), insights: 300, upgrades: [own('clock', 3)], research: [done('parallelism', 2)], plan: { order: ['parallelism'], ceiling: '77' }, tasks: { ...idle, running: [ending(undefined)] as never, labSeconds: 5 } })
    const { goal: _, ...kept } = F.after([], { state: s })
    expect(play([], { state: s })).toMatchObject({ effects: [], state: { ...kept, stateVersion: 7, companions: [], pairs: [], exchange: false } })
    const far = play([], { state: { ...s, operations: rung('generalIntelligence.1').operations } })
    expect(far.state).toMatchObject({ cores: '123', cycles: '89', plan: s.plan, exchange: true, insights: s.insights + 7, companions: mates(['dynamo', 0], ['frost', 0], ['pulse', 0]) })
    expect(BigInt(far.state.speed)).toBe(BigInt(s.speed) * BigInt(awake.stages[13]!.speed) * BigInt(awake.stages[14]!.speed)); expect(far.state.tasks).toEqual(s.tasks)
  })
  // @spec ECO-MOVE-045
  test('an older one goes through fixed prices in the same evaluation', () => {
    for (const s of [N.at('quantumComputer', { cores: '900', memory: '800', supplies: '700', links: '600' }), K.at('server'), D.at('computer'), M.at('processor'), machine({ operations: '900000' })]) {
      const there = after([], { state: s as never }), way = F.after([], { state: s as never })
      expect(there).toEqual({ ...way, stateVersion: 7, companions: [], pairs: [], exchange: there.exchange, goal: there.goal, unlocks: way.unlocks.map(u => ({ ...u, catalogId: u.catalogId === 'networks.2' ? 'awakening.1' : u.catalogId })) })
    }
  })
  // @spec ECO-MOVE-046
  test('decisions of networks.2 keep their form and their price', () => {
    const s = F.at('neuralNetwork', { cores: '1000', memory: '1000', supplies: '1000', links: '1000', cycles: `9${'0'.repeat(70)}`, insights: 200, tasks: { ...idle }, challengesDone: ['firstThought'], skills: knows('labs') })
    const events = [take('core', 5, buying(s, 'core', 5, F.fixed).price), learn('lanes'), N.start('weather'), boost(3), planOn(['parallelism'], '99'), wait(500)], old = F.play(events, { state: s }), now = play(events, { state: s })
    expect(now.state).toEqual({ ...old.state, stateVersion: 7, companions: [], pairs: [], exchange: false, goal: now.state.goal }); expect(now.state.goal.feature).toBe('artificialIntelligence'); expect(now.effects).toEqual(old.effects)
  })
})

describe('the published list', () => {
  const section = readFileSync(file('docs/intent/economy/economy-design.md'), 'utf8').split('## Awakening rules\n')[1]!.split('\n## ')[0]!
  const table = (first: string) => section.split('\n\n').map(t => t.split('\n').filter(l => l.startsWith('| ')).map(l => l.split('|').slice(1, -1).map(c => c.trim()))).filter(t => t[0]?.join('|').startsWith(first)).at(-1)!.slice(1)
  const amount = (t: string) => { const m = t.match(/^(?:([\d.]+) × )?10\^(\d+)$/); if (!m) return t.replaceAll(',', ''); const [whole = '1', part = ''] = (m[1] ?? '1').split('.'); return String(BigInt(whole + part) * 10n ** BigInt(Number(m[2]) - part.length)) }
  const id = (title: string) => title[0]!.toLowerCase() + title.slice(1).replace(/ (\w)/g, (_, c) => c.toUpperCase()), PART: Record<string, string> = { cores: 'core', memory: 'memory', supplies: 'supply', links: 'link' }, number = (t: string) => Number(amount(t))
  const GROWS: Record<string, string> = { cooler: 'coolers', 'running project': 'running', 'new design': 'newDesigns', 'new step': 'newSteps' }
  const effects = (t: string) => t.split(', ').map(e => { const [, raises, bonus, grows] = e.match(/^(\w+) ([\d,]+)(?: for every (.+))?$/)!; return { raises, bonus: number(bonus!), ...(grows ? { grows: { with: GROWS[grows], every: 1 } } : {}) } })
  const fresh = <T extends object>(now: readonly T[], old: readonly T[]) => { const name = (x: object) => (x as { item?: string; feature?: string }).item ?? (x as { feature: string }).feature; return now.filter(x => !old.some(o => name(o) === name(x))) }
  // @spec ECO-VER-033
  test('it is networks.2 with the tables of the design, and nothing else', () => {
    expect(readFileSync(file('engine/catalogs/awakening.1.json'), 'utf8')).toBe(canonical(awake))
    const old = F.fixed, stages = fresh(awake.stages, old.stages), shops = fresh(awake.upgrades, old.upgrades), plans = fresh(awake.designs, old.designs), studies = fresh(awake.research, old.research)
    expect(table('Stage|Speed')).toHaveLength(6)
    expect(stages).toEqual(table('Stage|Speed').map(([name, speed, first, ...more]) => ({ feature: id(name!), speed: number(speed!), prices: 1, operations: amount(first!), insights: 1, steps: more.map(o => ({ operations: amount(o), insights: 1 })) })))
    expect(shops.map(({ item: _, ...u }) => u)).toEqual(table('Upgrade|From').map(([name, from, raises, cost, bonus, limit]) => ({ name, from: id(from!), raises, baseCost: amount(cost!), bonus: number(bonus!), limit: number(limit!), growth: 13, compounds: true })))
    expect(plans.map(({ item: _, ...d }) => d)).toEqual(table('Design|From').map(([name, from, needs, cost, raises]) => ({ name, from: id(from!), baseCost: amount(cost!), needs: needs!.split(', ').map(n => { const at = n.lastIndexOf(' '); return { item: PART[n.slice(at + 1)], count: amount(n.slice(0, at)) } }), effects: effects(raises!) })))
    expect(studies.map(({ feature: _, ...p }) => p)).toEqual(table('Project|From').map(([name, from, raises, bonus, cost, seconds, limit]) => ({ name, from: id(from!), raises, bonusBps: number(bonus!), baseCost: amount(cost!), seconds: number(seconds!), limit: number(limit!), costPower: 2 })))
    const arrive = table('Companion|Arrives'), strong = table('Companion|Raises, at'), ROMAN = ['I', 'II', 'III', 'IV', 'V']
    expect(rules.kinds).toEqual(strong.map(([name, raises], i) => { const step = arrive[i]![1]!, at = step.lastIndexOf(' '); expect(arrive[i]![0]).toBe(name); return { item: name!.toLowerCase(), name, from: `${id(step.slice(0, at))}.${ROMAN.indexOf(step.slice(at + 1)) + 1}`, effects: effects(raises!) } }))
    expect([rules.every, rules.levelBps]).toEqual(section.match(/`every` is ([\d,]+) lessons and `levelBps` is ([\d,]+)/)!.slice(1).map(number))
    const joined = table('Pair|Result|Raises')
    expect(rules.pairs.flatMap(p => p.results.map((r, i) => [i ? '' : p.companions.map(c => kind(c).name).join(' and '), r.name, r.effects]))).toEqual(joined.map(([a, b, c]) => [a, b, effects(c!)]))
    expect(section).toContain('a result costs 6'); expect(rules.pairs.flatMap(p => p.results.map(r => r.cost))).toEqual(Array(8).fill(6))
    const minds = awake.breakthroughs.at(-1)!, told = section.match(/Joined minds raises companions by ([\d,]+) and production by ([\d,]+)/)!
    expect(minds).toEqual({ item: 'joinedMinds', name: 'Joined minds', from: 'firstChoice', effects: [{ raises: 'companions', bonus: number(told[1]!) }, { raises: 'production', bonus: number(told[2]!) }] })
    expect(awake.challenges.at(-1)).toEqual({ item: 'firstChoice', name: 'The First Choice', from: 'autonomousFactory', operations: amount(section.match(/The First Choice needs (.+?) Operations/)![1]!), taskBps: 50 })
    // What is left is networks.2.
    const rest = structuredClone(awake); delete rest.companions
    rest.stages.splice(-6); rest.breakthroughs.pop(); rest.challenges.pop(); rest.upgrades = rest.upgrades.filter(u => !shops.some(x => x.item === u.item)); rest.designs = rest.designs.filter(u => !plans.some(x => x.item === u.item)); rest.research = rest.research.filter(u => !studies.some(x => x.feature === u.feature))
    expect(rest.tasks.kinds.splice(-4)).toEqual([['translation', 'Translation', 'short', 'artificialIntelligence'], ['robotWalk', 'Robot walk', 'medium', 'autonomousFactory'], ['climate', 'Climate', 'long', 'planetaryNetwork'], ['harmony', 'Harmony', 'medium']].map(([item, name, length, from]) => ({ item, name, length, pays: 'cycles', insights: 1, ...(from ? { from } : { by: 'chorus' }) })))
    expect(rest.tasks.lengths.map(l => l.lessons)).toEqual([2, 5, 10]); for (const l of rest.tasks.lengths) delete l.lessons
    expect(rest.milestones.splice(-5)).toEqual([36, 41, 46, 51, 56].map(n => `1${'0'.repeat(n)}`)); for (const p of rest.parts) { expect(p.limit).toBe(`1${'0'.repeat(120)}`); p.limit = old.parts[0]!.limit }
    expect(rest).toEqual({ ...old, catalogId: 'awakening.1', ruleVersion: 7, stateVersion: 7, minimumBuild: awake.minimumBuild })
    expect(awake.research.at(-1)!.feature).toBe('distributed'); expect(rungs).toHaveLength(place(LAST))
  })
})
void parse

// The engine keeps the catalog of the last quote, because a screen asks more than a hundred about one machine.
// @spec ECO-CON-016, ECO-CON-017
test.skipIf(beyondOracle)('an answer never depends on what was asked before', () => {
  const state = at(LAST, { cycles: '9'.repeat(170), insights: 900 }), call = (action: object, more: object = {}) => canonical({ catalog: awake, state, action, ...more }), base = call({ kind: 'buy', item: 'core', levels: '1' }), warm = createEngine()
  const next = { ...awake, startCycles: '101' }, six = F.fixed
  const calls = [base, call({ kind: 'buy', item: 'memory', levels: '7' }), call({ kind: 'startTask', item: 'weather' }), call({ kind: 'overclock' }), call({ kind: 'buy', item: 'core', levels: '1' }, { state: { ...state, cycles: '5' } }),
    // Another catalog, one that is broken and one of older rules.
    call({ kind: 'overclock' }, { catalog: next }), call({ kind: 'overclock' }, { catalog: { ...awake, milestones: ['0'] } }), call({ kind: 'overclock' }, { catalog: six }), call({ kind: 'overclock' }, { catalog: six, state: F.at('server') }),
    // Not canonical, not whole, or with something else in it.
    ' ' + base, base + ' ', base.replace('"state":{', '"state": {'), base.replace('{"action":{', '{"action":{ '), base.slice(0, -1), base.replace(/}$/, ',"x":1}'), base.replace('"levels":"1"', '"levels":"01"'), base.replace('"item":"core"', '"item":",\\"catalog\\":"'), base.replace('"item":"core"', '"item":"core","item":"core"'),
    call({ kind: 'overclock' }, { state: undefined }), call({ kind: 'overclock' }, { state: { ...state, stateVersion: 6 } }), call({ kind: 'overclock' }, { state: foundation }), call({ kind: 'overclock' }, { state: { ...state, extra: 1 } }), call({ kind: 'dance' }), call({ kind: 'choosePair', item: 'hotStart' })]
  const fresh = calls.map(c => text(createEngine().quote(bytes(c)))); expect(new Set(fresh).size).toBeGreaterThan(8)
  for (const [i, c] of calls.entries()) for (const first of [base, calls[i ? i - 1 : 0]!, c]) { warm.quote(bytes(first)); expect(text(warm.quote(bytes(c))), `call ${i}: ${c.slice(0, 80)}`).toBe(fresh[i]) }
})
