import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { URL, fileURLToPath } from 'node:url'
import { describe, expect, test } from 'vitest'
import type { NetworksCatalog, NetworksState } from '../src/index'
import * as A from './awakening-support'
import * as D from './designs-support'
import { after, ask, at, attempt, edited, everybody, lead, normal, open, place, play, post, present, rules, rung, rungs, wide } from './expansion-support'
import * as F from './fixed-support'
import * as K from './skills-support'
import * as M from './machines-support'
import * as N from './networks-support'
import { act, boost, done, gone, knows, learn, lengthOf, own, planOn, take, wait } from './networks-support'
import { beyondOracle, bytes, canonical, engine, foundation, machine, parse, text } from './support'

const file = (path: string) => fileURLToPath(new URL(`../../${path}`, import.meta.url))
const fault = (cause: string) => ({ result: 'fault', cause }), refused = (reason: string, index = 0) => ({ result: 'reject', index, reason }), before = (step: string) => String(BigInt(rung(step).operations) - 1n)
/** How many times as much, to a billionth. */
const times = (is: bigint | string, was: bigint | string) => Number(BigInt(is) * 1_000_000_000n / BigInt(was)) / 1e9
const LAST = 'interstellarNetwork.5', FIRST = 'orbitalComputer.1', { climbs, layer } = rules, SHARE = 1 + rules.places[0]!.bonus / 10_000
const of = (r: ReturnType<typeof play>, k: string) => r.effects.filter(e => e.kind === k)
/** One second before a job with a push ends. */
const ending = (push: number, companion?: string, startId = 'r') => ({ item: 'weather', startId, seconds: 1, size: '1', done: '0', pay: '1000', push, ...(companion ? { companion } : {}) })
const busy = (s: NetworksState, ...running: object[]) => ({ ...s, tasks: { ...s.tasks, running: [...s.tasks.running, ...running] } }) as NetworksState
const grown = (s: NetworksState) => s.outposts!.map(o => [o.item, o.climbed, o.worked])
const sum = (all: readonly number[]) => all.reduce((a, b) => a + b, 0)
/** A machine whose Operations never reach another step while a test looks. */
const still = (step: string, changes: Partial<NetworksState> = {}) => at(step, { cores: '1', memory: '1', supplies: '1', links: '1', ...changes })
/** A list under which Void comes later than anybody here is. */
const LATE = edited(c => { c.companions!.kinds.at(-1)!.from = LAST })
/** A list whose steps pay nothing, because a machine always has at least what its steps paid. */
const POOR = edited(c => { for (const s of c.stages) { s.insights = 0; for (const x of s.steps) x.insights = 0 } })

describe('rule version 8', () => {
  // @spec ECO-VER-038
  test('outposts and leaders belong to rule 8 and to nothing else', () => {
    const wrong = (edit: (c: NetworksCatalog) => void) => expect(attempt([wait(1)], { catalog: edited(edit) })).toEqual(fault('malformed'))
    wrong(c => { delete c.outposts }); wrong(c => { delete c.companions!.kinds[3]!.leads }); wrong(c => { c.companions!.kinds[3]!.leads = [] }); wrong(c => { c.outposts!.places[1]!.from = 'adder.9' })
    wrong(c => { c.outposts!.layer.pop() }); wrong(c => { c.outposts!.climbs[2] = 0 }); wrong(c => { c.outposts!.layersFrom = 'nowhere' }); wrong(c => { c.companions!.kinds[0]!.leads![0]!.grows = { with: 'coolers', every: 1 } })
    const past = (edit: (c: NetworksCatalog) => void) => expect(A.attempt([wait(1)], { catalog: A.edited(edit) })).toEqual(fault('malformed'))
    past(c => { c.outposts = structuredClone(rules) }); past(c => { c.companions!.kinds[0]!.leads = [{ raises: 'production', bonus: 5 }] })
    const bad = (changes: object) => expect(attempt([wait(1)], { state: JSON.parse(JSON.stringify({ ...at(LAST), ...changes })) })).toEqual(fault('invalidState'))
    bad({ outposts: [{ ...post('orbit', 'echo'), item: 'mars' }] }); bad({ outposts: [post('orbit', 'nobody')] }); bad({ outposts: [post('orbit', 'echo'), post('moon', 'echo')] }); bad({ outposts: [post('orbit', 'echo'), post('orbit', 'void')] })
    bad({ outposts: undefined }); bad({ spareSeconds: undefined }); bad({ leaderChange: undefined })
    expect(A.attempt([wait(1)], { state: { ...A.at('planetaryComputer.5'), outposts: [] } })).toEqual(fault('invalidState'))
  })
  // @spec ECO-VER-040
  test.skipIf(beyondOracle)('the engine still returns the published bytes of awakening.1', () => {
    const published = readFileSync(file('engine/corpus/awakening-1.json'), 'utf8')
    expect(createHash('sha256').update(published).digest('hex')).toBe('a4d0debc7b9b6a9850517c42bb3e2535dd774e9b99b4b574303b915870ea2f10')
    for (const c of JSON.parse(published) as { name: string; call: 'evaluate' | 'quote'; input: string; output: string }[]) expect(text(engine[c.call](bytes(c.input))), c.name).toBe(c.output)
  })
  // @spec ECO-VER-041
  test('a save cannot go back, and a quote never moves an older one', () => {
    for (const catalog of [foundation, M.machines, D.designs, K.skills, N.networks, F.fixed, A.awake]) expect(attempt([wait(1)], { state: at(FIRST), catalog: catalog as never })).toEqual(fault('versionMismatch'))
    expect(ask(at(FIRST), { kind: 'overclock' })).toMatchObject({ allowed: true })
    for (const old of [machine(), M.at('register'), D.at('register'), K.at('register'), N.at('register'), F.at('register'), A.at('planetaryComputer.5')]) expect(ask(old as never, { kind: 'overclock' })).toEqual(fault('versionMismatch'))
  })
  // @spec ECO-VER-042
  test('a new machine starts as under awakening.1, without outposts', () => {
    expect(after([])).toEqual({ ...A.after([]), stateVersion: 8, outposts: [], spareSeconds: 0, leaderChange: false })
  })
  // @spec ECO-NUM-003
  test('an amount can have 1,024 digits, and not one more', () => {
    const s = at(LAST), big = (n: number) => '9'.repeat(n)
    expect(after([wait(1)], { state: { ...s, cycles: big(1023) } }).cycles.length).toBeLessThanOrEqual(1024)
    expect(attempt([wait(1)], { state: { ...s, cycles: big(1024) } })).toEqual(fault('numericLimit')); expect(attempt([wait(1)], { state: { ...s, cycles: big(1025) } })).toEqual(fault('malformed'))
    expect(A.attempt([wait(1)], { state: { ...A.at('planetaryComputer.5'), cycles: big(257) } })).toEqual(fault('malformed'))
  })
  // @spec ECO-VER-044
  test('an answer pauses the sooner the longer its amounts are, and stays below a megabyte', () => {
    // Every outpost climbs on every second.
    const c = edited(c => { c.outposts!.climbs.fill(1); c.outposts!.layer.fill(1) }), all = ['dynamo', 'frost', 'hunch', 'quirk', 'echo'].map((who, i) => post(rules.places[i]!.item, who))
    for (const digits of [30, 250, 900]) {
      const r = attempt([wait(900)], { catalog: c, state: still(LAST, { cycles: '9'.repeat(digits), outposts: all }) }), most = Math.min(1500, Math.floor(900_000 / (400 + 4 * Math.max(digits, after([wait(250)], { catalog: c, state: still(LAST, { outposts: all }) }).cycles.length))))
      if (r.result !== 'yield') throw new Error(`${digits} digits: ${r.result}`)
      expect(r.effects.length).toBeGreaterThanOrEqual(most - 10); expect(r.effects.length).toBeLessThan(most + 10); expect(canonical(r).length).toBeLessThan(1_048_576)
    }
  })
})

describe('opening an outpost', () => {
  // @spec ECO-POST-001
  test('it holds Insights and starts at Transistor with its leader', () => {
    const s = still('lunarGrid.1'), r = play([open('orbit', 'echo'), open('moon', 'void')], { state: s })
    expect(r.state.outposts).toEqual([post('orbit', 'echo'), post('moon', 'void')]); expect(r.state.insights).toBe(s.insights)
    expect(of(r, 'outpostOpened')).toMatchObject([{ targetId: 'orbit', companion: 'echo', tick: 0 }, { targetId: 'moon', companion: 'void' }])
    // They stand in the order of the catalog, whichever was first.
    expect(after([open('moon', 'void'), open('orbit', 'echo')], { state: s }).outposts!.map(o => o.item)).toEqual(['orbit', 'moon'])
  })
  // @spec ECO-POST-002, ECO-POST-003, ECO-POST-004
  test('a closed place, a leader who is away, one that is open and a wrong price are refused', () => {
    const s = still(FIRST), no = (events: Parameters<typeof attempt>[0], state: NetworksState, reason: string) => { expect(attempt(events, { state })).toEqual(refused(reason, events.length - 1)); const a = events.at(-1)!.action; if (events.length === 1 && a.kind === 'openOutpost' && a.quotedInsights === 6) expect(ask(state, { kind: 'openOutpost', item: a.item, companion: a.companion })).toMatchObject({ allowed: false, reason }) }
    no([open('moon', 'echo')], s, 'locked'); expect(attempt([open('orbit', 'void')], { state: { ...s, companions: s.companions!.slice(0, -1) }, catalog: LATE })).toEqual(refused('locked'))
    no([open('moon', 'echo')], still('lunarGrid.1', { outposts: [post('orbit', 'echo')] }), 'locked'); no([open('orbit', 'void')], { ...s, outposts: [post('orbit', 'echo')] }, 'maxLevel')
    no([open('orbit', 'echo', 5)], s, 'priceChanged'); expect(attempt([open('orbit', 'echo')], { state: { ...s, insights: 5 }, catalog: POOR })).toEqual(refused('insufficientInsights')); expect(ask({ ...s, insights: 5 }, { kind: 'openOutpost', item: 'orbit', companion: 'echo' }, POOR)).toMatchObject({ allowed: false, reason: 'insufficientInsights' })
    expect(ask(s, { kind: 'openOutpost', item: 'orbit', companion: 'echo' })).toMatchObject({ allowed: true })
    // The first step of its stage opens a place.
    expect(attempt([open('orbit', 'echo')], { state: still('planetaryComputer.5') })).toEqual(refused('locked')); expect(after([wait(1), open('orbit', 'echo')], { state: still('planetaryComputer.5', { operations: before(FIRST) }) }).outposts).toHaveLength(1)
  })
  // @spec ECO-POST-018
  test('what outposts hold can be spent neither on skills nor by a rebuild', () => {
    const cost = N.skillOf('lanes', wide).cost, s = still('lunarGrid.1', { insights: 12 + cost, outposts: [post('orbit', 'echo'), post('moon', 'void')] })
    expect(after([learn('lanes')], { state: s, catalog: POOR }).skills).toHaveLength(1)
    expect(attempt([learn('lanes')], { state: { ...s, insights: s.insights - 1 }, catalog: POOR })).toEqual(refused('insufficientInsights'))
    expect(attempt([N.rebuild(['lanes'])], { state: { ...s, insights: s.insights - 1, rebuild: true }, catalog: POOR })).toEqual(refused('insufficientInsights')); expect(after([N.rebuild(['lanes'])], { state: { ...s, rebuild: true }, catalog: POOR }).skills).toHaveLength(1)
  })
})

describe('growing', () => {
  // @spec ECO-POST-005, ECO-POST-006
  test('every credited second counts, away too, and each climb is told on its second', () => {
    const s = still('orbitalComputer.2', { outposts: [post('orbit', 'dynamo')] }), first = climbs[0]!, two = first + climbs[1]!
    expect(grown(after([wait(first - 1)], { state: s }))).toEqual([['orbit', 0, first - 1]]); expect(grown(after([wait(first)], { state: s }))).toEqual([['orbit', 1, 0]])
    const r = play([wait(two + 3)], { state: s }); expect(grown(r.state)).toEqual([['orbit', 2, 3]]); expect(of(r, 'outpostStage')).toMatchObject([{ targetId: 'orbit', level: 2, tick: first }, { targetId: 'orbit', level: 3, tick: two }])
    expect(after([gone(sum(climbs.slice(0, 9)) + 5)], { state: s }).outposts).toMatchObject([{ climbed: 9, worked: 5 }])
    // More than one climb at once follows on the next seconds.
    const rich = play([wait(3)], { state: { ...s, outposts: [post('orbit', 'dynamo', 0, sum(climbs.slice(0, 2)))] } }); expect(of(rich, 'outpostStage').map(e => e.tick)).toEqual([1, 2]); expect(grown(rich.state)).toEqual([['orbit', 2, 3]])
    // Nothing grows once the machine rests.
    expect(after([gone(300_000)], { state: s }).outposts).toEqual(after([gone(200_000)], { state: s }).outposts)
  })
  // @spec ECO-POST-005
  test('Overclock counts twice from Dyson Swarm on', () => {
    const run = (step: string) => grown(after([boost(), wait(5)], { state: still(step, { outposts: [post('orbit', 'dynamo', 12)] }) }))[0]![2]
    expect(run('lunarGrid.5')).toBe(5); expect(run('dysonSwarm.1')).toBe(5 * wide.tasks.overclock)
  })
  // @spec ECO-POST-007, ECO-POST-008, ECO-POST-014
  test('a finished outpost rests until Matrioshka Brain brings layers, and what was left goes to another', () => {
    const last = climbs.length, near = post('orbit', 'dynamo', last - 1, climbs.at(-1)! + 40), alone = still('dysonSwarm.2', { outposts: [near] })
    const kept = after([wait(9)], { state: alone }); expect(grown(kept)).toEqual([['orbit', last, 0]]); expect(kept.spareSeconds).toBe(41)
    expect(grown(after([wait(2)], { state: { ...kept, outposts: [...kept.outposts!, post('moon', 'void', 9)] } }))).toEqual([['orbit', last, 0], ['moon', 9, 43]])
    // The one with the fewest climbs takes them, the first on equal numbers.
    expect(grown(after([wait(1)], { state: { ...kept, outposts: [post('orbit', 'dynamo', 9), post('moon', 'void', 8), post('sun', 'echo', 8)] } }))).toEqual([['orbit', 9, 1], ['moon', 8, 42], ['sun', 8, 1]])
    // From the stage of layers on it goes on without an end, and each layer takes the same seconds.
    const s = still('matrioshkaBrain.1', { outposts: [post('orbit', 'dynamo', last)] }), all = sum(layer); expect(layer).toHaveLength(last + 1)
    expect(grown(after([wait(layer[0]! + 7)], { state: s }))).toEqual([['orbit', last + 1, 7]])
    for (const turn of [0, 1, 7]) expect(ask({ ...s, cooldownUntil: 0, outposts: [post('orbit', 'dynamo', last + turn * layer.length + 3)] }, { kind: 'overclock' })).toMatchObject({ present: { outposts: [{ seconds: layer[3] }] } })
    expect(all).toBeGreaterThan(0)
  })
  // @spec ECO-POST-009
  test('each stage of the first layer multiplies, and later ones add', () => {
    const s = still(LAST), bare = normal(s), factor = (climbed: number, state = s) => times(normal({ ...state, outposts: [post('orbit', 'pulse', climbed)] }), bare), full = SHARE ** 20
    expect(factor(0)).toBeCloseTo(SHARE, 5); expect(factor(6)).toBeCloseTo(SHARE ** 7, 4); expect(factor(19)).toBeCloseTo(full, 3); expect(factor(29)).toBeCloseTo(full * (1 + 10 * (SHARE - 1)), 3)
    expect(times(normal({ ...s, outposts: [post('orbit', 'pulse', 3), post('moon', 'chorus', 5)] }), bare)).toBeCloseTo(SHARE ** 10, 3)
    const light = wide.breakthroughs.find(b => b.item === 'lightBridges')!, more = Math.floor(rules.places[0]!.bonus * (10_000 + light.effects[0]!.bonus) / 10_000) / 10_000
    expect(factor(6, { ...s, challengesDone: [...s.challengesDone, 'longCall'], breakthroughs: [...s.breakthroughs, { item: light.item, bonuses: light.effects.map(e => e.bonus) }] })).toBeCloseTo((1 + more) ** 7, 4)
    // The second on which it climbs still counts without the new stage.
    const eve = { ...s, cores: '1000000', memory: '1000000', supplies: '1000000', links: '1000000', outposts: [post('orbit', 'pulse', 0, climbs[0]! - 1)] }, one = after([wait(1)], { state: eve }), two = after([wait(1)], { state: one }), paid = (a: NetworksState, b: NetworksState) => BigInt(b.operations) - BigInt(a.operations)
    expect(one.outposts![0]!.climbed).toBe(1); expect(times(paid(one, two), paid(eve, one))).toBeCloseTo(SHARE, 4)
  })
  // @spec ECO-POST-020
  test('any number of pieces reaches the same climbs on the same ticks', () => {
    const s = busy(still('matrioshkaBrain.1', { outposts: [post('orbit', 'dynamo', 18, 215_000), post('moon', 'void', 5), post('sun', 'echo')], spareSeconds: 9 }), ending(700, 'echo')), whole = play([gone(40_000)], { state: s })
    let state = s, effects: object[] = []
    for (const part of [1, 11, 700, 1, 9000, 30_287]) { const r = play([gone(part)], { state }); state = r.state; effects = effects.concat(of(r, 'outpostStage').map(e => ({ targetId: e.targetId, level: e.level, tick: e.tick }))) }
    expect(state).toEqual(whole.state); expect(effects).toEqual(of(whole, 'outpostStage').map(e => ({ targetId: e.targetId, level: e.level, tick: e.tick })))
  })
  // @spec ECO-POST-025
  test('a stronger list raises what an open outpost has, a weaker one takes nothing', () => {
    const s = still(FIRST, { outposts: [post('orbit', 'dynamo', 3)] }), change = (bonus: number, cost: number) => after([wait(1)], { state: s, catalog: edited(c => { c.catalogId = 'expansion.2'; Object.assign(c.outposts!.places[0]!, { bonus, cost }) }) }).outposts![0]!
    expect(change(1500, 4)).toMatchObject({ bonus: 1500, cost: 4 }); expect(change(900, 6)).toMatchObject({ bonus: 1200, cost: 6 })
  })
})

describe('leading', () => {
  // @spec ECO-POST-010, ECO-POST-011
  test('a leader raises its own thing for each stage, beside what it does at home', () => {
    const s = still(LAST), bare = normal(s), stages = 7
    for (const who of ['dynamo', 'frost', 'quirk', 'void']) { const e = wide.companions!.kinds.find(k => k.item === who)!.leads![0]!; expect(times(normal({ ...s, outposts: [post('orbit', who, stages - 1)] }), bare), who).toBeCloseTo(SHARE ** stages * (1 + e.bonus * stages / 10_000), 3) }
    // Lessons and Joined minds make it no stronger.
    const lead = (state: NetworksState) => present({ ...state, outposts: [post('orbit', 'dynamo', stages - 1)] }).outposts![0]!.points; expect(lead(s)).toEqual([wide.companions!.kinds[0]!.leads![0]!.bonus * stages])
    expect(lead({ ...s, companions: s.companions!.map(k => ({ ...k, lessons: 900 })), breakthroughs: [...s.breakthroughs, { item: 'joinedMinds', bonuses: [4500, 7600] }] })).toEqual(lead(s))
    expect(present({ ...s, outposts: [post('orbit', 'dynamo', 4)] }).companions).toEqual(present(s).companions)
    const jobs = (outposts: NetworksState['outposts']) => BigInt(N.job({ ...s, outposts }, 'weather', wide).pay), echo = wide.companions!.kinds.find(k => k.item === 'echo')!.leads![0]!
    // Echo also changes how much the machine makes, which the size and the pay of a job follow.
    expect(times(jobs([post('orbit', 'echo', stages - 1)]), jobs([post('orbit', 'pulse', stages - 1)]))).toBeCloseTo(1 + echo.bonus * stages / 10_000, 2)
  })
  // @spec ECO-POST-015, ECO-POST-016, ECO-POST-017
  test('each stage makes one change free, and two leaders trade places', () => {
    const s = still('lunarGrid.2', { leaderChange: true, outposts: [post('orbit', 'dynamo', 8, 77), post('moon', 'void', 3, 5)] })
    const one = play([lead('orbit', 'echo')], { state: s }); expect(one.state.outposts).toEqual([post('orbit', 'echo', 8, 77), post('moon', 'void', 3, 5)]); expect(one.state.leaderChange).toBe(false); expect(of(one, 'leaderChanged')).toMatchObject([{ targetId: 'orbit', companion: 'echo' }])
    expect(after([lead('orbit', 'void')], { state: s }).outposts).toEqual([post('orbit', 'void', 8, 77), post('moon', 'dynamo', 3, 5)])
    const no = (event: ReturnType<typeof lead>, changes: Partial<NetworksState>, reason: string) => expect(attempt([event], { state: { ...s, ...changes } })).toEqual(refused(reason))
    no(lead('orbit', 'echo'), { leaderChange: false }, 'locked'); no(lead('sun', 'echo'), {}, 'locked'); expect(attempt([lead('orbit', 'void')], { state: { ...s, companions: s.companions!.slice(0, -1), outposts: s.outposts!.slice(0, 1) }, catalog: LATE })).toEqual(refused('locked')); no(lead('orbit', 'dynamo'), {}, 'maxLevel')
    expect(ask(s, { kind: 'leadOutpost', item: 'orbit', companion: 'echo' })).toMatchObject({ allowed: true }); expect(ask({ ...s, leaderChange: false }, { kind: 'leadOutpost', item: 'orbit', companion: 'echo' })).toMatchObject({ allowed: false, reason: 'locked' })
    // A step brings none, a stage one, and never two.
    const reach = (step: string, leaderChange: boolean) => after([wait(1)], { state: still(rungs[place(step) - 2]!.id, { operations: before(step), leaderChange }) }).leaderChange
    expect([reach('lunarGrid.2', false), reach('dysonSwarm.1', false), reach('dysonSwarm.1', true)]).toEqual([false, true, true])
  })
})

describe('pushes', () => {
  // @spec ECO-POST-012
  test('a job keeps a part of the time that it takes at most', () => {
    const s = still(LAST, { outposts: [post('orbit', 'dynamo', 9)] }), started = (state: NetworksState, item: string) => after([N.start(item)], { state }).tasks.running.at(-1)!
    for (const item of ['weather', 'proteins', 'primes']) expect(started(s, item).push).toBe(Math.ceil(lengthOf(item, wide).seconds * rules.pushBps / 10_000))
    // Skills make jobs quicker, so they push for less.
    const quick = started({ ...s, skills: knows('priority') }, 'primes'); expect(quick.push).toBe(Math.ceil(Math.ceil(28_800 / 2) * rules.pushBps / 10_000)); expect(started({ ...s, outposts: [] }, 'weather')).not.toHaveProperty('push')
  })
  // @spec ECO-POST-013, ECO-POST-014
  test('it goes to the outpost of the companion, or to the one furthest behind, or waits', () => {
    const s = still('lunarGrid.2', { outposts: [post('orbit', 'dynamo', 9), post('moon', 'void', 8)] }), end = (companion: string | undefined, state = s) => play([wait(1)], { state: busy(state, ending(500, companion)) })
    expect(grown(end('dynamo').state)).toEqual([['orbit', 9, 501], ['moon', 8, 1]]); expect(grown(end('echo').state)).toEqual([['orbit', 9, 1], ['moon', 8, 501]]); expect(grown(end(undefined).state)).toEqual([['orbit', 9, 1], ['moon', 8, 501]])
    expect(of(end('dynamo'), 'taskFinished')).toMatchObject([{ outpost: 'orbit', push: 500 }])
    const over = [post('orbit', 'dynamo', climbs.length)], none = end('dynamo', { ...s, outposts: over }); expect(none.state).toMatchObject({ spareSeconds: 500, outposts: over }); expect(of(none, 'taskFinished')[0]).not.toHaveProperty('outpost')
    // A finished one passes the push of its leader on.
    expect(grown(end('dynamo', { ...s, outposts: [...over, post('moon', 'void', 8)] }).state)[1]).toEqual(['moon', 8, 501])
  })
  // @spec ECO-POST-019
  test('on one second jobs pay first, then outposts climb, then the stage comes', () => {
    const s = busy(at('lunarGrid.5', { cores: '9'.repeat(40), operations: before('dysonSwarm.1'), outposts: [post('orbit', 'dynamo', 9, climbs[9]! - 401)] }), ending(400, 'dynamo')), r = play([wait(1)], { state: s })
    const order = r.effects.map(e => e.kind).filter(k => ['taskFinished', 'outpostStage', 'milestone', 'stageReached', 'unlock'].includes(k)); expect(order.slice(0, 2)).toEqual(['taskFinished', 'outpostStage']); expect(r.state.steps).toBe(place('dysonSwarm.1')); expect(r.effects.findIndex(e => e.kind === 'outpostStage')).toBeLessThan(r.effects.findIndex(e => e.targetId === 'dysonSwarm'))
  })
  // @spec ECO-POST-024
  test('an outpost acts at once on what runs', () => {
    // Pulse makes an Overclock give lab time and Hunch raises Cycles; the job keeps the size and the pay it has.
    const s = still(LAST, { boost: { startId: 'b', endTick: 50, cyclesBps: 30_000, opsBps: 30_000 }, cooldownUntil: 900 }), run = after([N.start('primes')], { state: s }), more = after([open('orbit', 'hunch')], { state: run }), job = more.tasks.running.at(-1)!
    expect(job).toEqual(run.tasks.running.at(-1)); expect(more.boost).toEqual(run.boost)
    const [a, b] = [after([wait(10)], { state: run }), after([wait(5)], { state: more })]; expect(times(BigInt(b.tasks.running.at(-1)!.done) * 2n, BigInt(a.tasks.running.at(-1)!.done))).toBeCloseTo(SHARE, 2)
  })
})

describe('what a quote says', () => {
  // @spec ECO-POST-021, ECO-POST-022
  test('every open outpost with its factor, its leader and the longest wait', () => {
    const s = still('dysonSwarm.2', { outposts: [post('orbit', 'dynamo', climbs.length), post('moon', 'echo', 9, 100), post('sun', 'void', 2, 4)] }), all = present(s).outposts!
    expect(all.map(o => [o.item, o.climbed, o.seconds])).toEqual([['orbit', climbs.length, undefined], ['moon', 9, climbs[9]! - 100], ['sun', 2, climbs[2]! - 4]])
    expect(all[2]!.factor).toBe(Math.floor(SHARE ** 3 * 1e6 + 1e-3)); expect(all[1]!.points).toEqual([10 * wide.companions!.kinds.find(k => k.item === 'echo')!.leads![0]!.bonus])
    // Opening another one changes the second half of the answer only.
    const q = ask({ ...s, outposts: s.outposts!.slice(0, 2) }, { kind: 'openOutpost', item: 'sun', companion: 'void' }); if (!('present' in q)) throw new Error('no offer')
    expect(q.present.outposts).toHaveLength(2); expect(q.outposts!.at(-1)).toMatchObject({ item: 'sun', climbed: 0, seconds: climbs[0] }); expect(BigInt(q.rates.operationsMilli)).toBeGreaterThan(BigInt(q.present.rates.operationsMilli))
    // What it says is true when nobody touches the machine, and a running job counts.
    const pushed = busy(s, { ...ending(9000, 'echo'), seconds: 3600, size: String(normal(s) * 300n) }), told = present(pushed).outposts![1]!.seconds!; expect(told).toBeLessThan(climbs[9]! - 100)
    const r = play([wait(told)], { state: pushed }); expect(of(r, 'outpostStage').some(e => e.targetId === 'moon')).toBe(true)
  })
  // @spec ECO-POST-023
  test('a job on offer names the outpost that it pushes', () => {
    const s = still('lunarGrid.2', { outposts: [post('orbit', 'dynamo', 9), post('moon', 'void', 8)] }), to = (state: NetworksState, companion: string) => ask(state, { kind: 'startTask', item: 'weather', companion })
    expect(to(s, 'dynamo')).toMatchObject({ outpost: 'orbit' }); expect(to(s, 'echo')).toMatchObject({ outpost: 'moon' }); expect(to({ ...s, outposts: [post('orbit', 'dynamo', climbs.length)] }, 'dynamo')).not.toHaveProperty('outpost'); expect(to({ ...s, outposts: [] }, 'dynamo')).not.toHaveProperty('outpost')
  })
})

describe('moving a save to rule 8', () => {
  // @spec ECO-MOVE-047
  test('one of awakening.1 keeps everything, opens nothing and reaches what it has earned', () => {
    const s = busy(A.at('planetaryComputer.4', { cores: '123', cycles: '89', upgrades: [own('clock', 3)], research: [done('parallelism', 2)], companions: A.mates(...everybody.map((k, i) => [k, i] as [string, number])), pairs: [A.result('hotStart')], exchange: true }), { ...ending(1), push: undefined }), json = JSON.parse(JSON.stringify(s)) as NetworksState
    const { goal: _, ...kept } = A.after([], { state: json }); expect(play([], { state: json })).toMatchObject({ effects: [], state: { ...kept, stateVersion: 8, outposts: [], spareSeconds: 0, leaderChange: false } })
    const far = play([], { state: { ...json, operations: rung('dysonSwarm.1').operations } }); expect(far.state).toMatchObject({ cores: '123', cycles: '89', leaderChange: true, outposts: [], steps: place('dysonSwarm.1'), companions: s.companions, pairs: s.pairs })
    expect(BigInt(far.state.speed)).toBe(BigInt(s.speed) * 1000n); expect(far.state.insights).toBe(s.insights + 1 + 6 + 4 + 6 + 4 + 6); expect(after([open('sun', 'echo')], { state: far.state }).outposts).toHaveLength(1)
  })
  // @spec ECO-MOVE-048
  test('an older one goes through companions in the same evaluation', () => {
    for (const s of [F.at('neuralNetwork', { cores: '900' }), N.at('quantumComputer', { cores: '900', links: '600' }), K.at('server'), D.at('computer'), M.at('processor'), machine({ operations: '900000' })]) {
      const there = after([], { state: s as never }), way = A.after([], { state: s as never })
      expect(there).toEqual({ ...way, stateVersion: 8, outposts: [], spareSeconds: 0, leaderChange: there.leaderChange, goal: there.goal, unlocks: way.unlocks.map(u => ({ ...u, catalogId: u.catalogId === 'awakening.1' ? 'expansion.1' : u.catalogId })) })
    }
  })
  // @spec ECO-MOVE-049
  test('decisions of awakening.1 keep their form and their price', () => {
    const s = A.at('planetaryComputer.5', { cycles: `9${'0'.repeat(170)}`, tasks: { ...N.idle }, skills: knows('labs') }), buy = (item: string) => { const q = A.ask(s, { kind: 'buy', item, levels: '5' }); if (!('price' in q) || !q.price) throw new Error('no offer'); return q.price }
    const events = [take('core', 5, buy('core')), learn('lanes'), A.train('weather', 'echo'), A.join('hotStart'), boost(3), planOn(['parallelism'], '99'), wait(500)], old = A.play(events, { state: s }), now = play(events, { state: s })
    expect(now.state).toEqual({ ...old.state, stateVersion: 8, outposts: [], spareSeconds: 0, leaderChange: false, goal: now.state.goal }); expect(now.state.goal.feature).toBe('orbitalComputer'); expect(now.effects).toEqual(old.effects)
  })
})

describe('the published list', () => {
  const section = readFileSync(file('docs/intent/economy/economy-design.md'), 'utf8').split('## Expansion rules\n')[1]!.split('\n## ')[0]!
  const table = (first: string) => section.split('\n\n').map(t => t.split('\n').filter(l => l.startsWith('| ')).map(l => l.split('|').slice(1, -1).map(c => c.trim()))).filter(t => t[0]?.join('|').startsWith(first)).at(-1)!.slice(1)
  const amount = (t: string) => { const m = t.match(/^(?:([\d.]+) × )?10\^(\d+)$/); if (!m) return t.replaceAll(',', ''); const [whole = '1', part = ''] = (m[1] ?? '1').split('.'); return String(BigInt(whole + part) * 10n ** BigInt(Number(m[2]) - part.length)) }
  const id = (title: string) => title[0]!.toLowerCase() + title.slice(1).replace(/ (\w)/g, (_, c) => c.toUpperCase()), PART: Record<string, string> = { cores: 'core', memory: 'memory', supplies: 'supply', links: 'link' }, number = (t: string) => Number(amount(t))
  const effects = (t: string) => t.split(', ').map(e => { const [, raises, bonus] = e.match(/^(\w+) ([\d,]+)$/)!; return { raises, bonus: number(bonus!) } }), ROMAN = ['I', 'II', 'III', 'IV', 'V'], step = (t: string) => { const i = t.lastIndexOf(' '); return `${id(t.slice(0, i))}.${ROMAN.indexOf(t.slice(i + 1)) + 1}` }
  const spans = (t: string) => t.split(', ').map(x => { const [n, unit] = x.split(' '); return Number(n) * { s: 1, min: 60, h: 3600 }[unit!]! })
  const name = (x: object) => (x as { item?: string }).item ?? (x as { feature: string }).feature, fresh = <T extends object>(now: readonly T[], old: readonly T[]) => now.filter(x => !old.some(o => name(o) === name(x)))
  // @spec ECO-VER-039
  test('it is awakening.1 with the tables of the design, and nothing else', () => {
    expect(readFileSync(file('engine/catalogs/expansion.1.json'), 'utf8')).toBe(canonical(wide))
    const old = A.awake, stages = fresh(wide.stages, old.stages), shops = fresh(wide.upgrades, old.upgrades), plans = fresh(wide.designs, old.designs), studies = fresh(wide.research, old.research)
    expect(stages).toHaveLength(5)
    expect(stages).toEqual(table('Stage|Speed').map(([name, speed, first, ...more]) => ({ feature: id(name!), speed: number(speed!), prices: 1, operations: amount(first!), insights: 6, ...(name === 'Lunar Grid' ? { awaySeconds: 43_200 } : {}), steps: more.map(o => ({ operations: amount(o), insights: 1 })) })))
    expect(shops.map(({ item: _, ...u }) => u)).toEqual(table('Upgrade|From').map(([name, from, raises, cost, bonus, limit]) => ({ name, from: id(from!), raises, baseCost: amount(cost!), bonus: number(bonus!), limit: number(limit!), growth: 13, compounds: true })))
    expect(plans.map(({ item: _, ...d }) => d)).toEqual(table('Design|From').map(([name, from, needs, cost, raises]) => ({ name, from: id(from!), baseCost: amount(cost!), needs: needs!.split(', ').map(n => { const at = n.lastIndexOf(' '); return { item: PART[n.slice(at + 1)], count: amount(n.slice(0, at)) } }), effects: effects(raises!) })))
    expect(studies.map(({ feature: _, ...p }) => p)).toEqual(table('Project|From').map(([name, from, raises, bonus, cost, seconds, limit]) => ({ name, from: id(from!), raises, bonusBps: number(bonus!), baseCost: amount(cost!), seconds: number(seconds!), limit: number(limit!), costPower: 2 })))
    const told = section.match(/first layer take (.+?)\. Those of every later layer take (.+?)\. Later layers start with (.+?), and Overclock counts for outposts from (.+?) on\. A push is ([\d,]+) basis points/)!
    expect(rules).toEqual({ climbs: spans(told[1]!), layer: spans(told[2]!), layersFrom: id(told[3]!), overclockFrom: id(told[4]!), pushBps: number(told[5]!), places: table('Place|Opens').map(([name, from, cost, bonus]) => ({ item: id(name!), name, from: step(from!), cost: number(cost!), bonus: number(bonus!) })) })
    expect(wide.companions!.kinds.map(k => [k.name, k.leads])).toEqual(table('Companion|Raises as').map(([name, raises]) => [name, effects(raises!)]))
    // A place never costs more than the step that opens it pays.
    for (const p of rules.places) expect(rung(p.from).insights).toBeGreaterThanOrEqual(p.cost)
    const call = section.match(/The Long Call starts with (.+?), needs (.+?) Operations.+?Breakthrough (.+?), which raises outposts by ([\d,]+)/)!
    expect(wide.challenges.at(-1)).toEqual({ item: 'longCall', name: 'The Long Call', from: id(call[1]!), operations: amount(call[2]!), taskBps: 50 }); expect(wide.breakthroughs.at(-1)).toEqual({ item: 'lightBridges', name: call[3], from: 'longCall', effects: [{ raises: 'outposts', bonus: number(call[4]!) }] })
    // What is left is awakening.1.
    const rest = structuredClone(wide); delete rest.outposts; for (const k of rest.companions!.kinds) delete k.leads
    rest.stages.splice(-5); rest.breakthroughs.pop(); rest.challenges.pop(); rest.upgrades = rest.upgrades.filter(u => !shops.some(x => x.item === u.item)); rest.designs = rest.designs.filter(u => !plans.some(x => x.item === u.item)); rest.research = rest.research.filter(u => !studies.some(x => x.feature === u.feature))
    const more = fresh(rest.tasks.kinds, old.tasks.kinds); rest.tasks.kinds = rest.tasks.kinds.filter(k => !more.includes(k))
    expect(more).toEqual([['starMap', 'Star map', 'short', 'orbitalComputer'], ['asteroids', 'Asteroids', 'medium', 'lunarGrid'], ['exoplanets', 'Exoplanets', 'long', 'dysonSwarm']].map(([item, name, length, from]) => ({ item, name, length, pays: 'cycles', insights: 1, from })))
    expect(rest.milestones.splice(-4)).toEqual([61, 66, 71, 76].map(n => `1${'0'.repeat(n)}`))
    expect(rest).toEqual({ ...old, catalogId: 'expansion.1', ruleVersion: 8, stateVersion: 8, minimumBuild: wide.minimumBuild })
    expect(wide.research.at(-1)!.feature).toBe('distributed'); expect(rungs).toHaveLength(place(LAST)); expect(D).toBeDefined()
  })
})

// A day alone, with five outposts that climb, every order buying 100 levels, and jobs as short as they can be.
// @spec ECO-PERF-010
test.skipIf(beyondOracle)('twenty-four hours alone are evaluated within 200 milliseconds', () => {
  const c = edited(c => { for (const u of c.upgrades) { u.baseCost = '1'; u.growth = 11 } for (const l of c.tasks.lengths) l.seconds = 3600 }), n = '9'.repeat(80)
  const s = at(LAST, { cycles: '9'.repeat(270), cores: n, memory: n, supplies: n, links: n, upgrades: [own('cooler', 24)], skills: knows(...N.networks.tree.flatMap(b => b.places.map(p => p.at(-1)!.item))), breakthroughs: N.broke('errorFree'), companions: A.mates(...everybody.map(k => [k, 700] as [string, number])), orders: { parts: true, upgrades: true, designs: true, reserveBps: 0 }, outposts: rules.places.map((p, i) => post(p.item, everybody[i]!, 5 * i)) })
  const input = N.inputOf([gone(86_400)], { state: { ...s, tasks: { ...s.tasks, auto: true } }, catalog: c })
  // So much happens that an answer pauses, and the host asks for the rest.
  const whole = (input: object) => { let r = parse<any>(engine.evaluate(bytes(input))); const effects = [...r.effects]; while (r.result === 'yield') { r = parse<any>(engine.evaluate(bytes({ ...input, continuation: r.continuation }))); effects.push(...r.effects) } expect(r.result).toBe('complete'); return { ...r, effects } as ReturnType<typeof play> }
  const took = Array.from({ length: 7 }, () => { const t = performance.now(), r = whole(input); return { ms: performance.now() - t, r } }), { r } = took[0]!
  expect(new Set(r.effects.filter(e => e.sourceId.startsWith('auto.orders.')).map(e => e.sourceId)).size).toBe(24)
  expect(of(r, 'boostStarted').length).toBeGreaterThan(20); expect(of(r, 'outpostStage').length).toBeGreaterThan(10); expect(of(r, 'taskStarted').length).toBeGreaterThan(48)
  expect(Math.min(...took.map(t => t.ms))).toBeLessThan(200)
})
