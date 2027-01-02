import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { URL, fileURLToPath } from 'node:url'
import { describe, expect, test } from 'vitest'
import type { NetworksCatalog, NetworksState, Pass } from '../src/index'
import * as Y from './daily-support'
import { shipped } from './fixed-support'
import * as N from './networks-support'
import { boost, gone, wait } from './networks-support'
import { ALL_GOALS, DAY, LAST_LEVEL, WEEK, ask, at, attempt, collect, edited, fresh, list, play, rules, turning, worth } from './pass-support'
import { beyondOracle, bytes, canonical, engine, text } from './support'
import * as T from './tree-support'

const file = (path: string) => readFileSync(fileURLToPath(new URL(`../../${path}`, import.meta.url)), 'utf8')
const refused = { result: 'reject', index: 0, reason: 'locked' }, fault = (cause: string) => ({ result: 'fault', cause }), told = (r: { effects: { kind: string }[] }, ...wanted: string[]) => r.effects.filter(e => wanted.includes(e.kind))
const total = (s: NetworksState) => BigInt(s.cycles) * 1000n + BigInt(s.cyclesRemainder), strong = { cores: '900', memory: '900' }
/** The goals that are finished when this level is complete. */
const until = (level: number) => level <= 10 ? 2 * level : 20 + 3 * (level - 10)

describe('a season', () => {
  // @spec ECO-PASS-003
  test('the first one begins with Daily and lasts for the rest of the week and five more', () => {
    for (const [number, weeks] of [[1, 6], [5000, 6], [WEEK - 1, 6], [0, 5], [WEEK, 5]] as const) expect(play([Y.begin(number)], fresh('computer.1')).state.pass).toEqual({ number: 1, goals: 0, weeks, rewards: [], medals: [] })
  })
  // @spec ECO-PASS-003, ECO-PASS-010
  test.skipIf(beyondOracle)('the first one ends after five more weeks, and every later one lasts five', () => {
    const s = play([Y.begin(5000)], fresh('computer.1')).state, far = (weeks: number) => play([gone(5000), ...Array.from({ length: weeks }, () => gone(WEEK))], s)
    expect(far(4).state.pass).toMatchObject({ number: 1, weeks: 1 }); const over = far(5); expect(over.state.pass).toMatchObject({ number: 2, weeks: 5 }); expect(told(over, 'passEnded')).toMatchObject([{ tick: s.tick + 5000 + 5 * WEEK }])
    expect(told(far(15), 'passEnded').map(e => (e as unknown as { tick: number }).tick - s.tick)).toEqual([5, 10, 15].map(n => 5000 + n * WEEK))
  })
  // @spec ECO-PASS-004, ECO-PASS-005
  test('goals fill the levels: two for each of the first ten and three for each after', () => {
    for (const level of [1, 2, 9, 10, 11, 12, 30, 49]) {
      const before = play([boost()], at('neuralNetwork.3', { goals: until(level) - 2 })); expect(before.state.pass).toMatchObject({ goals: until(level) - 1, rewards: [] }); expect(told(before, 'passLevel')).toEqual([])
      const s = at('neuralNetwork.3', { goals: until(level) - 1 }, {}, strong), now = worth(s), r = play([boost()], s)
      expect(r.state.pass).toEqual({ ...s.pass, goals: until(level), rewards: [level % 5 ? { at: level, cycles: now.cycles } : { at: level, insights: now.insights }] })
      expect(told(r, 'goalFinished', 'passLevel')).toMatchObject([{ kind: 'goalFinished' }, { kind: 'passLevel', targetId: 'copper', level, sourceId: `daily.${s.tick}` }])
    }
    const s = at('neuralNetwork.3', {}, {}, strong); expect(worth(s)).toEqual({ cycles: String(BigInt(N.present(s, list).away.rates.cyclesMilli) * 3600n), insights: T.rung('neuralNetwork.3').insights })
  })
  // @spec ECO-PASS-004
  test('a prize of the same goal is ready before the level', () => {
    const r = play([boost()], at('neuralNetwork.3', { goals: 19 }, { done: 19 })); expect(r.state.daily).toMatchObject({ done: 20, prizes: [{ at: 20 }] }); expect(r.state.pass!.rewards).toMatchObject([{ at: 10 }])
  })
  // @spec ECO-PASS-005
  test('a reward keeps its amount whatever happens later', () => {
    const s = play([boost()], at('neuralNetwork.3', { goals: 1 }, {}, strong)).state, later = { ...s, cores: '90000' }; expect(play([wait(50)], later).state.pass!.rewards).toEqual(s.pass!.rewards); expect(BigInt(worth(later).cycles)).toBeGreaterThan(BigInt(s.pass!.rewards[0]!.cycles!))
  })
  // @spec ECO-PASS-006
  test('the last level gives its medal at once and only once', () => {
    const s = at('neuralNetwork.3', { goals: ALL_GOALS - 1, number: 3, medals: [1] }), r = play([boost()], s)
    expect(r.state.pass).toEqual({ ...s.pass, goals: ALL_GOALS, medals: [1, 3] }); expect(told(r, 'passLevel')).toMatchObject([{ targetId: 'jade', level: LAST_LEVEL }])
    expect(play([boost()], at('neuralNetwork.3', { goals: ALL_GOALS, medals: [1] })).state.pass!.medals).toEqual([1])
  })
  // @spec ECO-PASS-007
  test('after the last level every third goal brings another hour of Cycles', () => {
    for (let n = 1; n <= 30; n++) {
      const s = at('neuralNetwork.3', { goals: ALL_GOALS + n - 1, medals: [1] }, {}, strong), r = play([boost()], s)
      expect(r.state.pass!.rewards).toEqual(n % 3 ? [] : [{ at: LAST_LEVEL + n / 3, cycles: worth(s).cycles }]); expect(told(r, 'passLevel')).toEqual([])
    }
  })
  // @spec ECO-PASS-011
  test('every season has its material and the thirteenth is copper again', () => {
    const names = Array.from({ length: 14 }, (_, i) => (told(play([boost()], at('computer.1', { number: i + 1, goals: 1 })), 'passLevel')[0] as unknown as { targetId: string }).targetId)
    expect(names).toEqual(['copper', 'cobalt', 'jade', 'gold', 'ruby', 'amethyst', 'amber', 'silver', 'emerald', 'coral', 'opal', 'titanium', 'copper', 'cobalt'])
  })
})

describe('the rewards', () => {
  const waiting: Partial<Pass> = { goals: 30, rewards: [{ at: 3, cycles: '7000' }, { at: 5, insights: 20 }, { at: 11, cycles: '11000' }] }
  // @spec ECO-PASS-008, ECO-PASS-013
  test('one decision pays everything that waits, once', () => {
    const s = at('neuralNetwork.3', waiting), quote = ask(s, { kind: 'collectPass' }), r = play([collect()], s)
    expect(quote).toMatchObject({ allowed: true, gift: '18000', insights: 20 }); expect(quote).not.toHaveProperty('price')
    expect(told(r, 'passReward')).toMatchObject([{ targetId: 'copper', level: 3, cyclesMilli: '7000' }, { level: 5, insights: 20 }, { level: 11, cyclesMilli: '11000' }])
    expect(total(r.state) - total(s)).toBe(18_000n); expect(r.state.insights - s.insights).toBe(20); expect(r.state.pass).toEqual({ ...s.pass, rewards: [] }); expect(r.state.paidInsights).toEqual(s.paidInsights)
    expect(attempt([collect()], r.state)).toEqual(refused); expect(ask(r.state, { kind: 'collectPass' })).toEqual({ allowed: false, reason: 'locked' }); expect(attempt([collect()], fresh('computer.1'))).toEqual(refused)
    expect(ask(at('neuralNetwork.3', { goals: 30, rewards: [{ at: 3, cycles: '7000' }] }), { kind: 'collectPass' })).not.toHaveProperty('insights'); expect(ask(at('neuralNetwork.3', { goals: 30, rewards: [{ at: 5, insights: 7 }] }), { kind: 'collectPass' })).not.toHaveProperty('gift')
  })
  // @spec ECO-PASS-009
  test('a new week pays what nobody collected, after the prizes of Daily', () => {
    const s = turning(at('neuralNetwork.3', waiting, { done: 1, prizes: [{ at: 1, cycles: '5000' }] }), 30), r = play([gone(40)], s)
    expect(told(r, 'prize', 'passReward', 'passEnded')).toMatchObject([{ kind: 'prize' }, { kind: 'passReward', level: 3, tick: s.tick + 30 }, { level: 5 }, { level: 11 }]); expect(r.state.pass).toEqual({ ...s.pass, weeks: 2, rewards: [] }); expect(r.state.daily!.goals).toHaveLength(5)
    // A new day alone pays nothing.
    const day = { ...s, daily: { ...s.daily!, shift: Y.left(s, 30) } }; expect(play([gone(40)], day).state.pass).toEqual(s.pass)
  })
  // @spec ECO-PASS-009, ECO-PASS-010
  test('a season ends with its last week, also for a goal of its last second', () => {
    const s = turning(at('computer.1', { number: 2, goals: 1, weeks: 1, medals: [1] }, { done: 4, goals: [Y.goal('projects', 10, 9)] }, { jobs: [{ startId: 'j', feature: 'parallelism', level: 1, dueTick: T.still('computer.1').tick + 60, paid: '5', bonusBps: 1 }] }), 60), r = play([wait(60)], s)
    expect(told(r, 'goalFinished', 'prize', 'passLevel', 'passReward', 'passEnded')).toMatchObject([{ kind: 'goalFinished' }, { kind: 'passLevel', targetId: 'cobalt', level: 1 }, { kind: 'prize' }, { kind: 'passReward', targetId: 'cobalt', level: 1 }, { kind: 'passEnded', targetId: 'cobalt', level: 1, tick: s.tick + 60 }])
    expect(r.state.pass).toEqual({ number: 3, goals: 0, weeks: 5, rewards: [], medals: [1] }); expect(play([wait(59)], s).state.pass).toMatchObject({ number: 2, goals: 1, weeks: 1 })
  })
  // @spec ECO-PASS-012
  test('the end of a season in one piece and in many is the same', () => {
    const s = turning(at('computeGrid.1', { ...waiting, weeks: 1 }, { goals: [Y.goal('operations', 90), Y.goal('tasks', 2)], done: 3 }, strong), 500)
    const whole = play([gone(3000)], s), parts = play([7, 93, 399, 1, 500, 2000].map(n => gone(n)), s); expect(canonical(parts.state)).toBe(canonical(whole.state)); expect(told(whole, 'passEnded')).toHaveLength(1)
  })
})

// @spec ECO-PASS-015, ECO-PERF-013
test.skipIf(beyondOracle)('twenty-four hours alone with a season are evaluated within 200 milliseconds', () => {
  const alone = T.alone(), own = { companions: alone.companions!, outposts: alone.outposts! }, begun = play([Y.begin(WEEK - 3600)], fresh('digitalSingularity.5', own)).state
  const s = turning({ ...alone, stateVersion: 12, daily: begun.daily!, pass: { ...begun.pass!, weeks: 1 } }, 3600)
  const took = Array.from({ length: 5 }, () => { const t = performance.now(), r = T.entire([gone(DAY)], s, list); return { ms: performance.now() - t, r } }); expect(took[0]!.r.result).toBe('complete'); expect(took[0]!.r.state.pass.number).toBe(2); expect(took[0]!.r.state.pass.goals).toBeGreaterThan(0); expect(Math.min(...took.map(t => t.ms))).toBeLessThan(200)
})

describe('the list', () => {
  // @spec ECO-PASS-002
  test('a list of levels that cannot be is turned down', () => {
    const wrong = (edit: (p: NonNullable<NetworksCatalog['pass']>) => void) => expect(attempt([wait(1)], at('computer.1'), edited(c => edit(c.pass!)))).toEqual(fault('malformed'))
    expect(attempt([wait(1)], at('computer.1'))).toMatchObject({ result: 'complete' })
    wrong(p => { p.weeks = 0 }); wrong(p => { p.levels = [] }); wrong(p => { p.levels[0]!.goals = 0 }); wrong(p => { p.levels[1]!.count = 0 }); wrong(p => { p.pays = 0 }); wrong(p => { p.steps = 0 }); wrong(p => { p.every = 0 }); wrong(p => { p.extra = 0 })
    wrong(p => { p.materials = [] }); wrong(p => { p.materials.push(structuredClone(p.materials[0]!)) }); wrong(p => { p.levels[0]!.count = 1_000_000 })
    expect(attempt([wait(1)], at('computer.1'), edited(c => { delete c.pass }))).toEqual(fault('malformed')); expect(N.attempt([wait(1)], { catalog: { ...shipped('daily.1'), pass: rules } })).toEqual(fault('malformed'))
    expect(N.attempt([collect()], { catalog: shipped('daily.1') })).toEqual(fault('malformed'))
  })
  // @spec ECO-PASS-014
  test('a state of a season that cannot be is turned down', () => {
    const wrong = (pass: Partial<Pass>) => expect(attempt([wait(1)], at('computer.1', pass)), JSON.stringify(pass)).toEqual(fault('invalidState')), one = { at: 1, cycles: '5' }
    wrong({ number: 0 }); wrong({ weeks: 0 }); wrong({ weeks: 7 }); wrong({ rewards: [one] }); wrong({ goals: 2, rewards: [{ at: 1 }] }); wrong({ goals: 2, rewards: [{ ...one, insights: 1 }] }); wrong({ goals: 9, rewards: [{ at: 0, cycles: '5' }] })
    wrong({ goals: 9, rewards: [{ at: 2, cycles: '5' }, one] }); wrong({ goals: 9, rewards: [one, one] }); wrong({ goals: ALL_GOALS + 9, rewards: [{ at: LAST_LEVEL, cycles: '5' }] }); wrong({ goals: ALL_GOALS + 2, rewards: [{ at: LAST_LEVEL + 1, cycles: '5' }] }); wrong({ medals: [2] }); wrong({ medals: [0] }); wrong({ number: 3, medals: [1, 1] }); wrong({ number: 3, medals: [2, 1] })
    const { weeks: _, ...none } = at('computer.1').pass!; expect(attempt([wait(1)], { ...at('computer.1'), pass: none })).toEqual(fault('invalidState'))
    const early = fresh('computer.1'), { pass, ...without } = early; expect(attempt([wait(1)], early)).toMatchObject({ result: 'complete' }); for (const p of [{ goals: 1 }, { weeks: 5 }]) expect(attempt([wait(1)], { ...early, pass: { ...pass!, ...p } })).toEqual(fault('invalidState'))
    expect(attempt([wait(1)], without as NetworksState)).toEqual(fault('invalidState')); expect(attempt([wait(1)], { ...early, stateVersion: 11 })).toEqual(fault('invalidState')); expect(N.attempt([wait(1)], { catalog: shipped('daily.1'), state: { ...early, stateVersion: 11 } })).toEqual(fault('invalidState'))
  })
  // @spec ECO-PASS-016
  test.skipIf(beyondOracle)('the engine still returns the published bytes of daily.1', () => {
    const published = file('engine/corpus/daily-1.json'); expect(createHash('sha256').update(published).digest('hex')).toBe('cecc083fd84c000b89dc6a6c3cde1dcd7c3aa73de7cef397d344df23eed0bf0b')
    for (const c of JSON.parse(published) as { name: string; call: 'evaluate' | 'quote'; input: string; output: string }[]) expect(text(engine[c.call](bytes(c.input))), c.name).toBe(c.output)
  })
  // @spec ECO-PASS-003, ECO-PASS-017, ECO-PASS-018
  test('a save that moves keeps everything and begins its first season', () => {
    const s = Y.at('neuralNetwork.3', { done: 7, goals: [Y.goal('parts', 100, 20)], prizes: [{ at: 1, cycles: '5000' }] }, { insights: 5000 }), r = play([wait(0)], s), { pass, stateVersion, ...now } = r.state, { stateVersion: _, ...was } = s
    expect(pass).toEqual({ number: 1, goals: 0, weeks: 6, rewards: [], medals: [] }); expect(stateVersion).toBe(12); expect(now).toEqual(was); expect(r.effects).toEqual([])
    expect(play([wait(0)], turning({ ...s, pass: undefined } as never, 0) as NetworksState).state.pass!.weeks).toBe(5); expect(play([wait(0)], Y.fresh('neuralNetwork.3')).state.pass).toEqual({ number: 1, goals: 0, rewards: [], medals: [] })
    for (const state of [N.at('neuralNetwork.3') as NetworksState, T.at('neuralNetwork.3', { insights: 5000, skills: T.knows('dense', 'masks') })]) {
      const daily = N.play([wait(0)], { catalog: shipped('daily.1'), state }).state, moved = play([wait(0)], state).state; expect({ ...moved, unlocks: [] }).toEqual({ ...daily, stateVersion: 12, pass: { number: 1, goals: 0, rewards: [], medals: [] }, unlocks: [] })
    }
  })
  // @spec ECO-PASS-001
  test('season.1 is daily.1 with the levels and rewards of the design', () => {
    const rows = file('docs/intent/economy/economy-design.md').split('<!-- pass-values -->\n')[1]!.split('\n\n')[0]!.split('\n').slice(2).map(l => l.split('|').slice(1, -1).map(x => x.trim())), value = Object.fromEntries(rows) as Record<string, string>
    const goals = rows.map(r => [r[0]!.match(/^Goals for each of levels (\d+) to (\d+)$/), Number(r[1])] as const).filter(r => r[0]).map(([m, n]) => ({ count: Number(m![2]) - Number(m![1]) + 1, goals: n })), hours = value['Reward of most levels']!.match(/^(\d+) hour of income$/)!, steps = value['Reward of every 5th level']!.match(/^(\d+) step$/)!
    expect(rules).toEqual({ weeks: Number(value.Weeks), levels: goals, pays: Number(hours[1]) * 3600, every: 5, steps: Number(steps[1]), extra: Number(value['Goals for one more reward after level 50']), materials: value.Materials!.split(', ').map(name => ({ item: name.toLowerCase(), name })) })
    expect(goals.reduce((n, l) => n + l.count, 0)).toBe(LAST_LEVEL); expect(goals.reduce((n, l) => n + l.count * l.goals, 0)).toBe(ALL_GOALS); expect(rules.materials).toHaveLength(12)
    const { pass: _, ...rest } = structuredClone(list), was = shipped('daily.1'); expect(rest.minimumBuild).toBeGreaterThan(was.minimumBuild); expect(rest).toEqual({ ...was, catalogId: 'season.1', ruleVersion: 12, stateVersion: 12, minimumBuild: rest.minimumBuild })
    expect(file('engine/catalogs/season.1.json')).toBe(canonical(list)); expect(DAY * 7).toBe(WEEK)
  })
})
