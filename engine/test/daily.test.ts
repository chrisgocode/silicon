import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { URL, fileURLToPath } from 'node:url'
import { describe, expect, test } from 'vitest'
import type { Daily, DailyKind, NetworksCatalog, NetworksState } from '../src/index'
import { DAY, WEEK, ask, at, attempt, begin, edited, fresh, goal, kinds, left, list, open, play, rules, swap, worth } from './daily-support'
import * as E from './expansion-support'
import { shipped } from './fixed-support'
import * as N from './networks-support'
import { act, boost, gone, wait } from './networks-support'
import { beyondOracle, bytes, canonical, engine, text } from './support'
import * as T from './tree-support'

const file = (path: string) => readFileSync(fileURLToPath(new URL(`../../${path}`, import.meta.url)), 'utf8'), LAST = 'digitalSingularity.5', BEFORE = T.rungs[T.place('computer.1') - 2]!.id
const refused = { result: 'reject', index: 0, reason: 'locked' }, fault = (cause: string) => ({ result: 'fault', cause }), told = (r: { effects: { kind: string }[] }, ...wanted: string[]) => r.effects.filter(e => wanted.includes(e.kind))
const total = (s: NetworksState) => BigInt(s.cycles) * 1000n + BigInt(s.cyclesRemainder)

describe('the days', () => {
  // @spec ECO-DAY-003, ECO-DAY-006, ECO-DAY-007
  test('Daily starts once, at any hour of the week, and deals five goals at once', () => {
    for (const number of [0, 1, 5000, DAY, WEEK - 1, WEEK]) {
      const s = fresh('computer.1'), r = play([begin(number)], s).state
      expect((r.tick + number + r.daily!.shift!) % WEEK).toBe(0); expect(r.daily!.shift).toBeLessThan(WEEK)
      expect(kinds(r)).toEqual(['parts', 'overclocks', 'projects', 'steps', 'spend']); expect(r.daily).toMatchObject({ done: 0, next: 5, prizes: [] })
    }
  })
  // @spec ECO-DAY-004
  test('it cannot start before Computer, twice, or with more than a week to go', () => {
    expect(attempt([begin(9)], fresh(BEFORE))).toEqual(refused); expect(ask(fresh(BEFORE), { kind: 'startDaily', number: 9 })).toEqual({ allowed: false, reason: 'locked' })
    expect(ask(fresh('computer.1'), { kind: 'startDaily', number: 9 })).toMatchObject({ allowed: true })
    expect(attempt([begin(9)], at('computer.1'))).toEqual(refused); expect(attempt([begin(WEEK + 1)], fresh('computer.1'))).toEqual(fault('malformed')); expect(attempt([begin(-1)], fresh('computer.1')).result).toBe('fault')
  })
  // @spec ECO-DAY-005, ECO-DAY-006
  test('a day turns after 86,400 machine seconds, also far beyond what an absence pays', () => {
    const s = at('computer.1', { goals: [goal('tasks', 10, 3)] }), one = { ...s, daily: { ...s.daily!, shift: left(s, 60) } }
    expect(kinds(play([wait(59)], one).state)).toEqual(['tasks']); const now = play([wait(60)], one).state; expect(kinds(now)).toEqual(['parts', 'overclocks', 'projects', 'steps', 'spend'])
    // The goals of the next days go on with the kinds that follow. Jobs are not open yet.
    expect(kinds(play([wait(60), wait(DAY - 1)], one).state)).toEqual(kinds(now))
    expect(kinds(play([gone(60 + DAY)], one).state)).toEqual(['upgrades', 'operations', 'parts', 'overclocks', 'projects'])
    expect(kinds(play([gone(60 + 2 * DAY)], one).state)).toEqual(['steps', 'spend', 'upgrades', 'operations', 'parts'])
  })
})

describe('the goals', () => {
  // @spec ECO-DAY-007, ECO-DAY-008
  test('only what the machine can do is on offer', () => {
    const all = (s: NetworksState) => { const seen = new Set<string>(); let now = play([begin(WEEK)], s).state; for (let i = 0; i < 30; i++) { kinds(now).forEach(k => seen.add(k)); const next = attempt([swap(kinds(now)[i % kinds(now).length]!)], now); if (next.result === 'complete') now = next.state } return [...seen].sort() }
    const early = ['operations', 'overclocks', 'parts', 'projects', 'spend', 'steps', 'upgrades']
    expect(all(fresh('computer.1'))).toEqual(early); expect(all(fresh('computeGrid.1'))).toEqual([...early, 'tasks'].sort())
    const mates = { companions: [{ item: 'dynamo', lessons: 0 }, { item: 'echo', lessons: 0 }] }, posts = { ...mates, outposts: [E.post('orbit', 'echo')] }
    expect(all(fresh('generalIntelligence.1', { ...mates }))).toContain('companions')
    expect(all(fresh('lunarGrid.1', posts))).toEqual([...early, 'climbs', 'companions', 'tasks'].sort()); expect(all(fresh('lunarGrid.1', { ...posts, outposts: [] }))).not.toContain('climbs')
    // After the last step neither steps nor companions are asked for.
    expect(all(fresh(LAST, posts))).toEqual(early.filter(k => k !== 'steps').concat('climbs', 'tasks').sort())
    // Ten projects need ten levels that are left.
    const studied = list.research.map(r => N.done(r.feature, r.limit < 1000 ? r.limit : 1, 1)); expect(all(fresh('computer.1', { research: studied })).includes('projects')).toBe(list.research.some(r => r.limit >= 1000 && ['logicGate', 'register', 'adder', 'processor', 'computer'].includes(r.from)))
  })
  // @spec ECO-DAY-009
  test('the amount is that of the last step reached, and of four hours for Cycles and Operations', () => {
    const need = (step: string, item: DailyKind, changes: Partial<NetworksState> = {}) => { const next = rules.kinds.findIndex(k => k.item === item), s = fresh(step, changes); return play([begin(9)], { ...s, daily: { ...s.daily!, next } }).state.daily!.goals[0] }
    expect(need('computer.1', 'projects')).toEqual(goal('projects', 10)); expect(need('planetaryComputer.5', 'projects')).toEqual(goal('projects', 10)); expect(need('orbitalComputer.1', 'projects')).toEqual(goal('projects', 50))
    const s = fresh('computer.1', { cores: '500', memory: '500' }), { away } = N.present(s, list)
    expect(need('computer.1', 'spend', { cores: '500', memory: '500' })!.need).toBe(String(BigInt(away.rates.cyclesMilli) * 14_400n)); expect(need('computer.1', 'operations', { cores: '500', memory: '500' })!.need).toBe(String(BigInt(away.rates.operationsMilli) * 14_400n))
  })
  // @spec ECO-DAY-010, ECO-DAY-011
  test('everything that its kind names counts, by hand or not, and what was not paid for does not', () => {
    const after = (item: DailyKind, events: Parameters<typeof play>[0], changes: Partial<NetworksState> = {}, step = 'computer.1') => BigInt(play(events, at(step, { goals: [goal(item, 10n ** 200n)] }, { cycles: '9'.repeat(150), ...changes })).state.daily!.goals[0]!.done)
    const s = at('computer.1', {}, { cycles: '9'.repeat(150) }), price = (item: string, levels: number) => N.buying(s, item, levels, list).price
    expect(after('parts', [N.take('core', 7, price('core', 7))])).toBe(7000n); expect(after('spend', [N.take('core', 7, price('core', 7))])).toBe(BigInt(price('core', 7)) * 1000n)
    const upgrade = list.upgrades[0]!.item; expect(after('upgrades', [N.take(upgrade, 3, price(upgrade, 3))])).toBe(3000n); expect(after('parts', [N.take(upgrade, 3, price(upgrade, 3))])).toBe(0n)
    // Full crates gives parts on top, which do not count.
    const crates = T.list.find(k => k.effects.some(e => e.raises === 'freeParts'))!.item, skills = T.knows(crates), rich = at(LAST, { goals: [goal('parts', 1000)] }, { skills, cycles: '9'.repeat(900) }), cost = N.ask(rich, { kind: 'buy', item: 'core', levels: '100' }, list) as { price: string; free: string }
    expect(Number(cost.free)).toBeGreaterThan(0); expect(play([N.take('core', 100, cost.price)], rich).state.daily!.goals[0]!.done).toBe('100000')
    expect(after('overclocks', [boost()])).toBe(1000n); const made = BigInt(N.present(s, list).rates.operationsMilli); expect(after('operations', [wait(25)])).toBe(made * 25n)
    const job = { jobs: [{ startId: 'j', feature: 'parallelism', level: 1, dueTick: s.tick + 5, paid: '5', bonusBps: 1 }] }; expect(after('projects', [wait(5)], job)).toBe(1000n)
    const task = { tasks: { ...N.idle, running: [{ item: list.tasks.kinds[0]!.item, startId: 't', seconds: 5, size: '5', done: '0', pay: '5' }] } }; expect(after('tasks', [wait(5)], task, 'computeGrid.1')).toBe(1000n)
  })
  // @spec ECO-DAY-012
  test('a finished goal pays ten minutes of income at once and counts for the week', () => {
    const s = at('computer.1', { done: 7, goals: [goal('parts', 100, 99), goal('overclocks', 5, 4)] }, { cycles: '9'.repeat(40), cores: '900', memory: '900' }), pays = BigInt(worth(s).pays)
    expect(pays).toBe(BigInt(N.present(s, list).away.rates.cyclesMilli) * 600n)
    const r = play([boost()], s), [done] = told(r, 'goalFinished'); expect(done).toMatchObject({ targetId: 'overclocks', level: 8, sourceId: `daily.${s.tick}` }); expect(total(r.state) - total(s)).toBe(pays); expect((done as { cyclesMilli?: string }).cyclesMilli).toBe(String(pays))
    expect(r.state.daily).toMatchObject({ done: 8, goals: [goal('parts', 100, 99), goal('overclocks', 5, 5)] })
    // It pays once, whatever follows.
    expect(told(play([boost(), boost(list.boost.cooldown), boost(list.boost.cooldown)], s), 'goalFinished')).toHaveLength(1)
  })
  // @spec ECO-DAY-012, ECO-DAY-015
  test('a goal finished in the last second of a day or week still counts for it', () => {
    const ready = (week: boolean) => { const s = at('computer.1', { done: 4, goals: [goal('projects', 10, 9)] }, { jobs: [{ startId: 'j', feature: 'parallelism', level: 1, dueTick: T.still('computer.1').tick + 60, paid: '5', bonusBps: 1 }] }); return { ...s, daily: { ...s.daily!, shift: left(s, 60, week) } } }
    const day = play([wait(60)], ready(false)); expect(day.state.daily).toMatchObject({ done: 5, prizes: [{ at: 5 }] }); expect(kinds(day.state)).toHaveLength(5)
    const week = play([wait(60)], ready(true)); expect(told(week, 'goalFinished', 'prize')).toMatchObject([{ kind: 'goalFinished', level: 5 }, { kind: 'prize', level: 5, sourceId: `daily.${week.state.tick}` }]); expect(week.state.daily).toMatchObject({ done: 0, prizes: [] })
  })
  // @spec ECO-DAY-016
  test('a swap brings the next kind in turn to the same place, as often as the player likes', () => {
    const s = play([begin(WEEK)], fresh('computer.1')).state
    const once = play([swap('overclocks')], s).state; expect(kinds(once)).toEqual(['parts', 'upgrades', 'projects', 'steps', 'spend']); expect(once.cycles).toBe(s.cycles)
    expect(kinds(play([swap('overclocks'), swap('upgrades'), swap('operations')], s).state)).toEqual(['parts', 'overclocks', 'projects', 'steps', 'spend'])
    expect(attempt([swap('tasks')], s)).toEqual(refused); expect(attempt([swap('parts')], at('computer.1', { goals: [goal('parts', 9, 9)] }))).toEqual(refused); expect(attempt([act({ kind: 'swapGoal', item: 'naps' as DailyKind })], s)).toEqual(fault('malformed'))
    const few = edited(c => { c.daily!.kinds = c.daily!.kinds.slice(0, 5) }); const end = { ...s, daily: { ...s.daily!, next: 0 } }; expect(attempt([swap('parts')], end, few)).toEqual(refused); expect(ask(end, { kind: 'swapGoal', item: 'parts' }, few)).toEqual({ allowed: false, reason: 'locked' })
  })
})

describe('the prizes', () => {
  // @spec ECO-DAY-013, ECO-DAY-014, ECO-DAY-018
  test('each prize is fixed when its goal is finished and paid once when it is opened', () => {
    for (const prize of rules.prizes) {
      const s = at('neuralNetwork.3', { done: prize.at - 1, goals: [goal('overclocks', 5, 4)] }, { cores: '900', memory: '900' }), now = worth(s).prizes.find(p => p.at === prize.at)!, rung = T.rung('neuralNetwork.3')
      expect(now).toEqual(prize.seconds ? { at: prize.at, cycles: String(BigInt(worth(s).pays) * BigInt(prize.seconds / 600)) } : { at: prize.at, insights: prize.steps! * rung.insights })
      const waits = play([boost()], s).state; expect(waits.daily!.prizes).toEqual([now]); expect(waits.insights).toBe(s.insights)
      // More parts change nothing that waits.
      const later = { ...waits, cores: '90000' }, quote = ask(later, { kind: 'openPrize', number: prize.at }); expect(quote).toMatchObject({ allowed: true, ...(prize.seconds ? { gift: now.cycles } : { insights: now.insights }) })
      const r = play([open(prize.at)], later); expect(told(r, 'prize')).toMatchObject([{ targetId: 'daily', level: prize.at }]); expect(total(r.state) - total(later)).toBe(BigInt(now.cycles ?? 0)); expect(r.state.insights - later.insights).toBe(now.insights ?? 0)
      expect(r.state.daily!.prizes).toEqual([]); expect(attempt([open(prize.at)], r.state)).toEqual(refused); expect(r.state.paidInsights).toEqual(later.paidInsights)
    }
    expect(attempt([open(0)], at('computer.1'))).toEqual(fault('malformed'))
  })
  // @spec ECO-DAY-015
  test('a new week pays what nobody opened', () => {
    const prizes = [{ at: 1, cycles: '5000' }, { at: 20, insights: 9 }], s = at('computer.1', { done: 21, prizes, goals: [goal('parts', 100, 20)] }), ends = { ...s, daily: { ...s.daily!, shift: left(s, 30, true) } }, r = play([gone(40)], ends)
    expect(told(r, 'prize')).toMatchObject([{ level: 1, cyclesMilli: '5000', tick: s.tick + 30 }, { level: 20, insights: 9 }]); expect(r.state.daily).toMatchObject({ done: 0, prizes: [] }); expect(r.state.insights).toBe(s.insights + 9)
    expect(play([wait(30)], { ...s, daily: { ...s.daily!, shift: left(s, 30) } }).state.daily).toMatchObject({ done: 21, prizes })
  })
  // @spec ECO-DAY-017
  test('a week in one piece and in many ends the same', () => {
    const s = at('computeGrid.1', { goals: [goal('operations', 90), goal('tasks', 2)], done: 3 }, { cores: '900', memory: '900' }), ready = { ...s, daily: { ...s.daily!, shift: left(s, 500, true) } }
    const whole = play([gone(3000)], ready), parts = play([7, 93, 399, 1, 500, 2000].map(n => gone(n)), ready); expect(canonical(parts.state)).toBe(canonical(whole.state)); expect(told(whole, 'goalFinished').length).toBeGreaterThan(0)
  })
})


// @spec ECO-PERF-013
test.skipIf(beyondOracle)('twenty-four hours alone with Daily are evaluated within 200 milliseconds', () => {
  const s = { ...T.alone(), stateVersion: 11, daily: play([begin(WEEK - 3600)], fresh(LAST, { companions: T.alone().companions!, outposts: T.alone().outposts! })).state.daily! }, started = { ...s, daily: { ...s.daily, shift: left(s, 3600) } }
  const took = Array.from({ length: 5 }, () => { const t = performance.now(), r = T.entire([gone(DAY)], started, list); return { ms: performance.now() - t, r } }); expect(took[0]!.r.result).toBe('complete'); expect(took[0]!.r.state.daily.done).toBeGreaterThan(0); expect(Math.min(...took.map(t => t.ms))).toBeLessThan(200)
})

describe('the list', () => {
  // @spec ECO-DAY-002
  test('a list of goals that cannot be is turned down', () => {
    const wrong = (edit: (d: NonNullable<NetworksCatalog['daily']>) => void) => expect(attempt([wait(1)], at('computer.1'), edited(c => edit(c.daily!)))).toEqual(fault('malformed'))
    expect(attempt([wait(1)], at('computer.1'))).toMatchObject({ result: 'complete' })
    wrong(d => { d.goals = 0 }); wrong(d => { d.pays = 0 }); wrong(d => { d.from = 'computer.9' }); wrong(d => { d.kinds = [] }); wrong(d => { d.kinds.push(structuredClone(d.kinds[0]!)) }); wrong(d => { d.kinds[0]!.amounts = [] }); wrong(d => { d.kinds[0]!.amounts[0]!.count = 0 })
    wrong(d => { d.kinds[2]!.amounts.reverse() }); wrong(d => { d.kinds[3]!.until = 'computer.1' }); wrong(d => { d.kinds[0]!.amounts[0] = { from: 'computer.1', seconds: 60 } }); wrong(d => { d.kinds[4]!.amounts[0] = { from: 'computer.1', count: 60 } }); wrong(d => { d.kinds[0]!.item = 'naps' as DailyKind })
    wrong(d => { d.prizes.reverse() }); wrong(d => { d.prizes[0] = { at: 1 } }); wrong(d => { d.prizes[0]!.steps = 1 }); wrong(d => { d.prizes[0]!.at = 0 })
    expect(attempt([wait(1)], at('computer.1'), edited(c => { delete c.daily }))).toEqual(fault('malformed')); expect(N.attempt([wait(1)], { catalog: { ...shipped('perks.2'), daily: rules } })).toEqual(fault('malformed'))
  })
  // @spec ECO-DAY-019
  test('a state of Daily that cannot be is turned down', () => {
    const wrong = (daily: Partial<Daily>) => expect(attempt([wait(1)], at('computer.1', daily)), JSON.stringify(daily)).toEqual(fault('invalidState')), prize = { at: 1, cycles: '5' }
    wrong({ goals: [goal('parts', 0)] }); wrong({ goals: [goal('parts', 5, 6)] }); wrong({ goals: [goal('parts', 5), goal('parts', 6)] }); wrong({ next: 10 }); wrong({ shift: WEEK })
    wrong({ prizes: [prize] }); wrong({ done: 5, prizes: [{ at: 1 }] }); wrong({ done: 5, prizes: [{ ...prize, insights: 1 }] }); wrong({ done: 5, prizes: [{ at: 5, cycles: '5' }, prize] })
    const early = fresh('computer.1'); expect(attempt([wait(1)], { ...early, daily: { ...early.daily!, done: 1 } })).toEqual(fault('invalidState')); const { daily: _, ...none } = early; expect(attempt([wait(1)], none as NetworksState)).toEqual(fault('invalidState'))
    expect(N.attempt([wait(1)], { catalog: shipped('perks.2'), state: { ...none, stateVersion: 10, daily: early.daily! } as NetworksState })).toEqual(fault('invalidState'))
  })
  // @spec ECO-DAY-021
  test.skipIf(beyondOracle)('the engine still returns the published bytes of perks.1', () => {
    const published = file('engine/corpus/perks-1.json'); expect(createHash('sha256').update(published).digest('hex')).toBe('8e57bcefd38d3211ba776eb587411b23d50d75b967f1c45fbc3c128f1eed536c')
    for (const c of JSON.parse(published) as { name: string; call: 'evaluate' | 'quote'; input: string; output: string }[]) expect(text(engine[c.call](bytes(c.input))), c.name).toBe(c.output)
  })
  // @spec ECO-DAY-022, ECO-DAY-023
  test('a save that moves keeps everything and begins without goals', () => {
    const s = T.at('neuralNetwork.3', { insights: 5000, skills: T.knows('dense', 'masks') }), r = play([wait(0)], s), { daily, stateVersion, ...now } = r.state, { stateVersion: __, ...was } = s
    expect(daily).toEqual({ done: 0, goals: [], next: 0, prizes: [] }); expect(stateVersion).toBe(11); expect(now).toEqual(was); expect(r.effects).toEqual([])
    const five = N.at('neuralNetwork.3'), moved = play([wait(0)], five as NetworksState).state, tree = N.play([wait(0)], { catalog: shipped('perks.2'), state: five as NetworksState }).state, { daily: d, ...rest } = moved
    expect(d).toEqual(daily); expect({ ...rest, stateVersion: 10, unlocks: [] }).toEqual({ ...tree, unlocks: [] })
  })
  // @spec ECO-DAY-001
  test('daily.1 is perks.2 with the goals and prizes of the design', () => {
    const section = file('docs/intent/economy/economy-design.md').split('\n## Daily\n')[1]!.split('\n## ')[0]!, rows = section.split('\n').filter(l => l.startsWith('| ')).map(l => l.split('|').slice(1, -1).map(x => x.trim()))
    const id = (title: string) => title[0]!.toLowerCase() + title.slice(1).replace(/ (\w)/g, (_, c: string) => c.toUpperCase()), step = (t: string) => `${id(t.replace(/ I$/, ''))}.1`, items: Record<string, DailyKind> = { Overclock: 'overclocks', Jobs: 'tasks', Outposts: 'climbs' }
    const names = rows.filter(r => r.length === 4 && /^From /.test(r[3]!)).map(([name, , amount, offer]) => {
      const [, from, until] = offer!.match(/^From (.+? I)( until the last step)?$/)!, first = amount!.split(', ')[0]!, more = amount!.match(/, from (.+? I) (\d+)$/), timed = first.match(/^(\d+) hours/)
      return { item: items[name!] ?? id(name!) as DailyKind, name, amounts: [{ from: step(from!), ...(timed ? { seconds: Number(timed[1]) * 3600 } : { count: Number(first) }) }, ...(more ? [{ from: step(more[1]!), count: Number(more[2]) }] : [])], ...(until ? { until: LAST } : {}) }
    })
    expect(rules.kinds).toEqual(names); expect(names).toHaveLength(10)
    const head = rows.find(r => r[0] === 'Goals finished in the week')!, prize = rows.find(r => r[0] === 'Prize')!
    expect(rules.prizes).toEqual(head.slice(1).map((n, i) => { const [count, unit] = prize[i + 1]!.split(' '); return { at: Number(n), ...(unit!.startsWith('hour') ? { seconds: Number(count) * 3600 } : { steps: Number(count) }) } }))
    expect(section).toContain('opens with Computer I, has five goals a day, and a goal pays 10 minutes'); expect(rules).toMatchObject({ from: 'computer.1', goals: 5, pays: 600 })
    const { daily: _, ...rest } = structuredClone(list), was = shipped('perks.2'); expect(rest.minimumBuild).toBeGreaterThan(was.minimumBuild); expect(rest).toEqual({ ...was, catalogId: 'daily.1', ruleVersion: 11, stateVersion: 11, minimumBuild: rest.minimumBuild })
    expect(file('engine/catalogs/daily.1.json')).toBe(canonical(list))
  })
})
