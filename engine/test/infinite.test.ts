import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { URL, fileURLToPath } from 'node:url'
import { describe, expect, test } from 'vitest'
import type { NetworksCatalog, NetworksState } from '../src/index'
import * as A from './awakening-support'
import * as D from './designs-support'
import * as E from './expansion-support'
import * as F from './fixed-support'
import { FIRST, LAST, after, ask, at, attempt, edited, ending, heart, laws, lines, none, normal, owned, pick, place, play, present, rules, rung, rungs, sky, still, vast, whole } from './infinite-support'
import type { Pair } from './infinite-support'
import * as K from './skills-support'
import * as M from './machines-support'
import * as N from './networks-support'
import { act, boost, done, gone, knows, learn, own, planOn, start, take, wait } from './networks-support'
import { referenceEngine } from './reference'
import { beyondOracle, bytes, canonical, engine, foundation, machine, parse, text } from './support'

const file = (path: string) => fileURLToPath(new URL(`../../${path}`, import.meta.url))
const fault = (cause: string) => ({ result: 'fault', cause }), refused = (reason: string, index = 0) => ({ result: 'reject', index, reason }), big = BigInt
/** How many times as much, to a billionth. */
const times = (is: bigint | string, was: bigint | string) => Number(big(is) * 1_000_000_000n / big(was)) / 1e9
/** Answers with such amounts pause early, and the host asks for the rest. */
const entire = (events: Parameters<typeof play>[0], o: N.Options) => { const input = N.inputOf(events, { catalog: vast, ...o }); let r = parse<any>(engine.evaluate(bytes(input))); const effects = [...r.effects]; while (r.result === 'yield') { r = parse<any>(engine.evaluate(bytes({ ...input, continuation: r.continuation }))); effects.push(...r.effects) } expect(r.result).toBe('complete'); return { ...r, effects } as ReturnType<typeof play> }
const of = (r: ReturnType<typeof play>, k: string) => r.effects.filter(e => e.kind === k), law = (item: string) => rules.laws.find(l => l.item === item)!, raising = (raises: string) => rules.laws.find(l => l.raises === raises)!.item
const [L1, L2, L3, L4, L5, L6] = laws as [string, string, string, string, string, string], UE = 'universeEngine.1', next = (s: NetworksState, c = vast) => present(s, c).universes!.next
/** A list under which nothing begins by itself while a test looks at something else. */
const CALM = edited(c => { c.universes!.places = [LAST] })
/** What a machine has with so many marks and hearts. */
const gifted = (item: string, marks: number, hearts = 0) => { const l = law(item); return (1 + l.bonus * marks / 10_000) * (l.heart / 10_000) ** hearts }

describe('rule version 9', () => {
  // @spec ECO-VER-046
  test('universes belong to rule 9 and to nothing else', () => {
    const wrong = (edit: (c: NetworksCatalog) => void) => expect(attempt([wait(1)], { catalog: edited(edit) })).toEqual(fault('malformed'))
    wrong(c => { delete c.universes }); wrong(c => { delete c.milestonesEvery }); wrong(c => { c.milestonesEvery = 0 }); wrong(c => { c.universes!.laws.pop() }); wrong(c => { c.universes!.laws[1]!.item = L1 }); wrong(c => { c.universes!.laws[1]!.raises = c.universes!.laws[0]!.raises })
    wrong(c => { c.universes!.shares.pop() }); wrong(c => { c.universes!.places = [] }); wrong(c => { c.universes!.places[0] = 'adder.9' }); wrong(c => { c.universes!.first.length = 14 }); wrong(c => { c.universes!.stars = [] }); wrong(c => { c.universes!.gains.later = 0 }); wrong(c => { c.universes!.laws[4]!.from = 'nowhere.1' })
    const past = (edit: (c: NetworksCatalog) => void) => expect(E.attempt([wait(1)], { catalog: E.edited(edit) })).toEqual(fault('malformed'))
    past(c => { c.universes = structuredClone(rules) }); past(c => { c.milestonesEvery = 5 })
    const bad = (universes: object | undefined) => expect(attempt([wait(1)], { state: JSON.parse(JSON.stringify({ ...at(LAST), universes })) })).toEqual(fault('invalidState')), star = (lit: string[][], more = {}) => ({ ...none(), begun: 3, done: 3, stars: [{ star: 1, begun: 3, lit, ...more }] })
    bad(undefined); bad(star([[L1, L2], [L1, L2]])); bad(star([[L2, L1]])); bad(star([[L1, 'gone']])); bad(star(lines)); bad(star([[L1, L2]], { begun: 0 })); bad({ ...none(), laws: [{ item: 'gone', marks: 1, hearts: 0 }] }); bad({ ...none(), laws: owned({ [L1]: [1, 1] }) }); bad({ ...none(), next: [L2, L1] })
    bad({ ...sky([[L1, L2]]), running: [ending(1, [L1, L3])], begun: 0 }); bad({ ...sky([[L1, L2]]), running: [{ ...ending(1, [L1, L3]), done: '1000' }] }); bad({ ...sky([[L1, L2]]), running: [ending(1, [L1, L3], 4)] })
    expect(E.attempt([wait(1)], { state: { ...E.at('interstellarNetwork.5'), universes: none() } })).toEqual(fault('invalidState'))
  })
  // @spec ECO-VER-048
  test.skipIf(beyondOracle)('the engine still returns the published bytes of expansion.1', () => {
    const published = readFileSync(file('engine/corpus/expansion-1.json'), 'utf8')
    expect(createHash('sha256').update(published).digest('hex')).toBe('983ef63cd2a2012f3e2e8aa05c630c693def5eecf5311e6d45e3a4a05dae1f1b')
    for (const c of JSON.parse(published) as { name: string; call: 'evaluate' | 'quote'; input: string; output: string }[]) expect(text(engine[c.call](bytes(c.input))), c.name).toBe(c.output)
  })
  // @spec ECO-VER-049
  test('a save cannot go back, and a quote never moves an older one', () => {
    for (const catalog of [foundation, M.machines, D.designs, K.skills, N.networks, F.fixed, A.awake, E.wide]) expect(attempt([wait(1)], { state: at(FIRST), catalog: catalog as never })).toEqual(fault('versionMismatch'))
    expect(ask(at(FIRST), { kind: 'overclock' })).toMatchObject({ allowed: true })
    for (const old of [machine(), M.at('register'), D.at('register'), K.at('register'), N.at('register'), F.at('register'), A.at('planetaryComputer.5'), E.at('interstellarNetwork.5')]) expect(ask(old as never, { kind: 'overclock' })).toEqual(fault('versionMismatch'))
  })
  // @spec ECO-VER-050
  test('a new machine starts as under expansion.1, without universes', () => {
    expect(after([])).toEqual({ ...E.after([]), stateVersion: 9, universes: none() })
  })
  // @spec ECO-NUM-003, ECO-NUM-009
  test('an amount can have 4,096 digits, and a machine that gets there stops growing', () => {
    const s = at(LAST, { rebuild: false }), nines = (n: number) => '9'.repeat(n), all = { cores: `1${'0'.repeat(1290)}`, memory: '1', supplies: '1', links: `1${'0'.repeat(1290)}` }
    const full = after([wait(5)], { state: { ...s, ...all, cycles: nines(4096), operations: nines(4096) }, catalog: CALM }); expect([full.cycles, full.operations]).toEqual([nines(4096), nines(4096)])
    // Speed and rates stop as well, and nothing refuses to count.
    const fast = entire([wait(3), start('weather'), wait(9000)], { state: { ...s, ...all, speed: nines(4096), universes: sky([], { begun: 1, stars: [{ star: 1, begun: 1, lit: [] }], running: [ending(1, [L1, L2])] }) }, catalog: CALM })
    expect(fast.state.speed).toBe(nines(4096)); expect(present(fast.state, CALM).rates.operationsMilli).toBe(nines(4096)); expect(fast.state.cycles).toBe(nines(4096)); expect(of(fast, 'universeFinished').length).toBeGreaterThan(0)
    expect(attempt([wait(1)], { state: { ...s, cycles: nines(4097) } })).toEqual(fault('malformed')); expect(E.attempt([wait(1)], { state: { ...E.at('interstellarNetwork.5'), cycles: nines(1025) } })).toEqual(fault('malformed'))
  })
  // @spec ECO-NUM-004, ECO-NUM-010
  test('lab time stays at the largest number, and the machine goes on', () => {
    const most = Number.MAX_SAFE_INTEGER, job = (pay: string, labSeconds: number) => ({ running: [{ item: 'search', startId: 'x', seconds: 3600, size: '3600000000', done: '3600000000', pay }], finished: [], labSeconds, auto: false })
    const s = (pay: string, labSeconds: number) => still(LAST, { tasks: job(pay, labSeconds) }), paid = (r: ReturnType<typeof play>) => of(r, 'taskFinished')[0]!.labSeconds
    // One more second than fits, then a job that alone pays more than fits.
    const just = play([wait(1)], { state: s('5000', most - 5) }); expect([paid(just), just.state.tasks.labSeconds]).toEqual([5, most])
    const over = play([wait(1)], { state: s('5000', most - 4) }); expect([paid(over), over.state.tasks.labSeconds]).toEqual([5, most])
    const huge = play([wait(1)], { state: s('9'.repeat(40), 7) }); expect([paid(huge), huge.state.tasks.labSeconds]).toEqual([most, most])
    // Overclock with Pulse, and the same machine a day later.
    const pulse = play([boost(), wait(86_400)], { state: still(LAST, { companions: A.mates(['pulse', 0]), tasks: { ...job('5000', most), running: [] } }) }); expect(of(pulse, 'boostStarted')[0]!.labSeconds).toBeGreaterThan(0); expect(pulse.state.tasks.labSeconds).toBe(most)
    // The separate calculator agrees.
    for (const state of [s('5000', most - 5), s('5000', most - 4), s('9'.repeat(40), 7)]) { const input = bytes(N.inputOf([wait(1)], { catalog: vast, state })); expect({ ...parse<any>(referenceEngine.evaluate(input)), incomeIntervals: 1 }).toEqual({ ...parse<any>(engine.evaluate(input)), incomeIntervals: 1 }) }
    // Under rule 8 a number that is too large is still refused.
    expect(E.attempt([wait(1)], { state: E.at('interstellarNetwork.5', { tasks: job('5000', most - 4) }) })).toEqual(fault('numericLimit'))
  })
  // @spec ECO-VER-052
  test('parts go on doubling at regular numbers after the last listed one', () => {
    const last = vast.milestones.at(-1)!.length - 1, every = vast.milestonesEvery!, made = (cores: string) => normal(still(LAST, { cores })), ten = (n: number) => `1${'0'.repeat(n)}`, twin = vast.tree.flatMap(b => b.places.flat())
    for (const zeros of [last, last + every, last + 2 * every, last + 100 * every]) expect(times(made(ten(zeros)), made(String(big(ten(zeros)) - 1n)))).toBeCloseTo(2, 6)
    expect(times(made(ten(last + every - 1)), made(String(big(ten(last + every - 1)) - 1n)))).toBeCloseTo(1, 6); expect(twin.length).toBeGreaterThan(0)
  })
})

describe('beginning a universe', () => {
  // @spec ECO-UNI-001, ECO-UNI-002, ECO-UNI-004
  test('the first one waits for the player, and every other one begins by itself', () => {
    const s = still(FIRST); expect(after([wait(500), gone(5000)], { state: s }).universes).toEqual(none())
    const r = play([pick([L3, L1], 1), wait(3)], { state: s }); expect(of(r, 'universeStarted')).toEqual([expect.objectContaining({ tick: 1, laws: [L1, L3], level: 1 })])
    expect(r.state.universes).toEqual({ ...none(), begun: 1, stars: [{ star: 1, begun: 1, lit: [] }], running: [{ number: 1, star: 1, laws: [L1, L3], size: String(whole(rules.first[0]!) * 1000n), done: String(normal(s) * 2n) }] })
    const two = play([wait(4)], { state: { ...s, universes: sky([], { begun: 1, stars: [{ star: 1, begun: 1, lit: [] }], running: [ending(1, [L1, L3])] }) } })
    expect(of(two, 'universeFinished').map(e => e.tick)).toEqual([1]); expect(of(two, 'universeStarted')).toEqual([expect.objectContaining({ tick: 1, level: 2 })])
    // A later choice replaces an earlier one until the universe begins.
    expect(of(play([pick([L1, L3], 1), pick([L1, L2], 1), wait(1)], { state: s }), 'universeStarted')).toMatchObject([{ laws: [L1, L2] }])
  })
  // @spec ECO-UNI-004
  test('none begins in a season, or once the machine rests', () => {
    const chosen = still(FIRST, { universes: { ...none(), next: [L1, L2] } }); expect(after([wait(50)], { state: chosen, mode: 'season' }).universes!.begun).toBe(0)
    expect(after([gone(9)], { state: { ...chosen, away: { used: 0, allowance: 1 } } }).universes!.begun).toBe(0); expect(after([gone(9)], { state: chosen }).universes!.begun).toBe(1)
  })
  // @spec ECO-UNI-003
  test('a closed place, a closed law, another number and a lit line are refused', () => {
    const s = still(FIRST), no = (state: NetworksState, laws: Pair, number: number, reason: string) => { expect(attempt([pick(laws, number)], { state })).toEqual(refused(reason)); expect(ask(state, { kind: 'chooseUniverse', laws, number })).toEqual({ allowed: false, reason }) }
    no(still('interstellarNetwork.5'), [L1, L2], 1, 'locked'); no(s, [L1, L4], 1, 'locked'); no(s, [L1, L2], 2, 'locked'); no(s, [L1, L2], 0, 'locked')
    const lit = still(FIRST, { universes: sky([[L1, L2]]) }); no(lit, [L2, L1], 2, 'maxLevel'); no({ ...lit, universes: { ...lit.universes!, begun: 2, stars: [{ star: 1, begun: 2, lit: [[L1, L2]] }], running: [ending(2, [L1, L3])] } }, [L1, L3], 3, 'maxLevel')
    expect(ask(lit, { kind: 'chooseUniverse', laws: [L3, L1], number: 2 })).toMatchObject({ allowed: true, universes: { next: { laws: [L1, L3], number: 2, star: 1 } } })
    for (const wrong of [[L1, L1], [L1], [L1, L2, L3], [L1, 'nothing']]) expect(attempt([pick(wrong as Pair, 1)], { state: s })).toEqual(fault('malformed'))
  })
  // @spec ECO-UNI-005, ECO-UNI-006
  test('without a choice it takes the line that comes closest to finishing a law', () => {
    const s = (lit: Pair[], more = {}) => still(UE, { universes: sky(lit, more) }); expect(next(s([]))!.laws).toEqual([L1, L2]); expect(next(s([[L3, L5]]))!.laws).toEqual([L1, L3]); expect(next(s([[L4, L6], [L4, L5], [L1, L4]]))!.laws).toEqual([L2, L4])
    expect(next(s([[L2, L3], [L2, L4]]))!.laws).toEqual([L1, L2]); expect(next(s([[L1, L2]], { next: [L5, L6] }))!.laws).toEqual([L5, L6]); expect(next(s([[L5, L6]], { next: [L5, L6] }))!.laws).toEqual([L1, L5])
    // From the second star on the last heart goes first.
    const later = (lit: Pair[]) => s([], { begun: 15 + lit.length, done: 15 + lit.length, full: 1, heart: L6, laws: owned({ [L6]: [10, 1] }), stars: lit.length ? [{ star: 2, begun: lit.length, lit }] : [] })
    expect(next(later([]))).toMatchObject({ laws: [L1, L6], star: 2 }); expect(next(later([[L1, L6], [L2, L3], [L3, L4]]))!.laws).toEqual([L2, L6]); expect(next(later(lines.filter(l => l.includes(L6))))!.laws).toEqual([L1, L2])
    // A choice is for one universe only.
    expect(after([wait(1)], { state: s([[L5, L6]], { next: [L5, L6] }) }).universes).not.toHaveProperty('next')
  })
  // @spec ECO-UNI-004, ECO-UNI-005
  test('two places take the choice and the next proposal on the same second', () => {
    const r = play([pick([L4, L6], 2), wait(1)], { state: still(UE, { universes: sky([[L1, L2]]) }) }); expect(of(r, 'universeStarted').map(e => [e.tick, e.laws, e.level])).toEqual([[1, [L4, L6], 2], [1, [L1, L3], 3]]); expect(present(r.state).universes!.places).toBe(2)
  })
  // @spec ECO-UNI-007
  test('the next star begins while the last lines of this one still run, but never around a closed law', () => {
    const lit = lines.slice(0, 14), last = still(UE, { universes: sky(lit, { begun: 15, stars: [{ star: 1, begun: 15, lit }], running: [{ ...ending(15, lines[14]!), size: '9'.repeat(400) }] }) })
    const r = after([wait(1)], { state: last }).universes!; expect(r.running.map(u => [u.number, u.star])).toEqual([[15, 1], [16, 2]]); expect(r.stars.map(s => [s.star, s.begun])).toEqual([[1, 15], [2, 1]])
    expect(next(still(FIRST, { universes: sky([[L1, L2], [L1, L3], [L2, L3]]) }))).toMatchObject({ star: 1 })
  })
  // @spec ECO-UNI-008
  test('while laws are closed lit lines repeat in turn and give the factor alone', () => {
    const three: Pair[] = [[L2, L3], [L1, L2], [L1, L3]], state = still(FIRST, { universes: sky(three, { laws: owned({ [L1]: [2], [L2]: [2], [L3]: [2] }) }) }), small = edited(c => { c.universes!.first.fill([1, 0]) })
    const r = play([wait(5)], { state, catalog: small }); expect(of(r, 'universeStarted').slice(0, 4).map(e => e.laws)).toEqual([three[0], three[1], three[2], three[0]]); expect(r.state.universes!.laws).toEqual(state.universes!.laws); expect(r.state.universes!.stars[0]!.lit).toEqual(three)
    expect(big(r.state.speed)).toBe(big(state.speed) * big(rules.gains.first) ** big(r.state.universes!.done - 3)); expect(of(r, 'universeFinished')[0]).toMatchObject({ level: 3 })
  })
  // @spec ECO-UNI-009, ECO-UNI-010
  test('the amount follows from the star and the place in the order alone', () => {
    const lit = lines.slice(0, 4); expect(next(still(UE, { universes: sky(lit) }))!.size).toBe(String(whole(rules.first[4]!) * 1000n)); expect(next(still(UE, { universes: sky(lit, { begun: 9, stars: [{ star: 1, begun: 9, lit }] }) }))!.size).toBe(String(whole(rules.first[9]!) * 1000n))
    const over = still(UE, { universes: sky(lit, { begun: 99, stars: [{ star: 1, begun: rules.first.length, lit }] }) }); expect(next(over)).toBeUndefined(); expect(after([wait(5)], { state: over }).universes!.running).toEqual([])
    const star = (n: number, begun: number) => next(still(LAST, { universes: { ...none(), begun: 15 * (n - 1) + begun, done: 15 * (n - 1) + begun, full: n - 1, stars: begun ? [{ star: n, begun, lit: lines.slice(0, begun) }] : [] } }))!.size, up = (a: bigint) => String((a + 9_999n) / 10_000n * 1000n)
    const listed = rules.stars.length; for (const [n, begun] of [[2, 0], [2, 7], [listed + 1, 14]] as const) expect(star(n, begun)).toBe(up(whole(rules.stars[n - 2]!) * big(rules.shares[begun]!)))
    expect(star(listed + 4, 3)).toBe(up(whole(rules.stars.at(-1)!) * whole(rules.after) ** 3n * big(rules.shares[3]!)))
  })
})

describe('ending a universe', () => {
  const run = (lit: Pair[], laws: Pair, more = {}, star = 1) => still(LAST, { universes: { ...sky(lit), begun: 15 * (star - 1) + lit.length + 1, done: 15 * (star - 1) + lit.length, full: star - 1, stars: [{ star, begun: lit.length + 1, lit }], running: [ending(15 * (star - 1) + lit.length + 1, laws, star)], ...more } })
  // @spec ECO-UNI-011
  test('it counts normal production, twice with Overclock, and as much while away', () => {
    const s = still(LAST, { universes: sky([], { begun: 1, stars: [{ star: 1, begun: 1, lit: [] }], running: [{ ...ending(1, [L1, L2]), size: '9'.repeat(60), done: '5' }], laws: owned({ [raising('away')]: [50], [raising('boosted')]: [50] }) }) }), made = (events: Parameters<typeof after>[0], o = {}) => big(after(events, { state: s, ...o }).universes!.running[0]!.done) - 5n, one = normal(s)
    expect(made([wait(7)])).toBe(7n * one); expect(made([gone(7)])).toBe(7n * one); expect(made([boost(), wait(7)])).toBe(7n * one * big(vast.tasks.overclock)); expect(made([wait(7)], { mode: 'season' })).toBe(0n)
  })
  // @spec ECO-UNI-012, ECO-UNI-013
  test('it multiplies the machine on its second and gives a mark to each of its laws', () => {
    const s = run([[L1, L2]], [L2, L6], { laws: owned({ [L1]: [1], [L2]: [1] }) }), r = play([wait(1)], { state: s }); expect(of(r, 'universeFinished')).toEqual([expect.objectContaining({ tick: 1, laws: [L2, L6], level: 2, sourceId: 'universe.2' })])
    expect(big(r.state.speed)).toBe(big(s.speed) * big(rules.gains.first)); expect(r.state.universes).toMatchObject({ done: 2, laws: owned({ [L1]: [1], [L2]: [2], [L6]: [1] }), stars: [{ lit: [[L1, L2], [L2, L6]] }] })
    expect(big(after([wait(1)], { state: run([[L1, L2]], [L2, L6], {}, 2) }).speed)).toBe(big(s.speed) * big(rules.gains.later))
  })
  // @spec ECO-UNI-014
  test('the fifth line of a law gives it five marks more', () => {
    const lit = lines.filter(l => l.includes(L3)), r = play([wait(1)], { state: run(lit.slice(0, 4), lit[4]!, { laws: owned({ [L3]: [4] }) }) }), other = lit[4]!.find(l => l !== L3)!
    expect(r.state.universes!.laws).toEqual(owned({ [L3]: [10], [other]: [1] })); expect(of(r, 'lawFilled')).toEqual([expect.objectContaining({ targetId: L3, sourceId: 'star.1' })])
  })
  // @spec ECO-UNI-015, ECO-UNI-007
  test('the fifteenth fills the star, and nothing waits for the player', () => {
    const s = { ...run(lines.slice(0, 14), lines[14]!), rebuild: false, exchange: false, leaderChange: false }, r = play([wait(1)], { state: s }), u = r.state.universes!
    expect(big(r.state.speed)).toBe(big(s.speed) * big(rules.gains.first * rules.gains.full)); expect(r.state).toMatchObject({ rebuild: true, exchange: true, leaderChange: true }); expect(u).toMatchObject({ full: 1, done: 15, begun: 17 })
    expect(u.running.map(w => w.star)).toEqual([2, 2]); expect(u.stars).toEqual([{ star: 2, begun: 2, lit: [] }]); expect(of(r, 'starFilled')).toEqual([expect.objectContaining({ level: 1, targetId: 'star' })]); expect(r.effects.map(e => e.kind).filter(k => /^(uni|law|star)/.test(k))).toEqual(['universeFinished', 'lawFilled', 'lawFilled', 'starFilled', 'universeStarted', 'universeStarted'])
  })
  // @spec ECO-UNI-021
  test('on one second jobs pay, outposts climb, universes end, and then the stage comes', () => {
    const base = at('universeEngine.5', { operations: String(big(rung('digitalSingularity.1').operations) - 1n), cores: '9'.repeat(90), outposts: [E.post('orbit', 'dynamo', 9, E.rules.climbs[9]! - 401)] }), job = { item: 'weather', startId: 'r', seconds: 1, size: '1', done: '0', pay: '1000', push: 400, companion: 'dynamo' }
    const r = play([wait(1)], { state: { ...base, tasks: { ...base.tasks, running: [job] }, universes: sky([], { begun: 2, stars: [{ star: 1, begun: 2, lit: [] }], running: [ending(1, [L1, L2]), ending(2, [L3, L4])] }) } })
    const order = r.effects.filter(e => ['taskFinished', 'outpostStage', 'universeFinished', 'unlock', 'universeStarted'].includes(e.kind)).map(e => e.kind); expect(order).toEqual(['taskFinished', 'outpostStage', 'universeFinished', 'universeFinished', 'unlock', 'universeStarted', 'universeStarted'])
  })
  // @spec ECO-UNI-022
  test('any number of pieces reaches the same universes on the same ticks', () => {
    const small = edited(c => { c.universes!.first = c.universes!.first.map((_, i) => [3 + i, 52]); c.universes!.stars = [[2, 58]] }), s = at(LAST, { cores: '9'.repeat(20), memory: '1', supplies: '1', links: '1', universes: { ...none(), next: [L2, L5] } }), all = play([gone(40_000)], { state: s, catalog: small })
    let state = s, effects: object[] = []; const told = (r: ReturnType<typeof play>) => r.effects.filter(e => /^(uni|law|star)/.test(e.kind)).map(({ ordinal: _, ...e }) => e)
    for (const part of [1, 11, 700, 1, 9000, 30_287]) { const r = play([gone(part)], { state, catalog: small }); state = r.state; effects = effects.concat(told(r)) }
    expect(state).toEqual(all.state); expect(effects).toEqual(told(all)); expect(all.state.universes!.done).toBeGreaterThan(3)
  })
})

describe('gifts and hearts', () => {
  const s = still(LAST, { cores: '1000000', links: '1000000' }), having = (item: string, marks: number, hearts = 0): NetworksState => ({ ...s, universes: { ...none(), full: hearts, laws: owned({ [item]: [marks, hearts] }) } })
  // @spec ECO-UNI-017, ECO-UNI-018
  test('each law multiplies its own thing', () => {
    const rate = (x: NetworksState, away = false) => { const { rates: r } = away ? present(x).away : present(x); return [big(r.operationsMilli), big(r.cyclesMilli)] as const }
    const [ops, cycles] = rate(s), [opsAway, cyclesAway] = rate(s, true), growth = (item: string, away = false) => { const [a, b] = rate(having(item, 9, 2), away); return [times(a, away ? opsAway : ops), times(b, away ? cyclesAway : cycles)] }
    for (const [raises, o, c, oa, ca] of [['production', 1, 1, 1, 1], ['operations', 1, 0, 1, 0], ['cycles', 0, 1, 0, 1], ['away', 0, 0, 1, 1], ['boosted', 0, 0, 0, 0], ['partPrices', 0, 0, 0, 0]] as const) {
      const item = raising(raises), more = gifted(item, 9, 2), want = (n: number) => n ? more : 1, [a, b] = growth(item), [x, y] = growth(item, true); for (const [is, was] of [[a, o], [b, c], [x, oa], [y, ca]] as const) expect(is! / want(was), item).toBeCloseTo(1, 5)
    }
    const cheap = raising('partPrices'), price = (x: NetworksState) => N.buying(x, 'core', 50, vast).price; expect(times(price(s), price(having(cheap, 9, 2))) / gifted(cheap, 9, 2)).toBeCloseTo(1, 6)
  })
  // @spec ECO-UNI-018, ECO-UNI-019
  test('the one for Overclock acts while it runs, also in the pay of jobs, and leaves its strength alone', () => {
    const item = raising('boosted'), burning = { boost: { startId: 'b', endTick: 50, cyclesBps: 20_000, opsBps: 30_000 }, cooldownUntil: 900 }, run = (x: NetworksState) => big(present({ ...x, ...burning }).rates.operationsMilli)
    expect(times(run(having(item, 4)), run(s)) / gifted(item, 4)).toBeCloseTo(1, 6); expect(present(having(item, 4)).overclock).toEqual(present(s).overclock); expect(normal(having(item, 4))).toBe(normal(s))
    const pay = (x: NetworksState) => big(N.job({ ...x, skills: knows('autoclock') }, 'weather', vast).pay), { cyclesBps, seconds } = present(s).overclock, every = N.skillOf('autoclock', vast).effects[0]!.bonus, share = Math.min(seconds, every) / every, worth = (more: number) => 1 + (cyclesBps / 10_000 * more - 1) * share
    expect(times(pay(having(item, 4)), pay(s))).toBeCloseTo(worth(gifted(item, 4)) / worth(1), 5)
  })
  // @spec ECO-UNI-016
  test('each full star allows one heart, any law any number of times', () => {
    const state = { ...s, universes: { ...none(), full: 3 } }, r = play([heart(L2), heart(L2, 5), heart(L5)], { state }); expect(r.state.universes).toMatchObject({ heart: L5, laws: owned({ [L2]: [0, 2], [L5]: [0, 1] }) }); expect(of(r, 'heartChosen').map(e => e.targetId)).toEqual([L2, L2, L5])
    expect(attempt([heart(L1)], { state: r.state })).toEqual(refused('locked')); expect(ask(r.state, { kind: 'chooseHeart', item: L1 })).toEqual({ allowed: false, reason: 'locked' }); expect(attempt([heart('nothing')], { state })).toEqual(fault('malformed'))
    const q = ask(state, { kind: 'chooseHeart', item: raising('production') }); if (!('present' in q)) throw new Error('no offer'); expect(times(q.rates.operationsMilli, q.present.rates.operationsMilli)).toBeCloseTo(law(raising('production')).heart / 10_000, 5)
  })
  // @spec ECO-UNI-020
  test('each full star allows one more Breakthrough of those that were offered', () => {
    const chosen = vast.breakthroughs.slice(0, 3).map(b => ({ item: b.item, bonuses: b.effects.map(e => e.bonus) })), state = (full: number) => still(LAST, { breakthroughs: chosen, challengesDone: vast.challenges.slice(0, 3).map(c => c.item), universes: { ...none(), full } }), [fourth, fifth] = vast.breakthroughs.slice(3)
    expect(attempt([N.choose(fourth!.item)], { state: state(0) })).toEqual(refused('locked')); expect(after([N.choose(fourth!.item)], { state: state(1) }).breakthroughs).toHaveLength(4); expect(attempt([N.choose(fourth!.item), N.choose(fifth!.item)], { state: state(1) })).toEqual(refused('locked', 1))
    expect(after([N.choose(fourth!.item), N.choose(fifth!.item)], { state: state(2) }).breakthroughs).toHaveLength(5); expect(attempt([N.choose(vast.breakthroughs.at(-1)!.item)], { state: state(9) })).toEqual(refused('locked'))
  })
  // @spec ECO-UNI-023
  test('a quote says what runs, what comes, and what each law gives', () => {
    const state = still(UE, { universes: { ...sky([[L1, L2]]), begun: 2, stars: [{ star: 1, begun: 2, lit: [[L1, L2]] }], laws: owned({ [L1]: [1], [L2]: [1] }), running: [{ number: 2, star: 1, laws: [L1, L3], size: String(normal(still(UE)) * 100n), done: '7' }] } }), u = present(state).universes!
    expect(u.places).toBe(2); expect(u.gifts).toEqual(laws.map((item, i) => ({ item, factor: String(1_000_000 + (i < 2 ? law(item).bonus * 100 : 0)) }))); expect(u.next).toEqual({ number: 3, star: 1, laws: [L1, L4], size: String(whole(rules.first[2]!) * 1000n) }); expect(u.running).toEqual([{ ...state.universes!.running[0], seconds: 100 }])
    expect(present({ ...state, universes: { ...none(), full: 900, laws: owned({ [L1]: [0, 900] }) } }).universes!.gifts[0]!.factor.length).toBeGreaterThan(20)
    // What it says is true when nobody touches the machine.
    const left = present({ ...state, universes: { ...state.universes!, begun: 2 } }).universes!.running[0]!.seconds!, r = play([wait(left)], { state, catalog: edited(c => { c.universes!.places.pop() }) }); expect(of(r, 'universeFinished').map(e => e.tick)).toEqual([left])
  })
  // @spec ECO-UNI-024
  test('another list changes gifts at once, and neither a running amount nor the speed', () => {
    const state = still(LAST, { universes: { ...sky([[L1, L4]]), full: 1, begun: 2, stars: [{ star: 1, begun: 2, lit: [[L1, L4]] }], laws: owned({ [raising('production')]: [10, 1] }), running: [{ number: 2, star: 1, laws: [L1, L3], size: '9'.repeat(70), done: '7' }] } })
    const list = edited(c => { c.catalogId = 'infinite.2'; c.universes!.first.fill([1, 3]); c.universes!.gains = { first: 99, later: 99, full: 99 }; for (const l of c.universes!.laws) { l.bonus *= 2; l.heart *= 2 } }), one = after([wait(1)], { state, catalog: list })
    expect(one.speed).toBe(state.speed); expect(one.universes!.running[0]!.size).toBe('9'.repeat(70)); const l = law(raising('production')); expect(times(normal(state, list), normal(state))).toBeCloseTo((1 + l.bonus * 20 / 10_000) / (1 + l.bonus * 10 / 10_000) * 2, 5)
  })
})

describe('moving a save to rule 9', () => {
  // @spec ECO-MOVE-050
  test('one of expansion.1 keeps everything, begins nothing and reaches what it has earned', () => {
    const s = E.at('interstellarNetwork.4', { cores: '123', cycles: '89', upgrades: [own('clock', 3)], research: [done('parallelism', 2)], outposts: [E.post('orbit', 'dynamo', 22, 77), E.post('sun', 'echo', 4)], spareSeconds: 9, leaderChange: true }), json = JSON.parse(JSON.stringify(s)) as NetworksState
    const { goal: _, ...kept } = E.after([], { state: json }); expect(play([], { state: json })).toMatchObject({ effects: [], state: { ...kept, stateVersion: 9, universes: none() } })
    const far = play([], { state: { ...json, operations: rung('realitySimulator.1').operations } }).state, passed = vast.stages.slice(24, 27); expect(far).toMatchObject({ cores: '123', cycles: '89', steps: place('realitySimulator.1'), outposts: s.outposts, universes: none() })
    expect(big(far.speed)).toBe(big(s.speed) * passed.reduce((n, x) => n * big(x.speed), 1n)); expect(far.insights).toBe(s.insights + rungs.slice(place('interstellarNetwork.4'), place('realitySimulator.1')).reduce((n, x) => n + x.insights, 0))
    // Parts beyond a new number double at once.
    const many = { ...json, cores: `1${'0'.repeat(82)}` }; expect(times(normal(after([], { state: many })), E.normal(many))).toBeCloseTo(2, 6)
  })
  // @spec ECO-MOVE-051
  test('an older one goes through outposts in the same evaluation', () => {
    for (const [i, s] of [A.at('planetaryComputer.5', { cores: '900' }), F.at('neuralNetwork', { cores: '900' }), N.at('quantumComputer', { cores: '900', links: '600' }), K.at('server'), D.at('computer'), M.at('processor'), machine({ operations: '900000' })].entries()) {
      expect(attempt([], { state: s as never }), String(i)).toMatchObject({ result: 'complete' }); const there = after([], { state: s as never }), way = E.after([], { state: s as never }); expect(there).toEqual({ ...way, stateVersion: 9, universes: none(), goal: there.goal, unlocks: way.unlocks.map(u => ({ ...u, catalogId: u.catalogId === 'expansion.1' ? 'infinite.1' : u.catalogId })) })
    }
  })
  // @spec ECO-MOVE-052
  test('decisions of expansion.1 keep their form and their price', () => {
    const s = E.at('interstellarNetwork.5', { cycles: `9${'0'.repeat(240)}`, tasks: { ...N.idle }, skills: knows('labs') }), buy = (item: string) => { const q = E.ask(s, { kind: 'buy', item, levels: '5' }); if (!('price' in q) || !q.price) throw new Error('no offer'); return q.price }
    const events = [take('core', 5, buy('core')), learn('lanes'), A.train('weather', 'echo'), A.join('hotStart'), E.open('orbit', 'echo'), E.lead('orbit', 'void', 3), boost(3), planOn(['parallelism'], '99'), act({ kind: 'wait' }, 500)], state = { ...s, leaderChange: true }, old = E.play(events, { state }), now = play(events, { state })
    expect(now.state).toEqual({ ...old.state, stateVersion: 9, universes: none(), goal: now.state.goal }); expect(now.state.goal.feature).toBe('galacticIntelligence'); expect(now.effects).toEqual(old.effects)
  })
})

// A day alone at the end of the first year, with everything that starts by itself.
// @spec ECO-PERF-011
test.skipIf(beyondOracle)('twenty-four hours alone are evaluated within 200 milliseconds', () => {
  const n = `9${'0'.repeat(330)}`, s = at(LAST, { cycles: `9${'0'.repeat(990)}`, operations: `9${'0'.repeat(1000)}`, cores: n, memory: n, supplies: n, links: n, upgrades: [own('cooler', 24)], skills: knows(...N.networks.tree.flatMap(b => b.places.map(p => p.at(-1)!.item))), orders: { parts: true, upgrades: true, designs: true, reserveBps: 0 },
    outposts: E.rules.places.map((p, i) => E.post(p.item, E.everybody[i]!, 60 + 5 * i)), universes: { ...none(), full: 50, begun: 750, done: 750, laws: owned(Object.fromEntries(laws.map((l, i) => [l, [500, i < 2 ? 9 : 8]]))) } })
  const took = Array.from({ length: 5 }, () => { const t = performance.now(); const r = entire([gone(86_400)], { state: { ...s, tasks: { ...s.tasks, auto: true } } }); return { ms: performance.now() - t, r } }); expect(Math.min(...took.map(t => t.ms))).toBeLessThan(200)
})
