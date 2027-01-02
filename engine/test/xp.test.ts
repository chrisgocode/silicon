import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { URL, fileURLToPath } from 'node:url'
import { describe, expect, test } from 'vitest'
import type { NetworksCatalog, NetworksEvent, NetworksState, Pass, PassKind } from '../src/index'
import * as Y from './daily-support'
import { shipped } from './fixed-support'
import * as N from './networks-support'
import { boost, gone, wait } from './networks-support'
import * as Z from './pass-support'
import { beyondOracle, bytes, canonical, engine, text } from './support'
import * as T from './tree-support'
import { FIRST, LAST, LEVEL, ask, at, attempt, below, collect, edited, fresh, gains, list, play, rules, track, turning, worth, worthOf } from './xp-support'

const file = (path: string) => readFileSync(fileURLToPath(new URL(`../../${path}`, import.meta.url)), 'utf8'), { DAY, WEEK } = Y
const fault = (cause: string) => ({ result: 'fault', cause }), told = (r: { effects: { kind: string }[] }, ...wanted: string[]) => r.effects.filter(e => wanted.includes(e.kind))
/** Whether the engine would allow it now. */
const can = (s: NetworksState, a: Parameters<typeof ask>[1]) => { const q = ask(s, a); return 'allowed' in q && q.allowed }
const rich = { cycles: `9${'0'.repeat(200)}` }, hour = 3600n
/** The XP that a history gives a machine, apart from what it had. */
const gives = (events: NetworksEvent[], s: NetworksState, catalog = list) => play(events, s, catalog).state.pass!.xp! - s.pass!.xp!

describe('what gives XP', () => {
  // @spec ECO-XP-003, ECO-XP-005
  test('a stage, a step, a design, a skill, a doubled part and an Overclock give their XP', () => {
    const step = play([wait(3)], below('processor.2')); expect(told(step, 'step')).toHaveLength(1); expect(step.state.pass!.xp).toBe(40)
    const stage = play([wait(3)], below('workstation.1')); expect(told(stage, 'step')).toHaveLength(1); expect(stage.state.pass!.xp).toBe(140)
    const s = at('server.1', {}, {}, rich); expect(gives([boost()], s)).toBe(3); expect(gives([boost(), boost(120)], s)).toBe(6)
    const bare = { ...s, designs: [], cores: '900', memory: '900', supplies: '900' }, design = list.designs.find(d => can(bare, { kind: 'buy', item: d.item, levels: '1' }))!, price = N.buying(bare, design.item, 1, list).price; expect(gives([N.take(design.item, 1, price)], bare)).toBe(20)
    const part = { ...s, cores: '20' }; expect(gives([N.take('core', 5, N.buying(part, 'core', 5, list).price)], part)).toBe(5)
    expect(gives([N.take('core', 1, N.buying(part, 'core', 1, list).price)], part)).toBe(0)
  })
  // @spec ECO-XP-003, ECO-XP-008
  test('a goal gives its XP besides what its deed gives', () => {
    const r = play([boost()], at('neuralNetwork.3', {}, { goals: [Y.goal('overclocks', 5, 4)] })); expect(told(r, 'goalFinished')).toHaveLength(1); expect(r.state.pass).toEqual({ ...FIRST, weeks: 3, xp: 33 })
  })
  // @spec ECO-XP-006
  test('ten projects give their XP at the tenth, and fifty at the fiftieth from Orbital Computer on', () => {
    const study = (s: NetworksState) => ({ ...s, jobs: [{ startId: 'j', feature: 'parallelism', level: 1, dueTick: s.tick + 5, paid: '5', bonusBps: 1 }] }), one = (step: string, done: number) => { const { xp, counts } = play([wait(6)], study(at(step, { counts: done ? [{ item: 'projects', done }] : [] }))).state.pass!; return [xp, counts] }
    expect(one('server.1', 0)).toEqual([0, [{ item: 'projects', done: 1 }]]); expect(one('server.1', 8)).toEqual([0, [{ item: 'projects', done: 9 }]]); expect(one('server.1', 9)).toEqual([10, []])
    expect(one('orbitalComputer.1', 9)).toEqual([0, [{ item: 'projects', done: 10 }]]); expect(one('orbitalComputer.1', 49)).toEqual([10, []])
    // The rest goes on into the next season.
    const over = play([gone(20)], turning(study(at('server.1', { xp: 90, weeks: 1, counts: [{ item: 'projects', done: 4 }] })), 10)).state.pass!; expect(over).toMatchObject({ number: 2, xp: 0, counts: [{ item: 'projects', done: 5 }] })
  })
  // @spec ECO-XP-005
  test('buying, collecting and an Overclock that starts by itself give nothing', () => {
    const s = at('neuralNetwork.3', { xp: 200, rewards: [{ at: 1, cycles: '5' }] }, { done: 1, prizes: [{ at: 1, cycles: '5000' }] }, rich)
    expect(gives([collect(), Y.open(1), N.take('clock', 1, N.buying(s, 'clock', 1, list).price)], s)).toBe(0)
    const c = edited(c => { for (const p of c.research) p.seconds = 1_000_000 }), skills = T.list.filter(k => k.effects.some(e => e.raises === 'autoOverclock')).map(k => k.item), alone = at('neuralNetwork.3', {}, {}, { skills: T.knows(...skills) })
    const r = play([gone(7200)], alone, c); expect(told(r, 'boostStarted').length).toBeGreaterThan(0); expect(r.state.pass!.xp).toBe(0)
  })
  // @spec ECO-XP-007
  test('exchanging a skill for the other side of its choice gives nothing', () => {
    const item = T.list.find(k => can(at('neuralNetwork.3'), { kind: 'learn', item: k.item }))!.item; expect(gives([T.learn(item)], at('neuralNetwork.3'))).toBe(10)
    const skills = T.knows(...T.below('perfectChip'), ['perfectChip', 3], 'labs'), turned = skills.map(k => k.item === 'twin' ? 'scaling' : k.item); expect(turned).toContain('scaling')
    const r = play([N.act({ kind: 'rebuild', skills: turned, quotedInsights: skills.reduce((n, k) => n + k.cost, 0) })], at('digitalSingularity.5', {}, {}, { cores: '100', rebuild: true, skills })); expect(told(r, 'rebuilt')).toHaveLength(1); expect(r.state.pass!.xp).toBe(0)
  })
  // @spec ECO-XP-003
  test('what opens later gives nothing before its step', () => {
    const late = edited(c => { c.pass!.gains!.find(g => g.item === 'overclocks')!.amounts = [{ count: 1, from: 'server.1' }] }); expect(gives([boost()], at('computer.1'), late)).toBe(0); expect(gives([boost()], at('server.1'), late)).toBe(3)
    expect(gives([boost()], at('server.1'), edited(c => { c.pass!.gains = c.pass!.gains!.filter(g => g.item !== 'overclocks') }))).toBe(0)
  })
})

describe('the levels', () => {
  const strong = { cores: '900', memory: '900' }
  // @spec ECO-XP-008
  test('every 200 XP complete a level, with the amount of that moment', () => {
    for (const level of [1, 5, 10, 11, 49]) {
      const s = at('neuralNetwork.3', { xp: level * LEVEL - 3 }, {}, strong), now = worth(s), r = play([boost()], s); expect(play([boost()], at('neuralNetwork.3', { xp: level * LEVEL - 4 })).state.pass!.rewards).toEqual([])
      expect(r.state.pass).toEqual({ ...s.pass, xp: level * LEVEL, rewards: [level % 5 ? { at: level, cycles: now.cycles } : { at: level, insights: now.insights }] }); expect(told(r, 'passLevel')).toMatchObject([{ targetId: 'copper', level }])
    }
    expect(BigInt(worth(at('neuralNetwork.3', {}, {}, strong)).cycles)).toBe(BigInt(N.present(at('neuralNetwork.3', {}, {}, strong), list).away.rates.cyclesMilli) * hour)
  })
  // @spec ECO-XP-008
  test('one deed can complete several levels, each with its own reward', () => {
    const c = edited(c => { c.pass!.gains!.find(g => g.item === 'overclocks')!.xp = 1000 }), r = play([boost()], at('neuralNetwork.3', { xp: 47 * LEVEL + 7 }, {}, strong), c)
    expect(told(r, 'passLevel').map(e => (e as { level?: number }).level)).toEqual([48, 49, 50]); expect(r.state.pass!.rewards.map(x => x.at)).toEqual([48, 49, 52]); expect(r.state.pass!.medals).toEqual([{ item: 'copper', number: 1 }])
  })
  // @spec ECO-XP-011
  test('rewards after the last level add up in one', () => {
    const medals = [{ item: 'copper', number: 1 }], s = at('neuralNetwork.3', { xp: (LAST + 1) * LEVEL - 3, medals, rewards: [{ at: 49, cycles: '11' }] }, {}, strong), one = play([boost()], s).state, { cycles } = worth(s)
    expect(one.pass!.rewards).toEqual([{ at: 49, cycles: '11' }, { at: 51, cycles }]); const two = play([boost()], { ...one, cooldownUntil: 0, pass: { ...one.pass!, xp: (LAST + 2) * LEVEL - 3 } })
    expect(two.state.pass!.rewards).toEqual([{ at: 49, cycles: '11' }, { at: 52, cycles: String(2n * BigInt(cycles)) }]); expect(told(two, 'passLevel')).toEqual([]); const paid = play([collect()], two.state); expect(told(paid, 'passReward')).toMatchObject([{ level: 49 }, { level: 52, cyclesMilli: String(2n * BigInt(cycles)) }])
  })
  // @spec ECO-XP-004
  test('before Processor XP only adds up, and there every level opens at once', () => {
    const early = play([boost()], fresh('adder.3', { xp: 597 })); expect(early.state.pass).toEqual({ ...FIRST, xp: 600 }); expect(told(early, 'passLevel')).toEqual([]); expect(ask(early.state, { kind: 'collectPass' })).toEqual({ allowed: false, reason: 'locked' })
    const r = play([wait(3)], below('processor.1', { xp: 300 })); expect(r.state.pass).toMatchObject({ xp: 440, rewards: [{ at: 1 }, { at: 2 }] }); expect(r.state.pass).not.toHaveProperty('weeks'); expect(told(r, 'passLevel')).toHaveLength(2)
    const taken = play([collect()], r.state); expect(taken.state.pass!.rewards).toEqual([]); expect(told(taken, 'passReward')).toHaveLength(2)
  })
  // @spec ECO-XP-004, ECO-XP-005
  test('a new machine reaches Processor with its first levels', () => {
    const r = play([wait(5)], undefined); expect(r.state.pass).toEqual(FIRST); expect(r.state.stateVersion).toBe(13)
  })
  // @spec ECO-XP-009
  test('Daily gives the season its weeks and takes nothing away', () => {
    const pass: Partial<Pass> = { xp: 430, rewards: [{ at: 2, cycles: '7' }], counts: [{ item: 'projects', done: 3 }] }, s = fresh('computer.1', pass)
    for (const [number, weeks] of [[5000, 6], [0, 5]] as const) expect(play([Y.begin(number)], s).state.pass).toEqual({ ...FIRST, ...pass, weeks })
    // A list may have another first season by now. One that has XP goes on, and one without begins with it.
    const c = edited(c => { c.pass!.seasons.unshift(Z.frost()) }); expect(play([Y.begin(0)], s, c).state.pass!.item).toBe('copper'); expect(play([Y.begin(0)], fresh('computer.1'), c).state.pass!.item).toBe('frost')
  })
  // @spec ECO-XP-010
  test('the next season begins without XP', () => {
    const r = play([gone(20)], turning(at('server.1', { xp: 1234, weeks: 1, rewards: [{ at: 6, cycles: '9' }] }), 10)); expect(told(r, 'passReward', 'passEnded')).toMatchObject([{ kind: 'passReward', level: 6 }, { kind: 'passEnded', level: 6 }])
    expect(r.state.pass).toEqual({ ...FIRST, item: 'cobalt', number: 2, weeks: 5, played: ['copper'] })
  })
  // @spec ECO-XP-012
  test('a history in one piece and in many is the same', () => {
    const s = turning(at('computeGrid.1', { xp: 1190, weeks: 1, counts: [{ item: 'projects', done: 9 }] }, { goals: [Y.goal('operations', 90), Y.goal('tasks', 2)], done: 3 }, { cores: '900', memory: '900', jobs: [{ startId: 'j', feature: 'parallelism', level: 1, dueTick: T.still('computeGrid.1').tick + 70, paid: '5', bonusBps: 1 }] }), 500)
    const whole = play([gone(3000)], s), parts = play([7, 93, 399, 1, 500, 2000].map(n => gone(n)), s); expect(canonical(parts.state)).toBe(canonical(whole.state)); expect(told(whole, 'passLevel').length).toBeGreaterThan(0)
  })
})

// @spec ECO-XP-012, ECO-PERF-013
test.skipIf(beyondOracle)('twenty-four hours alone with XP are evaluated within 200 milliseconds', () => {
  const alone = T.alone(), own = { companions: alone.companions!, outposts: alone.outposts! }, begun = play([Y.begin(WEEK - 3600)], fresh('digitalSingularity.5', {}, own)).state
  const s = turning({ ...alone, stateVersion: 13, daily: begun.daily!, pass: { ...begun.pass!, weeks: 1 } }, 3600), took = Array.from({ length: 5 }, () => { const t = performance.now(), r = T.entire([gone(DAY)], s, list); return { ms: performance.now() - t, r } })
  expect(took[0]!.r.result).toBe('complete'); expect(took[0]!.r.state.pass.number).toBe(2); expect(took[0]!.r.state.pass.xp).toBeGreaterThan(0); expect(Math.min(...took.map(x => x.ms))).toBeLessThan(200)
})

describe('the list', () => {
  // @spec ECO-XP-002
  test('a list whose XP cannot be is turned down', () => {
    const wrong = (edit: (p: NonNullable<NetworksCatalog['pass']>) => void) => expect(attempt([wait(1)], at('computer.1'), edited(c => edit(c.pass!))), String(edit)).toEqual(fault('malformed')); expect(attempt([wait(1)], at('computer.1'))).toMatchObject({ result: 'complete' })
    wrong(p => { delete p.from }); wrong(p => { delete p.gains }); wrong(p => { p.from = 'abacus.1' }); wrong(p => { delete p.tracks[0]!.levels[3]!.xp }); wrong(p => { p.tracks[0]!.levels[3]!.xp = 0 }); wrong(p => { p.tracks[0]!.extra.xp = 100_001 }); wrong(p => { delete p.tracks[0]!.levels[3]!.goals }); wrong(p => { delete p.tracks[0]!.extra.goals })
    const gain = (edit: (g: NonNullable<typeof rules.gains>[number]) => void) => wrong(p => edit(p.gains!.find(g => g.item === 'projects')!)); wrong(p => { p.gains!.push(structuredClone(p.gains![0]!)) })
    gain(g => { g.xp = 0 }); gain(g => { g.amounts = [] }); gain(g => { g.amounts[0]!.count = 0 }); gain(g => { g.amounts[0]!.from = 'abacus.1' }); gain(g => { g.amounts.reverse() }); gain(g => { g.until = 'logicGate.1' }); gain(g => { g.until = 'abacus.1' }); gain(g => { g.item = 'parts' as PassKind })
    // Without any goals it is sound, and no save of rule 12 can enter it.
    const bare = edited(c => { for (const l of [...c.pass!.tracks[0]!.levels, c.pass!.tracks[0]!.extra]) delete l.goals }); expect(attempt([wait(1)], at('computer.1'), bare)).toMatchObject({ result: 'complete' }); expect(attempt([wait(1)], Z.at('computer.1'), bare)).toEqual(fault('invalidState'))
    expect(attempt([wait(1)], Z.at('computer.1'), { ...shipped('season.1'), pass: rules })).toEqual(fault('malformed')); expect(attempt([wait(1)], at('computer.1'), { ...list, pass: shipped('season.1').pass! })).toEqual(fault('malformed'))
  })
  // @spec ECO-XP-013
  test('a state whose XP cannot be is turned down', () => {
    const wrong = (pass: Partial<Pass>) => expect(attempt([wait(1)], at('computer.1', pass)), JSON.stringify(pass)).toEqual(fault('invalidState')), lacks = (key: keyof Pass) => { const s = at('computer.1'); delete s.pass![key]; expect(attempt([wait(1)], s), key).toEqual(fault('invalidState')) }
    wrong({ goals: 3 }); lacks('xp'); lacks('counts'); wrong({ counts: [{ item: 'projects', done: 0 }] }); wrong({ counts: [{ item: 'projects', done: 1 }, { item: 'steps', done: 1 }] }); wrong({ counts: [{ item: 'projects', done: 1 }, { item: 'projects', done: 1 }] })
    wrong({ xp: 199, rewards: [{ at: 1, cycles: '5' }] }); wrong({ xp: 400, medals: [{ item: 'copper', number: 1 }] }); wrong({ xp: LAST * LEVEL, rewards: [{ at: LAST, cycles: '5' }] }); expect(attempt([wait(1)], fresh('adder.1', { xp: 400, rewards: [{ at: 1, cycles: '5' }] }))).toEqual(fault('invalidState'))
    expect(attempt([wait(1)], fresh('processor.1', { xp: 400, rewards: [{ at: 1, cycles: '5' }] }))).toMatchObject({ result: 'complete' }); for (const more of [{ xp: 5 }, { counts: [] }]) expect(attempt([wait(1)], Z.at('computer.1', more))).toEqual(fault('invalidState'))
  })
  // @spec ECO-XP-016
  test.skipIf(beyondOracle)('the engine still returns the published bytes of season.1', () => {
    const published = file('engine/corpus/season-1.json'); expect(createHash('sha256').update(published).digest('hex')).toBe('2b7c6f3a1631c375f56fc559c0008fcd2f87e067ad262f345e53bd9a948cab51')
    for (const c of JSON.parse(published) as { name: string; call: 'evaluate' | 'quote'; input: string; output: string }[]) expect(text(engine[c.call](bytes(c.input))), c.name).toBe(c.output)
  })
  // @spec ECO-XP-014
  test('a save of rule 12 keeps its level, its rewards and its share of the next level', () => {
    for (const [goals, xp] of [[0, 0], [1, 100], [2, 200], [19, 1900], [20, 2000], [21, 2066], [22, 2133], [23, 2200], [139, 9933], [140, 10_000], [141, 10_066], [143, 10_200], [149, 10_600]] as const) {
      const medals = goals >= 140 ? [Z.medal('copper', 1)] : [], s = Z.at('neuralNetwork.3', { goals, medals, rewards: goals > 9 ? [{ at: 5, insights: 20 }] : [] }, { goals: [] }, { skills: T.knows('dense', 'masks') }), r = play([wait(0)], s), { goals: _, ...kept } = s.pass!
      expect(r.state).toEqual({ ...s, stateVersion: 13, pass: { ...kept, xp, counts: [] } }); expect(r.effects).toEqual([])
      let old = 0; for (let left = goals; old < LAST && left >= Z.track.levels[old]!.goals!; old++) left -= Z.track.levels[old]!.goals!
      expect(Math.min(LAST, Math.floor(xp / LEVEL))).toBe(old)
    }
  })
  // @spec ECO-XP-015
  test('earlier saves begin their first season without XP', () => {
    const s = Y.at('neuralNetwork.3', { done: 7 }, { skills: T.knows('dense', 'masks'), insights: 5000 }), r = play([wait(0)], s); expect(r.state.pass).toEqual({ ...FIRST, weeks: 6 }); expect(r.effects).toEqual([])
    expect(play([wait(0)], T.at('neuralNetwork.3', { insights: 5000 })).state.pass).toEqual(FIRST); expect(play([wait(0)], N.at('neuralNetwork.3') as NetworksState).state.pass).toMatchObject({ xp: 0, counts: [] })
  })
  // @spec ECO-XP-001
  test('season.2 is season.1 with the XP of the design', () => {
    const rows = file('docs/intent/economy/economy-design.md').split('<!-- xp-values -->\n')[1]!.split('\n\n')[0]!.split('\n').slice(2).map(l => l.split('|').slice(1, -1).map(x => x.trim())), names: Record<string, string> = { 'logicGate.1': 'The start' }
    const title = (id: string) => names[id] ?? id.split('.')[0]!.replace(/([A-Z])/g, ' $1').replace(/^./, c => c.toUpperCase()); expect(gains.flatMap(g => g.amounts.map(a => [a.count === 1 ? g.name : `${a.count} ${g.name}`, String(g.xp), title(a.from)]))).toEqual(rows)
    expect(rules.from).toBe('processor.1'); for (const l of [...track.levels, track.extra]) expect(l.xp).toBe(LEVEL); expect(Object.fromEntries(gains.filter(g => g.until).map(g => [g.item, g.until]))).toEqual({ stages: 'digitalSingularity.1', steps: 'digitalSingularity.5', companions: 'digitalSingularity.5', outposts: 'digitalSingularity.5' })
    const was = shipped('season.1'), bare = structuredClone(list); delete bare.pass!.from; delete bare.pass!.gains; for (const l of [...bare.pass!.tracks[0]!.levels, bare.pass!.tracks[0]!.extra]) delete l.xp
    expect(bare).toEqual({ ...was, catalogId: 'season.2', ruleVersion: 13, stateVersion: 13, minimumBuild: list.minimumBuild }); expect(list.minimumBuild).toBeGreaterThan(was.minimumBuild); expect(file('engine/catalogs/season.2.json')).toBe(canonical(list)); expect(worthOf('steps')).toBe(40)
  })
})
