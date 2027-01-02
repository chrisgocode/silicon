import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { URL, fileURLToPath } from 'node:url'
import { describe, expect, test } from 'vitest'
import type { NetworksCatalog, NetworksState, Pass } from '../src/index'
import * as Y from './daily-support'
import { shipped } from './fixed-support'
import * as N from './networks-support'
import { boost, gone, wait } from './networks-support'
import { ALL_GOALS, DAY, LAST_LEVEL, WEEK, ask, at, attempt, collect, edited, FIRST, fresh, frost, list, medal, play, rules, track, turning, worth } from './pass-support'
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
    for (const [number, weeks] of [[1, 6], [5000, 6], [WEEK - 1, 6], [0, 5], [WEEK, 5]] as const) expect(play([Y.begin(number)], fresh('computer.1')).state.pass).toEqual({ ...FIRST, weeks })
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
    const s = at('neuralNetwork.3', { goals: ALL_GOALS - 1, item: 'jade', number: 3, played: ['copper', 'cobalt'], medals: [medal('copper', 1)] }), r = play([boost()], s)
    expect(r.state.pass).toEqual({ ...s.pass, goals: ALL_GOALS, medals: [medal('copper', 1), medal('jade', 3)] }); expect(told(r, 'passLevel')).toMatchObject([{ targetId: 'jade', level: LAST_LEVEL }])
    expect(play([boost()], at('neuralNetwork.3', { goals: ALL_GOALS, medals: [medal('copper', 1)] })).state.pass!.medals).toEqual([medal('copper', 1)])
  })
  // @spec ECO-PASS-007
  test('after the last level every third goal brings another hour of Cycles', () => {
    for (let n = 1; n <= 30; n++) {
      const s = at('neuralNetwork.3', { goals: ALL_GOALS + n - 1, medals: [medal('copper', 1)] }, {}, strong), r = play([boost()], s)
      expect(r.state.pass!.rewards).toEqual(n % 3 ? [] : [{ at: LAST_LEVEL + n / 3, cycles: worth(s).cycles }]); expect(told(r, 'passLevel')).toEqual([])
    }
  })
  /** The IDs of the seasons that follow one after another, from a machine in its first. */
  const following = (count: number, catalog = list, from = turning(at('computer.1', { weeks: 1 }), 1)) => {
    const met: string[] = []; let s = from
    for (let i = 0; i < count; i++) { const r = play([gone(1)], turning({ ...s, pass: { ...s.pass!, weeks: 1 } }, 1), catalog); s = r.state; met.push((told(r, 'passEnded')[0] as unknown as { targetId: string }).targetId) }
    return { met, state: s }
  }
  // @spec ECO-PASS-011
  test('every season comes in the order of the list, and afterwards the one that is longest ago', () => {
    const names = ['copper', 'cobalt', 'jade', 'gold', 'ruby', 'amethyst', 'amber', 'silver', 'emerald', 'coral', 'opal', 'titanium'], { met, state } = following(14)
    expect(met).toEqual([...names, 'copper', 'cobalt']); expect(state.pass).toMatchObject({ item: 'jade', number: 15, played: [...names.slice(3), 'copper', 'cobalt'] })
    const alone = edited(c => { c.pass!.seasons.splice(1) }); expect(following(3, alone)).toMatchObject({ met: ['copper', 'copper', 'copper'], state: { pass: { item: 'copper', number: 4, played: [] } } })
  })
  // @spec ECO-PASS-011, ECO-PASS-005, ECO-PASS-006, ECO-PASS-007, ECO-PASS-010, ECO-PASS-013
  test('a season that is added anywhere comes next for everybody who has not had it, with its own length, levels and rewards', () => {
    const own = { item: 'short', weeks: 2, levels: [{ goals: 1, free: { steps: 2 } }, { goals: 2, free: { medal: true as const } }, { goals: 1, free: { seconds: 600 } }], extra: { goals: 1, free: { steps: 1 } } }
    const added = (place: number) => edited(c => { c.pass!.tracks.push(own); c.pass!.seasons.splice(place, 0, frost('short')) })
    const middle = following(3).state; expect(middle.pass!.item).toBe('gold')
    for (const [place, met] of [[0, ['gold', 'frost', 'ruby']], [2, ['gold', 'frost', 'ruby']], [5, ['gold', 'ruby', 'frost']]] as const) expect(following(3, added(place), middle).met).toEqual(met)
    // The one that runs goes on as it was.
    const s = at('neuralNetwork.3', { goals: 9 }, {}, strong), c = added(0); expect(play([boost()], s, c).state.pass).toEqual(play([boost()], s).state.pass)
    const run = (goals: number) => play([boost()], at('neuralNetwork.3', { item: 'frost', number: 2, played: ['copper'], goals, weeks: 2 }, {}, strong), c), { insights } = worth(s), tenth = String(BigInt(worth(s).cycles) / 6n)
    expect([0, 1, 2, 3, 4].map(n => run(n).state.pass!.rewards)).toEqual([[{ at: 1, insights: 2 * insights }], [], [], [{ at: 3, cycles: tenth }], [{ at: 4, insights }]]); expect(run(2).state.pass!.medals).toEqual([medal('frost', 2)])
    expect(N.present(run(0).state, c).pass!.pays.map(({ seconds, steps }) => seconds ?? steps)).toEqual([2, 600, 1])
    const over = play([gone(1)], turning(at('computer.1', { weeks: 1 }), 1), c).state; expect(over.pass).toEqual({ item: 'frost', number: 2, goals: 0, weeks: 2, rewards: [], medals: [], played: ['copper'] })
    // Before the first one begins, the list decides once more.
    expect(play([Y.begin(0)], fresh('computer.1'), c).state.pass).toMatchObject({ item: 'frost', number: 1, weeks: 2, played: [] })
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
    const s = turning(at('computer.1', { item: 'cobalt', number: 2, played: ['copper'], goals: 1, weeks: 1, medals: [medal('copper', 1)] }, { done: 4, goals: [Y.goal('projects', 10, 9)] }, { jobs: [{ startId: 'j', feature: 'parallelism', level: 1, dueTick: T.still('computer.1').tick + 60, paid: '5', bonusBps: 1 }] }), 60), r = play([wait(60)], s)
    expect(told(r, 'goalFinished', 'prize', 'passLevel', 'passReward', 'passEnded')).toMatchObject([{ kind: 'goalFinished' }, { kind: 'passLevel', targetId: 'cobalt', level: 1 }, { kind: 'prize' }, { kind: 'passReward', targetId: 'cobalt', level: 1 }, { kind: 'passEnded', targetId: 'cobalt', level: 1, tick: s.tick + 60 }])
    expect(r.state.pass).toEqual({ item: 'jade', number: 3, goals: 0, weeks: 5, rewards: [], medals: [medal('copper', 1)], played: ['copper', 'cobalt'] }); expect(play([wait(59)], s).state.pass).toMatchObject({ number: 2, goals: 1, weeks: 1 })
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
    type Track = typeof track; const turned = (edit: (t: Track) => void) => wrong(p => edit(p.tracks[0]!))
    turned(t => { t.weeks = 0 }); turned(t => { t.levels = [] }); turned(t => { t.levels[0]!.goals = 0 }); turned(t => { t.levels[0]!.free = { seconds: 0 } }); turned(t => { t.levels[0]!.free = { steps: 0 } }); turned(t => { t.levels[0]!.free = {} }); turned(t => { t.levels[0]!.free = { seconds: 5, steps: 1 } }); turned(t => { t.levels[0]!.free = { medal: false as never } })
    turned(t => { t.levels[0]!.free = { medal: true } }); turned(t => { t.extra.goals = 0 }); turned(t => { t.extra.free = { medal: true } }); turned(t => { t.extra.free = {} }); turned(t => { t.levels = Array.from({ length: 1001 }, () => t.levels[0]!) })
    wrong(p => { p.seasons = [] }); wrong(p => { p.seasons.push(structuredClone(p.seasons[0]!)) }); wrong(p => { p.seasons[3]!.track = 'longer' }); wrong(p => { p.tracks.push(structuredClone(p.tracks[0]!)) })
    expect(attempt([wait(1)], at('computer.1'), edited(c => { delete c.pass }))).toEqual(fault('malformed')); expect(N.attempt([wait(1)], { catalog: { ...shipped('daily.1'), pass: rules } })).toEqual(fault('malformed'))
    expect(N.attempt([collect()], { catalog: shipped('daily.1') })).toEqual(fault('malformed'))
  })
  // @spec ECO-PASS-014
  test('a state of a season that cannot be is turned down', () => {
    const wrong = (pass: Partial<Pass>) => expect(attempt([wait(1)], at('computer.1', pass)), JSON.stringify(pass)).toEqual(fault('invalidState')), one = { at: 1, cycles: '5' }
    wrong({ number: 0 }); wrong({ weeks: 0 }); wrong({ weeks: 7 }); wrong({ rewards: [one] }); wrong({ goals: 2, rewards: [{ at: 1 }] }); wrong({ goals: 2, rewards: [{ ...one, insights: 1 }] }); wrong({ goals: 9, rewards: [{ at: 0, cycles: '5' }] })
    wrong({ goals: 9, rewards: [{ at: 2, cycles: '5' }, one] }); wrong({ goals: 9, rewards: [one, one] }); wrong({ goals: ALL_GOALS + 9, rewards: [{ at: LAST_LEVEL, cycles: '5' }] }); wrong({ goals: ALL_GOALS + 2, rewards: [{ at: LAST_LEVEL + 1, cycles: '5' }] }); const jade = { item: 'jade', number: 3, played: ['copper', 'cobalt'] }, c = (n: number) => medal('copper', n); wrong({ medals: [c(2)] }); wrong({ medals: [c(0)] }); wrong({ ...jade, medals: [c(1), c(1)] }); wrong({ ...jade, medals: [c(2), c(1)] }); wrong({ ...jade, medals: [c(3)] }); wrong({ medals: [medal('frost', 1)] })
    wrong({ item: 'frost' }); wrong({ ...jade, played: ['copper', 'copper'] }); wrong({ ...jade, played: ['jade'] }); wrong({ ...jade, played: ['frost'] }); wrong({ played: ['cobalt'] })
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
    expect(pass).toEqual({ ...FIRST, weeks: 6 }); expect(stateVersion).toBe(12); expect(now).toEqual(was); expect(r.effects).toEqual([])
    expect(play([wait(0)], turning({ ...s, pass: undefined } as never, 0) as NetworksState).state.pass!.weeks).toBe(5); expect(play([wait(0)], Y.fresh('neuralNetwork.3')).state.pass).toEqual(FIRST)
    for (const state of [N.at('neuralNetwork.3') as NetworksState, T.at('neuralNetwork.3', { insights: 5000, skills: T.knows('dense', 'masks') })]) {
      const daily = N.play([wait(0)], { catalog: shipped('daily.1'), state }).state, moved = play([wait(0)], state).state; expect({ ...moved, unlocks: [] }).toEqual({ ...daily, stateVersion: 12, pass: FIRST, unlocks: [] })
    }
  })
  // @spec ECO-PASS-001
  test('season.1 is daily.1 with the levels and rewards of the design', () => {
    const rows = file('docs/intent/economy/economy-design.md').split('<!-- pass-values -->\n')[1]!.split('\n\n')[0]!.split('\n').slice(2).map(l => l.split('|').slice(1, -1).map(x => x.trim())), value = Object.fromEntries(rows) as Record<string, string>
    const hours = (name: string) => ({ seconds: 3600 * Number(value[name]!.match(/^(\d+) hour of income$/)![1]) }), steps = { steps: Number(value['Reward of every 5th level']!.match(/^(\d+) step$/)![1]) }, goals = (level: number) => Number(rows.find(r => { const m = r[0]!.match(/^Goals for each of levels (\d+) to (\d+)$/); return m && level >= Number(m[1]) && level <= Number(m[2]) })![1])
    expect(track).toEqual({ item: 'standard', weeks: Number(value.Weeks), levels: Array.from({ length: LAST_LEVEL }, (_, i) => i + 1).map(n => ({ goals: goals(n), free: n === LAST_LEVEL ? { medal: true } : n % 5 ? hours('Reward of most levels') : steps })), extra: { goals: Number(value['Goals for one more reward after level 50']), free: hours('Reward after level 50') } }); expect(rules.tracks).toHaveLength(1)
    expect(rules.seasons.map(({ color: _, light: __, ...x }) => x)).toEqual(value.Seasons!.split(', ').map(name => ({ item: name.toLowerCase(), name, track: 'standard' }))); expect(new Set(rules.seasons.map(x => x.color)).size).toBe(12)
    expect(track.levels.reduce((n, l) => n + l.goals!, 0)).toBe(ALL_GOALS)
    const { pass: _, ...rest } = structuredClone(list), was = shipped('daily.1'); expect(rest.minimumBuild).toBeGreaterThan(was.minimumBuild); expect(rest).toEqual({ ...was, catalogId: 'season.1', ruleVersion: 12, stateVersion: 12, minimumBuild: rest.minimumBuild })
    expect(file('engine/catalogs/season.1.json')).toBe(canonical(list)); expect(DAY * 7).toBe(WEEK)
  })
})
