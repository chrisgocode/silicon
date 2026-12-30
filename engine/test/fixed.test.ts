import { createHash } from 'node:crypto'
import { readFileSync } from 'node:fs'
import { URL, fileURLToPath } from 'node:url'
import { describe, expect, test } from 'vitest'
import type { NetworksCatalog, NetworksState } from '../src/index'
import * as D from './designs-support'
import { after, at, attempt, edited, fixed, goalOf, play, present, shipped } from './fixed-support'
import * as M from './machines-support'
import * as K from './skills-support'
import * as N from './networks-support'
import { ask, begin, boost, built, done, gone, idle, knows, learn, own, planOn, rich, steps, take, wait } from './networks-support'
import { beyondOracle, bytes, canonical, engine, foundation, machine, parse, text } from './support'

const file = (path: string) => fileURLToPath(new URL(`../../${path}`, import.meta.url))
const fault = (cause: string) => ({ result: 'fault', cause }), before = (operations: string) => String(BigInt(operations) - 1n), rung = (id: string) => steps(fixed).find(s => s.id === id)!
const large = { cores: '5000', memory: '4000', supplies: '3000', links: '2000' }, PARTS = ['cores', 'memory', 'supplies', 'links'] as const
const items = (c = fixed) => [...c.parts, ...c.upgrades, ...c.designs].map(x => x.item)
/** Every price that a machine is quoted, or would be if it had the parts a design needs. */
const prices = (s: NetworksState, c = fixed) => {
  const rich_ = { ...s, cycles: '9'.repeat(230) }, price = (action: Parameters<typeof ask>[1]) => { const q = ask(rich_, action, c); return 'price' in q ? [[(action as { item: string }).item, q.price]] : [] }
  return Object.fromEntries([...items(c).flatMap(item => price({ kind: 'buy', item, levels: '1' })), ...c.research.flatMap(p => price({ kind: 'startResearch', item: p.feature }))]) as Record<string, string>
}

describe('rule version 6', () => {
  // @spec ECO-VER-025
  test('a stage that changes prices, or a price level, is refused', () => {
    expect(attempt([wait(1)])).toMatchObject({ result: 'complete' })
    for (const prices of [0, 2, 80]) expect(attempt([wait(1)], { catalog: edited(c => { c.stages[4]!.prices = prices }) }), String(prices)).toEqual(fault('malformed'))
    const risen = at('server', { priceLevel: '80' })
    expect(attempt([wait(1)], { state: risen })).toEqual(fault('invalidState')); expect(ask(risen, { kind: 'overclock' }, fixed)).toEqual(fault('invalidState'))
  })
  // @spec ECO-VER-026
  test('a new machine starts as before', () => {
    expect(after([])).toEqual({ ...N.after([]), stateVersion: 6 })
  })
  // @spec ECO-VER-028
  test.skipIf(beyondOracle)('the engine still returns the published bytes of all earlier catalogs', () => {
    // The digests of networks-1 are pinned here. Those of older lists stand in networks.test.ts.
    const published = readFileSync(file('engine/corpus/networks-1.json'), 'utf8')
    expect(createHash('sha256').update(published).digest('hex')).toBe('5213cb48aeeb1e348155c355ba9052a6b1665b46e198241783d3caeb0230223a')
    for (const c of JSON.parse(published) as { name: string; call: 'evaluate' | 'quote'; input: string; output: string }[]) expect(text(engine[c.call](bytes(c.input))), c.name).toBe(c.output)
  })
  // @spec ECO-VER-029
  test('a save cannot go back, and a quote never moves an older one', () => {
    for (const catalog of [foundation, M.machines, D.designs, K.skills, N.networks]) expect(attempt([wait(1)], { state: at('register'), catalog: catalog as never })).toEqual(fault('versionMismatch'))
    expect(ask(at('register'), { kind: 'overclock' }, fixed)).toMatchObject({ allowed: true })
    for (const old of [machine(), M.at('register'), D.at('register'), K.at('register'), N.at('register')]) expect(ask(old as never, { kind: 'overclock' }, fixed)).toEqual(fault('versionMismatch'))
  })
})

describe('the published list', () => {
  const section = readFileSync(file('docs/intent/economy/economy-design.md'), 'utf8').split('## Fixed prices\n')[1]!.split('\n## ')[0]!
  /** Every table whose first line starts like this, without its first two lines. */
  const table = (first: string) => section.split('\n\n').map(t => t.split('\n').filter(l => l.startsWith('| ')).map(l => l.split('|').slice(1, -1).map(c => c.trim()))).find(t => t[0]?.join('|').startsWith(first))!.slice(1)
  const amount = (t: string) => { const m = t.match(/^(?:([\d.]+) × )?10\^(\d+)$/); if (!m) return t.replaceAll(',', ''); const [whole = '1', part = ''] = (m[1] ?? '1').split('.'); return String(BigInt(whole + part) * 10n ** BigInt(Number(m[2]) - part.length)) }
  const title = (f?: string) => f === undefined ? 'The start' : f[0]!.toUpperCase() + f.slice(1).replace(/[A-Z]/, m => ` ${m}`), PART: Record<string, string> = { cores: 'core', memory: 'memory', supplies: 'supply', links: 'link' }
  // @spec ECO-VER-027
  test('it is networks.1 with the tables of the design, and nothing else', () => {
    const raw = readFileSync(file('engine/catalogs/networks.2.json'), 'utf8'), want = shipped('networks.1')
    expect(raw).toBe(canonical(fixed))
    Object.assign(want, { catalogId: 'networks.2', ruleVersion: 6, stateVersion: 6, minimumBuild: 30_000_026 })
    const goals = table('Stage|Speed')
    expect(goals.map(r => r[0])).toEqual(want.stages.map(s => title(s.feature)))
    want.stages.forEach((s, i) => { const [, speed, first, ...more] = goals[i]!; Object.assign(s, { speed: Number(speed), prices: 1, operations: amount(first!) }); s.steps.forEach((x, k) => { x.operations = amount(more[k]!) }) })
    want.challenges[0]!.operations = amount(section.match(/The First Thought needs (.+?) Operations/)![1]!)
    want.parts[3]!.rate = Number(amount(section.match(/One link makes (.+?) Operations per second/)![1]!))
    const upgrades = table('Upgrade|From')
    expect(upgrades.map(r => r.slice(0, 2))).toEqual(want.upgrades.map(u => [u.name, title(u.from)]))
    want.upgrades.forEach((u, i) => Object.assign(u, { baseCost: amount(upgrades[i]![2]!), bonus: Number(amount(upgrades[i]![3]!)) }))
    expect(section).toContain('Load balancing ends at 960 levels'); want.upgrades.find(u => u.item === 'balancing')!.limit = 960
    want.designs = table('Design|From').map(([name, from, needs, price, bonus]) => {
      const d = want.designs.find(d => d.name === name)!, each = bonus!.split(' and '), opens = [undefined, ...want.stages.map(s => s.feature)].find(f => title(f) === from)
      return {
        ...d, ...(opens ? { from: opens } : {}), baseCost: amount(price!), needs: needs!.split(', ').map(n => { const at = n.lastIndexOf(' '); return { item: PART[n.slice(at + 1)] as 'core', count: amount(n.slice(0, at)) } }),
        effects: d.effects.map((e, i) => { const [, points, every, most] = each[i]!.match(/^([\d,]+)(?: for every ([\d,]+)?.*?(?:, at most ([\d,]+))?)?$/)!; return { ...e, bonus: Number(amount(points!)), ...(e.grows ? { grows: { ...e.grows, every: Number(amount(every ?? '1')), ...(most ? { most: Number(amount(most)) } : {}) } } : {}) } })
      }
    })
    const projects = table('Project|From')
    expect(projects.map(r => r.slice(0, 2))).toEqual(want.research.map(p => [p.name, title(p.from)]))
    want.research.forEach((p, i) => { p.baseCost = amount(projects[i]![2]!) })
    for (const [name, was, is] of table('Skill or Breakthrough')) {
      const { effects } = [...want.tree.flatMap(b => b.places.flat()), ...want.breakthroughs].find(x => x.name === name)!, numbers = (t: string) => t.split(' and ').map(n => Number(amount(n)))
      expect(effects.map(e => e.bonus), name).toEqual(numbers(was!)); effects.forEach((e, i) => { e.bonus = numbers(is!)[i]! })
      expect(numbers(is!).every((n, i) => n >= numbers(was!)[i]!), name).toBe(true)
    }
    expect(fixed).toEqual(want)
  })
  // @spec ECO-VER-027
  test('nothing in it is weaker, and designs stand in the order of their prices', () => {
    const old = shipped('networks.1'), list = fixed.designs.map(d => BigInt(d.baseCost))
    for (const kind of ['upgrades', 'designs', 'research', 'breakthroughs'] as const) for (const was of old[kind] as { name: string; bonus?: number; bonusBps?: number; effects?: { bonus: number; grows?: { every: number; most?: number } }[] }[]) {
      const is = (fixed[kind] as (typeof was)[]).find(x => x.name === was.name)!
      expect(is.bonus ?? is.bonusBps ?? 0, was.name).toBeGreaterThanOrEqual(was.bonus ?? was.bonusBps ?? 0)
      was.effects?.forEach((e, i) => { const now = is.effects![i]!; expect(now.bonus / (now.grows?.every ?? 1), was.name).toBeGreaterThanOrEqual(e.bonus / (e.grows?.every ?? 1)); expect(now.grows?.most ?? Infinity, was.name).toBeGreaterThanOrEqual(e.grows?.most ?? Infinity) })
    }
    expect(list.every((p, i) => !i || p >= list[i - 1]!)).toBe(true)
  })
})

describe('what a stage does', () => {
  // @spec ECO-STAGE-014, ECO-COST-006
  test.each(N.names.slice(1))('%s makes the machine ten times as fast and changes no price', stage => {
    const from = N.names[N.names.indexOf(stage) - 1]!, s = at(from, { ...large, links: '0', cycles: '12345', cyclesRemainder: 6, operations: before(goalOf(stage).operations), upgrades: [own('clock', 3)], research: [done('parallelism', 2)], plan: { order: ['parallelism'], ceiling: '77' }, steps: steps(fixed).findIndex(x => x.id === `${stage}.1`) })
    s.challengesDone = ['firstThought']
    const quiet = after([wait(1)], { state: { ...s, operations: '1', goal: { feature: stage, operations: goalOf(stage).operations } } }), r = play([wait(1)], { state: s })
    expect(r.effects.filter(e => e.kind === 'unlock').map(e => e.targetId)).toEqual([stage])
    expect(r.state).toMatchObject({ speed: String(BigInt(s.speed) * 10n), priceLevel: '1', cycles: quiet.cycles, cyclesRemainder: quiet.cyclesRemainder, plan: s.plan })
    const was = prices(s), is = prices(r.state)
    expect(Object.keys(was).length).toBeGreaterThanOrEqual(5)
    for (const [item, price] of Object.entries(was)) if (!(item === 'supply' && stage === 'adder')) expect(is[item], item).toBe(price)
  })
  // @spec ECO-STAGE-014
  test('a running job and its pay stay as they are', () => {
    const running = [{ item: 'weather', startId: 'a', seconds: 3600, size: '9'.repeat(80), done: '5', pay: '777' }], s = at('edgeNetwork', { ...large, operations: before(goalOf('computeGrid').operations), tasks: { ...idle, running } })
    const r = after([wait(1)], { state: s })
    expect(r.unlocks.at(-1)!.feature).toBe('computeGrid'); expect(r.tasks.running[0]).toMatchObject({ size: running[0]!.size, pay: '777' })
  })
})

describe('a later list with fixed prices', () => {
  const later = edited(c => { c.catalogId = 'networks.3'; c.stages[7]!.operations = String(BigInt(c.stages[7]!.operations) * 3n) })
  // @spec ECO-GOAL-008
  test('a goal that rose keeps the share of the way and nothing else moves', () => {
    const s = at('server', { ...large, links: '0', operations: '1234567', opsRemainder: 891, cycles: '55', plan: { order: ['cooling'], ceiling: '9' }, jobs: [{ startId: 'j', feature: 'cooling', level: 1, dueTick: 900, paid: '5', bonusBps: 500 }] }), r = play([], { state: s, catalog: later })
    expect(r.effects).toEqual([])
    expect(r.state).toEqual({ ...s, operations: '3703703', opsRemainder: 673, goal: goalOf('supercomputer', later) })
    expect(prices(s, later)).toEqual(prices(r.state, later))
    // It happens once.
    expect(after([], { state: r.state, catalog: later })).toEqual(r.state)
  })
  // @spec ECO-GOAL-008
  test('it is rounded up, and a goal that came down changes nothing', () => {
    const c = edited(c => { c.stages[7]!.operations = String(BigInt(c.stages[7]!.operations) + 1n) }), s = at('server', { operations: '5', opsRemainder: 0 })
    expect(after([], { state: s, catalog: c })).toMatchObject({ operations: '5', opsRemainder: 1 })
    expect(after([], { state: s, catalog: edited(c => { c.stages[7]!.operations = rung('server.5').operations + '0' }) })).toMatchObject({ operations: '5', opsRemainder: 0 })
  })
})

describe('moving a save to rule 6', () => {
  const old = (stage: string, changes: Partial<NetworksState> = {}) => N.at(stage, { ...large, links: N.names.indexOf(stage) > 7 ? '2000' : '0', ...changes })
  // @spec ECO-MOVE-037, ECO-MOVE-043
  test('the worked example of the design', () => {
    const s = N.at('processor', { cores: '200', memory: '150', supplies: '100', operations: '10000000000', cycles: '5' })
    expect([s.speed, s.priceLevel]).toEqual(['100000', '51200'])
    expect(N.buying(s, 'clock').price).toBe('76800000')
    const r = play([], { state: s })
    expect(r.state).toMatchObject({ stateVersion: 6, speed: '1000', priceLevel: '1', cores: '400000', memory: '300000', supplies: '200000', operations: '400000000000', cycles: '400000000000', goal: goalOf('computer') })
    expect(prices(r.state).clock).toBe('12000')
    expect(r.effects.map(e => [e.kind, e.targetId])).toEqual([['fixedPrices', 'computer'], ['steps', 'processor']])
  })
  // @spec ECO-MOVE-037, ECO-MOVE-038
  test.each(N.names)('at %s it becomes no weaker and gets the prices of a new machine', stage => {
    const s = old(stage, { upgrades: [own('clock', 9)], challengesDone: ['firstThought'] }), r = after([], { state: s }), was = N.present(s), is = present(r)
    expect(r.priceLevel).toBe('1'); expect(prices({ ...r, cores: '7', memory: '7' }).core).toBe(prices(at(undefined, { cores: '7', memory: '7' })).core)
    for (const [a, b] of [[was.rates.operationsMilli, is.rates.operationsMilli], [was.rates.cyclesMilli, is.rates.cyclesMilli], [was.away.rates.cyclesMilli, is.away.rates.cyclesMilli]]) expect(BigInt(b!)).toBeGreaterThan(BigInt(a!))
    expect(is.away.seconds).toBeGreaterThanOrEqual(was.away.seconds)
  })
  // @spec ECO-MOVE-037, ECO-MOVE-038
  test('a speed that is more than the stages give stays, and parts still grow twentyfold', () => {
    const r = after([], { state: old('adder', { speed: '1000001', priceLevel: '2', supplies: '3000' }) })
    expect(r).toMatchObject({ speed: '500001', cores: '200000', memory: '160000', supplies: '120000' })
  })
  // @spec ECO-MOVE-039
  test('it stands on its next step, however far it has come', () => {
    const { steps: count } = N.at('server'), s = old('server', { steps: count + 1 }), r = play([], { state: s })
    expect(r.state).toMatchObject({ operations: rung('server.3').operations, steps: count + 2 })
    const beyond = '9'.repeat(43)
    expect(after([], { state: { ...s, operations: beyond } }).operations).toBe(beyond)
    // After the last step they grow with the goal of the last stage.
    const all = steps(fixed), end = N.goalOf('neuralNetwork').operations, done_ = { steps: all.length, challengesDone: ['firstThought'] }, last = all.at(-1)!.operations
    expect(after([], { state: old('neuralNetwork', { ...done_, operations: end }) }).operations).toBe(last)
    const far = `${N.steps().at(-1)!.operations}000000000000`
    expect(after([], { state: old('neuralNetwork', { ...done_, operations: far }) }).operations).toBe(String([BigInt(far), BigInt(last), BigInt(far) * BigInt(goalOf('neuralNetwork').operations) / BigInt(end)].reduce((a, b) => a > b ? a : b)))
  })
  // @spec ECO-MOVE-040
  test('Cycles cover the step, and what runs goes on', () => {
    const s = old('computeGrid', { cycles: '7', plan: { order: ['cooling'], ceiling: '5' }, jobs: [{ startId: 'j', feature: 'cooling', level: 1, dueTick: 900, paid: '5', bonusBps: 500 }], boost: { startId: 'b', endTick: 99, cyclesBps: 990_000, opsBps: 990_000 }, tasks: { ...idle, running: [{ item: 'weather', startId: 'a', seconds: 3600, size: '99999', done: '5', pay: '777' }] }, skills: knows('dense', 'labs'), away: { used: 6, allowance: 7000 }, challenge: { item: 'firstThought', goal: '999', done: '3' } }), r = after([], { state: s })
    expect(r.cycles).toBe(r.operations); expect(r.plan).toEqual({ order: ['cooling'], ceiling: r.cycles })
    expect(r).toMatchObject({ jobs: s.jobs, boost: s.boost, tasks: s.tasks, away: s.away, challenge: s.challenge, tick: 0 })
    expect(after([], { state: { ...s, cycles: rich, plan: { order: ['cooling'], ceiling: '9'.repeat(200) } } })).toMatchObject({ cycles: rich, plan: { ceiling: '9'.repeat(200) } })
    // A second look at the same machine moves nothing any more.
    expect(play([], { state: r })).toMatchObject({ state: r, effects: [] }); expect(after([wait(1)], { state: s })).toEqual(after([wait(1)], { state: r }))
  })
  // @spec ECO-MOVE-041, ECO-MOVE-042
  test('a save of any earlier version moves in one evaluation', () => {
    const saves = [machine({ tick: 3, cycles: '500', operations: '20000', cores: 9, memory: 8, unlocks: [M.reached('parallelism'), M.reached('logicGate'), M.reached('register')] }), M.at('workstation', { cores: 900, memory: 800, supplies: 950, coolers: 3 }), D.at('server', { cores: 900_000, memory: 800_000, supplies: 700_000, designs: D.built('copper') }), K.at('supercomputer', { cores: 900_000, memory: 800_000, supplies: 700_000, skills: K.knows('dense') })]
    for (const state of saves) {
      const { state: r, effects } = play([], { state }), kinds = effects.map(e => e.kind)
      expect(r).toMatchObject({ stateVersion: 6, priceLevel: '1', tick: state.tick }); expect(effects.every(e => e.tick === state.tick)).toBe(true)
      expect(kinds.filter(k => k === 'fixedPrices')).toHaveLength(1); expect(kinds).not.toContain('goal')
      expect(kinds.lastIndexOf('steps')).toBeGreaterThan(kinds.indexOf('fixedPrices'))
      expect(r.unlocks.map(u => u.feature)).toEqual(expect.arrayContaining(state.unlocks.map(u => u.feature)))
      expect(after([wait(5)], { state })).toEqual(after([wait(5)], { state: r }))
    }
  })
  // @spec ECO-MOVE-038
  test('no number of parts passes what a state can hold', () => {
    const most = '9'.repeat(250), r = attempt([], { state: old('neuralNetwork', { cores: most, challengesDone: ['firstThought'] }) })
    expect(['complete', 'fault']).toContain(r.result)
    if (r.result === 'fault') expect(r.cause).toBe('numericLimit')
  })
})
