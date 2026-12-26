import { createHash } from 'node:crypto'
import { existsSync, readFileSync } from 'node:fs'
import { URL, fileURLToPath } from 'node:url'
import { describe, expect, test } from 'vitest'
import type { SkillsCatalog, SkillsProposal, SkillsState } from '../src/index'
import * as D from './designs-support'
import * as M from './machines-support'
import { act, after, allOrders, ask, at, attempt, begin, boost, built, buying, done, edited, goalOf, gone, knows, learn, list, names, offered, own, path, play, present, rebuild, reached, rich, setOrders, skillOf, skills, steps, take, wait } from './skills-support'
import { beyondOracle, bytes, canonical, engine, foundation, machine, text, unlocked } from './support'

const file = (path: string) => fileURLToPath(new URL(`../../${path}`, import.meta.url))
const fault = (cause: string) => ({ result: 'fault', cause }), refused = (reason: string, index = 0) => ({ result: 'reject', index, reason }), no = (reason: string) => ({ allowed: false, reason })
/** Production at speed 1 in thousandths of an Operation. */
const base = (stage: string, changes: Partial<SkillsState>, catalog = skills) => Number(present(at(stage, { speed: '1', ...changes }), catalog).rates.operationsMilli)
const all = { cores: 10, memory: 10, supplies: 10 } // 50 from each part
/** One second before a number of Operations, at a rate of at least one a second. */
const before = (operations: string) => String(BigInt(operations) - 1n)
const much = { insights: 1000 }
/** A catalog in which one skill has other effects, which the test then states. */
const raising = (item: string, ...effects: SkillsCatalog['tree'][number]['places'][number][number]['effects']) => edited(c => { for (const b of c.tree) for (const p of b.places) for (const s of p) if (s.item === item) s.effects = effects })
/** A machine on which every skill has something to act on. */
const busy = (changes: Partial<SkillsState> = {}) => at('server', { cycles: rich, ...much, cores: 200, memory: 150, supplies: 120, upgrades: [own('clock', 10)], designs: built('copper', 'refresh'), research: [done('parallelism', 3)], ...changes })
/** What a machine at Processor has, which may have earned as little as four Insights. */
const few = (insights: number) => { const { unlocks, operations, steps, goal } = at('processor'); return { unlocks, operations, steps, goal, insights } }
/** A machine with exactly so many Insights to spend, next to two skills. */
const left = (insights: number) => busy({ ...few(insights + 4), skills: knows('labs', 'orders') })

describe('rule version 4', () => {
  // @spec ECO-VER-013
  test.skipIf(beyondOracle)('an engine with rule 4 still returns the published bytes of all earlier catalogs', () => {
    expect(attempt([wait(1)])).toMatchObject({ result: 'complete' })
    // Pinned here so that rewriting the shared cases cannot hide a change.
    for (const [name, digest] of [
      ['foundation-1', '744f0e47aa63a9699b532d4ff02d6f3b7ac6320cb870f33ba534312083822078'], ['machines-1', '7cd3af31c12a8faf1f9c55b7e7bd7278f534623a69be6981102d99300a60eb02'], ['machines-2', 'aee02b80d027782d18cc4cb29dadacb7e3efce39414535ffed507c4499e7d8a9']
    ] as const) {
      const published = readFileSync(file(`engine/corpus/${name}.json`), 'utf8')
      expect(createHash('sha256').update(published).digest('hex'), name).toBe(digest)
      for (const c of JSON.parse(published) as { name: string; call: 'evaluate' | 'quote'; input: string; output: string }[]) expect(text(engine[c.call](bytes(c.input))), c.name).toBe(c.output)
    }
  })
  // @spec ECO-VER-014
  test('a rule 4 save cannot go back', () => {
    expect(attempt([wait(1)], { state: at('register') })).toMatchObject({ result: 'complete' })
    for (const catalog of [foundation, M.machines, D.designs]) expect(attempt([wait(1)], { state: at('register'), catalog: catalog as never })).toEqual(fault('versionMismatch'))
  })
  // @spec ECO-VER-015
  test('a quote never moves an older save', () => {
    expect(ask(at('register'), { kind: 'overclock' })).toMatchObject({ allowed: true })
    for (const old of [machine(), M.at('register'), D.at('register')]) expect(ask(old as never, { kind: 'overclock' })).toEqual(fault('versionMismatch'))
  })
  // @spec ECO-VER-016
  test('the shipped catalog has every number of the design', () => {
    const path = file('engine/catalogs/machines.3.json')
    expect(existsSync(path), 'engine/catalogs/machines.3.json exists').toBe(true)
    const raw = readFileSync(path, 'utf8'), shipped = JSON.parse(raw) as SkillsCatalog
    expect(raw).toBe(canonical(shipped))
    expect({ ...shipped, minimumBuild: 1 }).toEqual(skills)
  })
  // The tables that people approved, read from the design itself.
  // @spec ECO-VER-016
  test('the tests use the numbers of the design', () => {
    const rules = readFileSync(file('docs/intent/economy/economy-design.md'), 'utf8').split('## Skills rules\n')[1]!.split('\n## ')[0]!
    const rows = (heading: string) => rules.split(`### ${heading}\n`)[1]!.split('\n### ')[0]!.split('\n').filter(l => l.startsWith('| ')).map(l => l.split('|').slice(1, -1).map(c => c.trim())).slice(1)
    const amount = (t: string) => { const m = t.match(/^(?:([\d.]+) × )?10\^(\d+)$/)!, [whole = '1', part = ''] = (m[1] ?? '1').split('.'); return String(BigInt(whole + part) * 10n ** BigInt(Number(m[2]) - part.length)) }
    const feature = (name: string) => name[0]!.toLowerCase() + name.slice(1).replace(' ', '')
    // One number stands for every step of a stage.
    const table = rows('Steps and Insights').map(([name, ...cells]) => { const pays = cells.pop()!.split(', ').map(Number); return cells.filter(Boolean).map((c, i) => ({ id: `${feature(name!)}.${i + 1}`, operations: amount(c), insights: pays[i] ?? pays[0]! })) }).flat()
    expect(table).toEqual(steps().slice(2).map(({ id, operations, insights }) => ({ id, operations, insights })))
    expect(steps().slice(0, 2).map(s => [s.id, s.operations, s.insights])).toEqual([['logicGate.1', '1000', 0], ['register.1', '10000', 0]])
    let branch = ''
    const tree = rows('Skills').filter(r => r.length === 5).map(([b, place, name, raises, bonus]) => {
      branch = b || branch
      const [number, cost] = place!.split(', ').map(Number), numbers = bonus!.replaceAll(',', '').match(/\d+/g)!.map(Number)
      return { branch, number, cost, name, effects: raises!.split(', ').map((r, i) => [r, numbers[i]]), grows: bonus!.match(/each (research|design|skill)/)?.[1]?.replace(/(design|skill)$/, '$1s') }
    })
    expect(tree).toEqual(skills.tree.flatMap(b => b.places.flatMap((p, i) => p.map(s => ({ branch: b.name, number: i + 1, cost: s.cost, name: s.name, effects: s.effects.map(e => [e.raises, e.bonus]), grows: s.effects[0]!.grows?.with })))))
    expect(list.every(s => s.effects.every(e => !e.grows || (e.grows.every === 1 && e.grows.most === undefined)))).toBe(true)
    // Totals that the design states in words.
    expect(rules).toContain('A whole branch costs 16 Insights and the tree 64. The steps up to Supercomputer I pay 42 and all steps 58')
    expect(skills.tree.map(b => b.places.reduce((n, p) => n + p[0]!.cost, 0))).toEqual([16, 16, 16, 16])
    expect([at('supercomputer').insights, steps().reduce((n, s) => n + s.insights, 0)]).toEqual([42, 58])
    // Goals of both rules, and everything else as in machines.2.
    const goals = rows('Goals that move').filter(r => r.length === 4 && r[1])
    expect(goals.map(([name, old, now, factor]) => [feature(name!.split(',')[0]!), amount(old!), amount(now!), Number(factor!.replace(',', ''))])).toEqual(names.slice(4).map(f => { const old = skills.earlierGoals.find(g => g.feature === f)!.operations, now = goalOf(f).operations; return [f, old, now, Number((BigInt(now) + BigInt(old) - 1n) / BigInt(old))] }))
    expect(skills.earlierGoals).toEqual(D.designs.stages.map(({ feature, operations }) => ({ feature, operations })))
    const { tree: _, earlierGoals: __, stages, ...rest } = skills, { stages: ___, ...old } = D.designs
    expect({ ...rest, catalogId: old.catalogId, ruleVersion: 3, stateVersion: 3, designs: rest.designs.map(d => ['cluster', 'racks', 'pool'].includes(d.item) ? { ...d, bonus: d.bonus - 10_000 } : d) }).toEqual(old)
    expect(stages.map(({ feature, speed, prices }) => ({ feature, speed, prices }))).toEqual(D.designs.stages.map(({ feature, speed, prices }) => ({ feature, speed, prices })))
  })
  // @spec ECO-VER-017
  test('a new machine starts without steps, Insights or skills', () => {
    expect(play([])).toEqual({
      result: 'complete', effects: [], incomeIntervals: expect.any(Number), state: {
        stateVersion: 4, tick: 0, cycles: '100', operations: '0', cyclesRemainder: 0, opsRemainder: 0, speed: '1', priceLevel: '1', cores: 1, memory: 1, supplies: 0, upgrades: [], designs: [], cooldownUntil: 0, research: [], unlocks: [],
        jobs: [], steps: 0, insights: 0, skills: [], rebuild: false, orders: { parts: true, upgrades: true, designs: true, reserveBps: 5000 }, goal: { feature: 'logicGate', operations: '1000' }
      }
    })
  })
  // Rule 3 runs beside rule 4 on the same machine. Without skills and with equal goals, nothing they share may differ.
  // @spec ECO-VER-012
  test('without skills a machine behaves as under rule 3', () => {
    const c = edited(c => { c.designs = structuredClone(D.designs.designs); for (const s of c.stages) { s.operations = D.designs.stages.find(x => x.feature === s.feature)!.operations; s.steps = [] } }), c3 = { ...D.designs, catalogId: 'machines.3' }
    const shared = ({ jobs, steps, insights, skills, rebuild, orders, goal, stateVersion, ...s }: SkillsState) => ({ ...s, ...(jobs.length ? { job: jobs[0] } : {}) })
    const histories: [string, Partial<D.Options['state'] & object>, D.MachinesEvent[]][] = [
      ['register', { cycles: rich, cores: 30, memory: 24 }, [take('memory', 1, '138240'), wait(40), boost(), take('trench', 1, '400000', 5), wait(200), D.begin('parallelism', '1600'), gone(9000), wait(3)]],
      ['register', { cycles: '9', cores: 50, memory: 30, operations: '5990000' }, [wait(30), D.take('regulator', 1, '5120000'), wait(9)]],
      ['computer', { cycles: rich, cores: 2000, memory: 100, supplies: 100 }, [D.planOn(['lowPower', 'lithography', 'parallelism'], rich), wait(400), take('scheduler', 1, String(10n ** 11n * 4_096_000n)), gone(8000), D.planOff(), wait(50)]],
      ['server', { cycles: rich, cores: 500_000, memory: 9, supplies: 9, upgrades: [own('capacitor', 20), own('cooler', 5)], designs: built('sleep') }, [boost(), gone(5000), boost(200), D.begin('distributed', String(20_000_000n * 65_536_000_000n)), gone(20_000)]]
    ]
    for (const [stage, changes, events] of histories) {
      const old = D.play(events, { state: D.at(stage, changes as never), catalog: c3 }), state = { ...at(stage, changes as never), goal: goalOf(names[names.indexOf(stage) + 1]!, c), operations: D.at(stage, changes as never).operations, steps: names.indexOf(stage) + 1 }
      const now = play(events, { state, catalog: c }), { stateVersion: _, ...kept } = old.state
      expect(shared(now.state), stage).toEqual({ ...kept, unlocks: kept.unlocks.map(u => ({ ...u, catalogId: 'machines.3' })) })
      expect(now.effects.filter(e => e.kind !== 'step').map(({ ordinal: _, ...e }) => e), stage).toEqual(old.effects.map(({ ordinal: _, ...e }) => e))
    }
  })
})

describe('steps and Insights', () => {
  const next = (id: string) => steps().find(s => s.id === id)!, stepsOf = (r: ReturnType<typeof play>) => r.effects.filter(e => e.kind === 'step')
  // @spec ECO-STEP-001, ECO-STEP-004, ECO-STEP-007
  test.each(steps().filter(s => s.number > 1).map(s => [s.id, s] as const))('%s is reached on the first second that meets its threshold', (id, step) => {
    const index = steps().findIndex(s => s.id === id), s = at(step.stage, { operations: before(step.operations), speed: '1', steps: index })
    expect(after([wait(0)], { state: s }).steps).toBe(index)
    const r = play([wait(1)], { state: s })
    expect(r.state).toMatchObject({ steps: index + 1, insights: s.insights + step.insights })
    expect(r.effects).toEqual([{ sourceId: id, kind: 'step', targetId: step.stage, tick: 1, ordinal: 0, level: step.number, insights: step.insights }])
  })
  // @spec ECO-STEP-001
  test('a step needs its whole threshold, and a long wait finds its second', () => {
    const s = at('adder', { operations: '49999000', speed: '1', steps: 3 }) // 15 a second
    expect(after([wait(66)], { state: s }).steps).toBe(3)
    expect(stepsOf(play([wait(5000)], { state: s }))).toMatchObject([{ sourceId: 'adder.2', tick: 67 }])
    expect(stepsOf(play([gone(5000)], { state: s }))).toMatchObject([{ sourceId: 'adder.2', tick: 67 }])
    // An exact hit counts.
    expect(stepsOf(play([wait(2)], { state: { ...s, operations: '49999970' } }))).toMatchObject([{ tick: 2 }])
  })
  // @spec ECO-STEP-002, ECO-STEP-007
  test('a stage brings every step before it, in order and on the same second', () => {
    const r = play([wait(1)], { state: at('adder', { operations: '49999999', steps: 3, speed: '1000000000' }) }) // 15 × 10^9 at once
    expect(stepsOf(r)).toMatchObject([['adder.2', 2], ['adder.3', 1], ['processor.1', 1]].map(([sourceId, insights]) => ({ sourceId, insights, tick: 1 })))
    expect(r.state).toMatchObject({ steps: 6, insights: 4 })
    // Stages that pay nothing are steps as well.
    expect(stepsOf(play([wait(1)], { state: at(undefined, { operations: '999' }) }))).toMatchObject([{ sourceId: 'logicGate.1', targetId: 'logicGate', level: 1, insights: 0 }])
  })
  // @spec ECO-STEP-003
  test('a stage takes effect before its steps', () => {
    const c = edited(c => { c.stages[2]!.steps[0]!.operations = '6000001' }), s = at('register', { operations: '5999999', cores: 40 }) // 41 cores and memories at speed 10
    const r = play([wait(1)], { state: s, catalog: c })
    expect(r.effects.map(e => [e.kind, e.sourceId])).toEqual([['unlock', 'adder'], ['grant', 'adder'], ['step', 'adder.1'], ['step', 'adder.2']])
    expect(r.effects.map(e => e.ordinal)).toEqual([0, 1, 2, 3])
    expect(r.state).toMatchObject({ speed: '1000', steps: 4, insights: 2, supplies: 40 })
  })
  // @spec ECO-STEP-004
  test('a step pays what the catalog in force states', () => {
    const c = edited(c => { c.stages[2]!.steps[0]!.insights = 9 })
    expect(after([wait(1)], { state: at('adder', { operations: '49999999', steps: 3 }), catalog: c }).insights).toBe(9)
  })
  // @spec ECO-STEP-005
  test('a step counts once, and a higher threshold never takes it back', () => {
    const s = at('server', { operations: '9'.repeat(38), steps: 16 }), r = play([wait(3)], { state: s })
    expect(stepsOf(r)).toEqual([])
    expect(r.state).toMatchObject({ steps: 16, insights: s.insights })
    const further = edited(c => { c.stages[6]!.steps[0]!.operations = `5${'0'.repeat(38)}` })
    expect(after([wait(3)], { state: s, catalog: further })).toMatchObject({ steps: 16, insights: s.insights })
  })
  // @spec ECO-STEP-006
  test('a further step changes nothing but the count and the Insights', () => {
    const s = busy({ operations: before(next('server.2').operations), boost: { startId: 'b', endTick: 90, cyclesBps: 20_000, opsBps: 30_000 }, cooldownUntil: 120, jobs: [{ startId: 'j', feature: 'parallelism', level: 4, dueTick: 700, paid: '1', bonusBps: 500 }] })
    const r = after([wait(1)], { state: s }), far = after([wait(1)], { state: { ...s, operations: '5' } })
    expect(r.steps).toBe(s.steps + 1)
    expect({ ...r, steps: 0, insights: 0, operations: '' }).toEqual({ ...far, steps: 0, insights: 0, operations: '' })
    expect(present(r)).toEqual(present(far))
  })
  // @spec ECO-STEP-008
  test('what can be spent is what was earned less what the skills hold', () => {
    const s = left(5), one = after([learn('dense')], { state: s })
    expect(one).toMatchObject({ insights: 9, skills: knows('dense', 'labs', 'orders') })
    expect(ask(one, { kind: 'learn', item: 'wide' })).toMatchObject({ allowed: true, insights: 3 })
    expect(ask({ ...one, insights: 8 }, { kind: 'learn', item: 'wide' })).toEqual(no('insufficientInsights'))
    expect(attempt([learn('dense'), learn('wide'), learn('longBurst')], { state: s })).toEqual(refused('insufficientInsights', 2))
    // The cost that is held counts, not the present one.
    expect(ask({ ...one, insights: 8, skills: [{ item: 'dense', cost: 1, bonuses: [20_000] }, ...knows('labs', 'orders')] }, { kind: 'learn', item: 'wide' })).toMatchObject({ allowed: true })
  })
  // @spec ECO-STEP-009
  test('the second of a step does not depend on when or how it is calculated', () => {
    const s = at('adder', { operations: '4000000', cores: 20, memory: 15, supplies: 9 }), whole = play([wait(30_000)], { state: s })
    expect(stepsOf(whole).length).toBeGreaterThan(2)
    let state = s; const seen: object[] = []
    for (const piece of [1, 777, 4000, 222, 25_000]) { const r = play([wait(piece)], { state }); state = r.state; seen.push(...stepsOf(r).map(e => ({ ...e, ordinal: 0 }))) }
    expect(state).toEqual(whole.state)
    expect(seen).toEqual(stepsOf(whole).map(e => ({ ...e, ordinal: 0 })))
  })
})

describe('learning a skill', () => {
  // @spec ECO-SKILL-001
  test('it is kept with its cost and bonuses, in catalog order', () => {
    const s = busy(), e = learn('orders'), r = play([e, learn('dense')], { state: s })
    expect(r.state.skills).toEqual([{ item: 'dense', cost: 2, bonuses: [20_000] }, { item: 'orders', cost: 2, bonuses: [3600, 2500] }])
    expect(r.state).toMatchObject({ insights: s.insights, cycles: s.cycles, rebuild: s.rebuild })
    expect(r.effects[0]).toEqual({ sourceId: e.eventId, kind: 'learned', targetId: 'orders', tick: 0, ordinal: 0, level: 1 })
    const c = edited(c => { const k = c.tree[0]!.places[0]![0]!; k.cost = 5; k.effects[0]!.bonus = 7 })
    expect(after([learn('dense', 0, 5)], { state: s, catalog: c }).skills).toEqual([{ item: 'dense', cost: 5, bonuses: [7] }])
  })
  // @spec ECO-SKILL-002
  test('it is locked before the first Insights, without the skill above and next to the other choice', () => {
    const can = (item: string, ...known: string[]) => ask(busy({ skills: knows(...known) }), { kind: 'learn', item })
    expect(ask(busy({ insights: 0, steps: 3 }), { kind: 'learn', item: 'dense' })).toEqual(no('locked'))
    for (const { places } of skills.tree) for (const [i, place] of places.entries()) for (const { item } of place) {
      const above = places.slice(0, i).map(p => p[0]!.item)
      expect(can(item, ...above), item).toMatchObject({ allowed: true })
      if (i) expect(can(item, ...above.slice(0, -1)), item).toEqual(no('locked'))
      for (const other of place) if (other.item !== item) expect(can(item, ...above, other.item), item).toEqual(no('locked'))
    }
    // A learned choice opens the next place, whichever of the two it is.
    const longer = edited(c => { c.tree[0]!.places.push([{ item: 'deeper', name: 'Deeper', cost: 1, effects: [{ raises: 'core', bonus: 1 }] }]) })
    for (const one of ['twin', 'scaling']) expect(ask(busy({ skills: knows(...path(one)) }), { kind: 'learn', item: 'deeper' }, longer), one).toMatchObject({ allowed: true })
    expect(attempt([learn('wide')], { state: busy() })).toEqual(refused('locked'))
  })
  // @spec ECO-SKILL-003
  test('it is locked while the machine has nothing for it to act on', () => {
    const can = (item: string, changes: Partial<SkillsState>) => ask(busy({ skills: knows(...path(item).slice(0, -1)), ...changes }), { kind: 'learn', item })
    for (const [item, empty, enough] of [
      ['scaling', { cores: 24, memory: 24, supplies: 24 }, { cores: 25, memory: 1, supplies: 1 }],
      ['thorough', { research: [done('lithography', 5)] }, { research: [done('lithography', 5), done('cooling', 1)] }], ['thorough', { research: [] }, { research: [done('parallelism', 1)] }],
      ['refinement', { upgrades: [own('cooler', 5), own('capacitor', 5)] }, { upgrades: [own('standby', 1)] }], ['refinement', { upgrades: [] }, { upgrades: [own('voltage', 1)] }],
      ['planes', { unlocks: names.slice(0, 2).map(n => reached(n)), supplies: 0 }, { unlocks: names.slice(0, 3).map(n => reached(n)) }]
    ] as [string, Partial<SkillsState>, Partial<SkillsState>][]) {
      expect(can(item, empty), item).toEqual(no('locked'))
      expect(can(item, enough), item).toMatchObject({ allowed: true })
    }
    // Points off are not made stronger by either, so owning them is not enough. Supplies count only once power is open.
    const off = edited(c => { c.upgrades[0]!.raises = 'partPrices' })
    expect(ask(busy({ skills: knows('labs', 'notes'), upgrades: [own('clock', 3, 300)] }), { kind: 'learn', item: 'refinement' }, off)).toEqual(no('locked'))
    expect(can('scaling', { cores: 1, memory: 1, supplies: 500, unlocks: names.slice(0, 2).map(n => reached(n)) })).toEqual(no('locked'))
  })
  // @spec ECO-SKILL-004
  test('it is learned once', () => {
    expect(ask(busy({ skills: knows('dense') }), { kind: 'learn', item: 'dense' })).toEqual(no('maxLevel'))
    expect(attempt([learn('dense'), learn('dense')], { state: busy() })).toEqual(refused('maxLevel', 1))
    expect(attempt([learn('dense', 0, 1)], { state: busy({ skills: knows('dense') }) })).toEqual(refused('maxLevel'))
  })
  // @spec ECO-SKILL-005, ECO-SKILL-006
  test('its cost must be the present one, and the Insights must suffice', () => {
    for (const quoted of [1, 3]) expect(attempt([learn('dense', 0, quoted)], { state: busy() })).toEqual(refused('priceChanged'))
    expect(attempt([learn('dense')], { state: left(1) })).toEqual(refused('insufficientInsights'))
    expect(after([learn('dense')], { state: left(2) }).skills[0]).toEqual(knows('dense')[0])
  })
  // @spec ECO-CON-024
  test('the first reason that applies is given', () => {
    const poor = left(1)
    expect(attempt([learn('wide', 0, 99)], { state: poor })).toEqual(refused('locked'))
    expect(attempt([learn('orders', 0, 99)], { state: poor })).toEqual(refused('maxLevel'))
    expect(attempt([learn('dense', 0, 99)], { state: poor })).toEqual(refused('priceChanged'))
    expect(attempt([rebuild(['wide'], 0, 99)], { state: poor })).toEqual(refused('locked'))
    expect(attempt([rebuild(['orders', 'dense'], 0, 99)], { state: poor })).toEqual(refused('priceChanged'))
    const running = (feature: string, level: number) => ({ startId: 'j', feature, level, dueTick: 99, paid: '1', bonusBps: 1 })
    for (const [reason, item, changes] of [
      ['locked', 'cooling', { unlocks: names.slice(0, 4).map(n => reached(n)), operations: '7000000000', steps: 6, goal: goalOf('computer'), jobs: [running('parallelism', 1)], cycles: '0' }], ['maxLevel', 'parallelism', { research: [done('parallelism', 10)], jobs: [running('cooling', 1)], cycles: '0' }],
      ['slotBusy', 'parallelism', { jobs: [running('cooling', 1)], cycles: '0' }], ['priceChanged', 'parallelism', { cycles: '0' }]
    ] as [string, string, Partial<SkillsState>][]) expect(attempt([begin(item, '1')], { state: busy({ research: [], ...changes }) }), reason).toEqual(refused(reason))
  })
  // @spec ECO-SKILL-007
  test.each(list.flatMap(s => s.effects.map((e, i) => [s.item, e.raises, i] as const)))('%s raises %s as a factor of its own', (item, raises, index) => {
    // Beside a design and an upgrade of the same kind, whatever else the machine has.
    const s = busy({ designs: built('copper', 'refresh', 'dualRail', 'batch', 'mesh', 'trench', 'heatsink', 'sleep', 'scheduler', 'dualSocket'), upgrades: [own('clock', 10), own('cooler', 2), own('capacitor', 3), own('cache', 4)], research: [done('parallelism', 3)] })
    const only = raising(item, { ...skillOf(item).effects[index]! }), known = { item, cost: 1, bonuses: [skillOf(item).effects[index]!.bonus] }, plain = present(s, only), now = present({ ...s, skills: [known] }, only)
    const by = 1 + skillOf(item).effects[index]!.bonus * (item === 'notes' ? 4 : item === 'tuning' ? 11 : 1) / 10_000, less = 1 - skillOf(item).effects[index]!.bonus / 10_000, ops = (o: typeof now) => Number(o.rates.operationsMilli), cycles = (o: typeof now) => Number(o.rates.cyclesMilli), away = (o: typeof now) => Number(o.away.rates.operationsMilli)
    const expected: Partial<Record<string, () => void>> = {
      production: () => { expect(ops(now) / ops(plain)).toBeCloseTo(by, 9); expect(cycles(now) / cycles(plain)).toBeCloseTo(by, 9) },
      operations: () => { expect(ops(now) / ops(plain)).toBeCloseTo(by, 9); expect(cycles(now)).toBe(cycles(plain)) },
      cycles: () => { expect(cycles(now) / cycles(plain)).toBeCloseTo(by, 9); expect(ops(now)).toBe(ops(plain)) },
      away: () => { expect(away(now) / away(plain)).toBeCloseTo(by, 9); expect(now.rates).toEqual(plain.rates) },
      overclock: () => expect([now.overclock.opsBps, now.overclock.cyclesBps]).toEqual([30_000 * 1.6 * by, 20_000 * 1.6 * by]),
      overclockLength: () => expect(now.overclock.seconds).toBe(Math.floor((10 + 45) * 2 * by)),
      partPrices: () => expect([plain.partPrices, now.partPrices]).toEqual([400_000, 400_000 * less]),
      researchTime: () => expect([plain.researchTime, now.researchTime]).toEqual([700_000, 700_000 * less]),
      labs: () => expect([plain.labs, now.labs]).toEqual([1, 2])
    }
    for (const part of ['core', 'memory', 'supply'] as const) expected[part] = () => {
      const share = plain.shares.find(x => x.item === part)!.bps / 10_000 // rounded down
      expect(ops(now) / ops(plain)).toBeGreaterThanOrEqual(1 + share * (by - 1)); expect(ops(now) / ops(plain)).toBeLessThan(1 + (share + 0.0002) * (by - 1))
    }
    // These four have tests of their own. Here they must leave everything else alone.
    if (!expected[raises]) expected[raises] = () => ['doublings', 'levels'].includes(raises) ? expect(ops(now)).toBeGreaterThan(ops(plain)) : raises === 'projects' ? expect(ops(now) / ops(plain)).toBeCloseTo(1.1875 / 1.15, 9) : expect({ ...now, growingSkills: 0 }).toEqual({ ...plain, growingSkills: 0 })
    expected[raises]!()
  })
  // @spec ECO-SKILL-007
  test('both effects of a skill count', () => {
    const c = raising('orders', { raises: 'core', bonus: 10_000 }, { raises: 'awaySeconds', bonus: 600 }), s = after([learn('orders', 0, 2)], { state: busy({ speed: '1', ...all, upgrades: [], designs: [] }), catalog: c })
    expect(present(s, c)).toMatchObject({ rates: { operationsMilli: '230000' }, away: { seconds: 7800 } })
    expect(after([gone(9000)], { state: s, catalog: c }).away).toEqual({ used: 7800, allowance: 7800 })
  })
  // @spec ECO-SKILL-008
  test('one that grows follows parts in full steps up to its highest value, and research with one more level', () => {
    const by = (grows: object, changes: Partial<SkillsState>) => base('server', { memory: 1, supplies: 1, cores: 1, ...changes, skills: [{ item: 'dense', cost: 2, bonuses: [1000] }] }, raising('dense', { raises: 'production', bonus: 1000, grows: grows as never })) / base('server', { memory: 1, supplies: 1, cores: 1, ...changes })
    for (const [cores, factor] of [[9, 1], [10, 1.1], [19, 1.1], [20, 1.2], [500, 1.5]] as const) expect(by({ with: 'core', every: 10, most: 5000 }, { cores })).toBeCloseTo(factor, 9)
    expect(by({ with: 'research', every: 2 }, { research: [done('cooling', 4)] })).toBeCloseTo(1.2, 9)
    expect(by({ with: 'research', every: 2 }, { research: [done('cooling', 5)] })).toBeCloseTo(1.3, 9)
    expect(base('server', { skills: knows('labs', 'notes'), research: [done('cooling', 9)] })).toBe(15_000 * 1.15)
  })
  // @spec ECO-SKILL-009
  test('one that grows with designs counts one more than were built', () => {
    const of = (...items: string[]) => base('server', { skills: knows('tuning'), designs: built(...items) })
    expect(of()).toBe(15_000 * 1.02)
    expect(of('trench', 'sleep')).toBe(15_000 * 1.06)
  })
  // @spec ECO-SKILL-010
  test('one that grows with skills counts every learned one, itself included', () => {
    const of = (...items: string[]) => base('server', { skills: knows('teamwork', ...items) })
    expect(of()).toBe(15_000 * 1.05)
    expect(of('labs', 'longBurst', 'hotBurst')).toBe(15_000 * 1.2)
  })
  // @spec ECO-SKILL-011
  test('Perfect scaling makes every doubling of every part 10% stronger', () => {
    const s = { cores: 100, memory: 25, supplies: 24 }
    expect(base('server', s)).toBe(100 * 5000 * 4 + 25 * 5000 * 2 + 24 * 5000)
    expect(base('server', { ...s, skills: knows('scaling') })).toBe(100 * 5000 * 2.2 * 2.2 + 25 * 5000 * 2.2 + 24 * 5000)
    // Two such skills multiply, and nothing is rounded before the end: 25 × 5 × 2 × 1.0333 × 1.0777.
    const c = edited(c => { for (const p of c.tree[0]!.places.slice(0, 2)) p[0]!.effects = [{ raises: 'doublings', bonus: 1 }] })
    expect(base('server', { cores: 25, memory: 1, supplies: 1, speed: '10000', skills: [{ item: 'dense', cost: 2, bonuses: [333] }, { item: 'wide', cost: 3, bonuses: [777] }] }, c)).toBe(Math.floor(2_500_000 * 1.0333 * 1.0777 * 1000 + 100_000_000 + 1e-6))
  })
  // @spec ECO-SKILL-012
  test('Thorough studies strengthen finished projects, except those that take something off', () => {
    const s = busy({ speed: '1', cores: 1, memory: 1, supplies: 1, designs: [], upgrades: [], research: [done('parallelism', 10), done('lithography', 4), done('pipelining', 5), done('cooling', 2, 1333)] }), plain = present(s), better = present({ ...s, skills: knows('thorough') })
    expect(Number(plain.rates.operationsMilli)).toBe(15_000 * 1.5 * 1.3)
    expect(Number(better.rates.operationsMilli)).toBe(Math.floor(15_000 * 1.625 * 1.375))
    expect(better.partPrices).toBe(plain.partPrices)
    expect(Number(better.away.rates.operationsMilli)).toBe(Math.floor(15_000 * 1.625 * 1.375 * (1 + 1333 * 1.25 / 10_000))) // 1,333 become 1,666.25, not 1,666
    // Nothing in this list does so, but a later project may raise Operations alone.
    const later = edited(c => { c.research.find(p => p.feature === 'pipelining')!.raises = 'operations' })
    expect(Number(present({ ...s, skills: knows('thorough') }, later).rates.operationsMilli)).toBe(Math.floor(15_000 * 1.625 * 1.375))
  })
  // @spec ECO-SKILL-013
  test('Refinement and Refined process multiply', () => {
    const of = (changes: Partial<SkillsState>) => base('server', { cores: 1000, memory: 1, supplies: 1, upgrades: [own('clock', 10)], ...changes }) - 10_000, one = 1000 * 5000 * 8
    expect(of({})).toBe(one * 2)
    expect(of({ skills: knows('refinement') })).toBe(one * 2.1)
    expect(of({ designs: built('process') })).toBe(one * 2.1)
    expect(of({ skills: knows('refinement'), designs: built('process') })).toBe(one * 2.21)
  })
  // @spec ECO-SKILL-014
  test('it acts at once on a running Overclock and on running projects', () => {
    const job = { startId: 'j', feature: 'parallelism', level: 4, dueTick: 101, paid: '1', bonusBps: 500 }, s = busy({ jobs: [job], boost: { startId: 'b', endTick: 50, cyclesBps: 20_000, opsBps: 30_000 } })
    expect(after([learn('labs')], { state: s }).jobs).toEqual([{ ...job, dueTick: 51 }]) // 50.5
    expect(after([learn('longBurst')], { state: s }).boost).toEqual({ ...s.boost, endTick: 57 }) // 17 instead of 10 seconds
    expect(after([learn('longBurst'), learn('hotBurst')], { state: s }).boost).toEqual({ startId: 'b', endTick: 57, cyclesBps: 30_000, opsBps: 45_000 })
    expect(after([learn('dense')], { state: s })).toMatchObject({ boost: s.boost, jobs: s.jobs })
    // And it ends the time away, like every decision.
    expect(after([learn('dense')], { state: { ...s, away: { used: 5, allowance: 7200 } } })).not.toHaveProperty('away')
  })
  // @spec ECO-SKILL-015
  test.each(list.map(s => [s.item, s] as const))('%s always gives something', (item, skill) => {
    const kinds = new Set(skill.effects.map(e => e.raises)), first = { twin: 'adder', scaling: 'adder', thorough: 'adder' }[item] ?? 'adder'
    for (const name of names.slice(names.indexOf(first))) for (const [cores, memory, supplies] of [[1, 1, 1], [10 ** 11, 1, 1], [1, 1, 10 ** 11], [300, 200, 250]] as const) for (const full of [false, true]) {
      const open = <T extends { from?: string }>(all: T[]) => full ? all.filter(x => !x.from || names.indexOf(x.from) <= names.indexOf(name)) : []
      const s = at(name, { ...much, cores, memory, supplies, upgrades: open(skills.upgrades).map(u => own(u.item, u.limit)), designs: built(...open(skills.designs).map(d => d.item)), research: open(skills.research).map(p => done(p.feature, Math.min(p.limit, 60))), skills: knows(...path(item).slice(0, -1), ...full ? list.map(k => k.item).filter(k => !skills.tree.some(b => b.places.some(p => p.some(x => x.item === item)) && b.places.some(p => p.some(x => x.item === k)))) : []) })
      const q = ask(s, { kind: 'learn', item }), label = `${name} ${cores} ${memory} ${supplies} ${full}`
      if (!('allowed' in q) || !q.allowed) { expect(q, label).toEqual(no('locked')); expect(['doublings', 'levels', 'projects'].some(k => kinds.has(k as never)), label).toBe(true); continue }
      const a = q.present, more = (x: string, y: string) => BigInt(x) > BigInt(y)
      const gives = more(q.rates.operationsMilli, a.rates.operationsMilli) || more(q.rates.cyclesMilli, a.rates.cyclesMilli) || more(q.away.rates.operationsMilli, a.away.rates.operationsMilli) || more(q.away.rates.cyclesMilli, a.away.rates.cyclesMilli) || q.away.seconds > a.away.seconds
        || q.overclock.seconds > a.overclock.seconds || q.overclock.opsBps > a.overclock.opsBps || q.labs > a.labs || q.partPrices < a.partPrices || q.researchTime < a.researchTime || automatic({ ...s, skills: [...s.skills, ...knows(item)] }) > automatic(s)
      expect(gives, label).toBe(true)
    }
  })
  const fullAbsence = new Map<string, number>()
  /** Starts and orders in one full absence, which only the kinds of intervals decide. */
  function automatic(s: SkillsState) {
    const known = knows(...s.skills.map(k => k.item).filter(k => ['autoclock', 'rhythm'].includes(k))), key = known.map(k => k.item).join()
    if (!fullAbsence.has(key)) fullAbsence.set(key, play([gone(7200)], { state: at('adder', { skills: known }) }).effects.filter(e => e.kind === 'boostStarted').length)
    return fullAbsence.get(key)!
  }
  // @spec ECO-SKILL-016
  test('the worked example of the design comes out exactly', () => {
    const s = at('processor', { cores: 200, memory: 150, supplies: 120, upgrades: [own('clock', 10)], designs: built('copper', 'refresh', 'bus'), ...much }), q = offered(s, { kind: 'learn', item: 'dense' })
    expect(q.present.rates.operationsMilli).toBe('7140000000000')
    expect(q.rates.operationsMilli).toBe('19140000000000')
    expect(q.shares.map(x => x.bps)).toEqual([180_000, 9000, 2400].map(x => Math.floor(x * 10_000 / 191_400)))
    expect(present({ ...s, skills: knows('dense', 'scaling') }).rates.operationsMilli).toBe('23159400000000')
  })
  // @spec ECO-CON-026
  test('a quote for a skill gives its cost in Insights and no price', () => {
    const s = busy(), q = offered(s, { kind: 'learn', item: 'wide' }, edited(c => { c.tree[0]!.places[1]![0]!.cost = 7; c.tree[0]!.places.shift() }))
    expect(q.insights).toBe(7)
    expect(q).not.toHaveProperty('price')
    expect(buying(s, 'core')).not.toHaveProperty('insights')
  })
})

describe('what a quote says under rule 4', () => {
  // @spec ECO-CON-025, ECO-CON-026
  test.each(list.map(s => s.item))('learning %s is quoted with exactly what it brings', item => {
    const s = busy({ designs: built('copper', 'bus', 'knowledge'), skills: knows(...path(item).slice(0, -1)) }), { allowed, insights, present: now, ...later } = offered(s, { kind: 'learn', item })
    expect(insights).toBe(skillOf(item).cost)
    expect(now).toEqual(present(s))
    expect(later).toEqual(present(after([learn(item)], { state: s })))
  })
  // @spec ECO-CON-025
  test('slots and growing skills are given before and after every action', () => {
    const s = busy({ designs: built('copper'), skills: knows('labs', 'notes', 'refinement') }), growing = (notes: number, tuning: number, teamwork: number) => [['notes', notes], ['tuning', tuning], ['teamwork', teamwork]].map(([item, bonus]) => ({ item, bonuses: [bonus] }))
    expect(present(s)).toMatchObject({ labs: 1, growingSkills: growing(600, 400, 2000) }) // One not learned yet counts itself.
    expect(buying(s, 'refresh').growingSkills).toEqual(growing(600, 600, 2000))
    expect(offered(s, { kind: 'startResearch', item: 'parallelism' })).toMatchObject({ labs: 1, growingSkills: growing(750, 400, 2000), seconds: 360 })
    expect(offered(s, { kind: 'learn', item: 'secondLab' })).toMatchObject({ present: { labs: 1 }, labs: 2, growingSkills: growing(600, 400, 2500) })
    expect(present({ ...s, skills: [...s.skills, { item: 'teamwork', cost: 4, bonuses: [700] }] }).growingSkills.at(-1)).toEqual({ item: 'teamwork', bonuses: [2800] })
    expect(buying(s, 'core')).toMatchObject({ most: expect.any(Number), growing: [{ item: 'bus', bonus: 15_000 }, { item: 'ground', bonus: 6000 }, { item: 'knowledge', bonus: 400 }, { item: 'grid', bonus: 0 }] })
  })
  // @spec ECO-CON-027
  test('a rebuild is quoted as a whole', () => {
    const s = busy({ skills: [{ item: 'dense', cost: 1, bonuses: [25_000] }, ...knows('wide', 'labs')] }), want = ['longBurst', 'dense', 'orders'], q = offered(s, { kind: 'rebuild', skills: want })
    expect(q.insights).toBe(1 + 2 + 2)
    expect(q).not.toHaveProperty('price')
    expect(q.present).toEqual(present(s))
    const { allowed: _, insights: __, present: ___, ...later } = q
    expect(later).toEqual(present(after([rebuild(want, 0, 5)], { state: s })))
  })
})

describe('rebuilding the tree', () => {
  const known = () => busy({ skills: knows('dense', 'wide', 'labs') })
  // @spec ECO-REB-001
  test('the skills afterwards are exactly those named, in whatever order', () => {
    const e = rebuild(['nightMode', 'longBurst', 'hotBurst', 'labs']), r = play([e], { state: known() })
    expect(r.state.skills).toEqual(knows('longBurst', 'hotBurst', 'nightMode', 'labs'))
    expect(r.effects).toEqual([{ sourceId: e.eventId, kind: 'rebuilt', targetId: 'skills', tick: 0, ordinal: 0, level: 4 }])
    expect(after([rebuild([])], { state: known() }).skills).toEqual([])
    // What it freed can be spent at once.
    expect(after([rebuild([]), learn('orders')], { state: { ...known(), ...few(7) } }).skills).toEqual(knows('orders'))
  })
  // @spec ECO-REB-002
  test.each(names.map((n, i) => [n, i] as const))('reaching %s', (name, i) => {
    const s = at(names[i - 1], { operations: before(goalOf(name).operations), rebuild: false })
    expect(after([wait(1)], { state: s })).toMatchObject({ rebuild: i >= 2, unlocks: names.slice(0, i + 1).map(feature => ({ feature })) })
    if (i < 2) return
    // One that is still there does not add up.
    const twice = after([wait(1), rebuild([])], { state: { ...s, rebuild: true, ...much, skills: knows('orders') } })
    expect(twice.rebuild).toBe(false)
    // Further steps bring none.
    const [step] = skills.stages[i]!.steps
    expect(after([wait(1)], { state: at(name, { operations: before(step!.operations), rebuild: false }) })).toMatchObject({ rebuild: false, steps: at(name).steps + 1 })
  })
  // @spec ECO-REB-003, ECO-REB-004
  test('it is used up only if a skill is dropped', () => {
    const kept = after([rebuild(['dense', 'wide', 'labs', 'planes', 'orders'])], { state: known() })
    expect(kept).toMatchObject({ rebuild: true, skills: knows('dense', 'wide', 'planes', 'labs', 'orders') })
    expect(after([rebuild(['dense', 'wide', 'labs'])], { state: known() }).rebuild).toBe(true)
    const used = after([rebuild(['dense', 'wide'])], { state: known() })
    expect(used.rebuild).toBe(false)
    expect(ask(used, { kind: 'rebuild', skills: [] })).toEqual(no('locked'))
    expect(attempt([rebuild(['dense']), rebuild(['dense'])], { state: known() })).toEqual(refused('locked', 1))
    expect(after([wait(1)], { state: { ...used, operations: before(goalOf('supercomputer').operations) } }).rebuild).toBe(true)
  })
  // @spec ECO-REB-005
  test('it is locked without a rebuild, or for a set that cannot stand together', () => {
    const can = (skills: string[], changes: Partial<SkillsState> = {}) => ask({ ...known(), ...changes }, { kind: 'rebuild', skills })
    expect(can(['dense', 'wide'])).toMatchObject({ allowed: true })
    expect(can(['dense', 'wide'], { rebuild: false })).toEqual(no('locked'))
    for (const wrong of [['wide'], ['dense', 'planes'], ['twin', 'scaling', ...path('masks')], ['notes'], ['deepSleep']]) expect(can(wrong), wrong.join()).toEqual(no('locked'))
    for (const [item, empty] of [['scaling', { cores: 1, memory: 1, supplies: 1 }], ['refinement', { upgrades: [] }], ['thorough', { research: [] }]] as [string, Partial<SkillsState>][]) {
      expect(can(path(item)), item).toMatchObject({ allowed: true })
      expect(can(path(item), empty), item).toEqual(no('locked'))
    }
    expect(can(['dense'], { insights: 0, steps: 3, skills: [] })).toEqual(no('locked'))
  })
  // @spec ECO-REB-006, ECO-REB-007
  test('the total must be the present one, and what was earned must cover it', () => {
    expect(attempt([rebuild(['dense', 'wide'], 0, 4)], { state: known() })).toEqual(refused('priceChanged'))
    expect(attempt([rebuild(['dense', 'wide'])], { state: { ...known(), ...few(4) } })).toEqual(refused('insufficientInsights'))
    expect(after([rebuild(['dense', 'wide'])], { state: { ...known(), ...few(5) } }).skills).toEqual(knows('dense', 'wide'))
  })
  // @spec ECO-REB-008
  test('a skill that stays keeps what it holds', () => {
    const old = { item: 'dense', cost: 1, bonuses: [25_000] }, s = busy({ skills: [old, ...knows('wide')] })
    expect(attempt([rebuild(['dense', 'orders'])], { state: s })).toEqual(refused('priceChanged'))
    expect(after([rebuild(['dense', 'orders'], 0, 3)], { state: s }).skills).toEqual([old, ...knows('orders')])
    // Dropped and learned again, it is a new one.
    expect(after([rebuild(['orders']), learn('dense')], { state: s }).skills).toEqual(knows('dense', 'orders'))
  })
  // @spec ECO-REB-009
  test('nothing else changes', () => {
    const s = { ...known(), cyclesRemainder: 7, opsRemainder: 8, plan: { order: ['cooling', 'parallelism'], ceiling: '99' }, orders: { parts: false, upgrades: true, designs: false, reserveBps: 2500 }, cooldownUntil: 77 }
    expect(after([rebuild(['orders'])], { state: s })).toEqual({ ...s, skills: knows('orders'), rebuild: false })
  })
  // @spec ECO-REB-010
  test('it helps what runs, and never works against it', () => {
    const job = { startId: 'j', feature: 'parallelism', level: 4, dueTick: 100, paid: '1', bonusBps: 500 }, on = { startId: 'b', endTick: 60, cyclesBps: 30_000, opsBps: 45_000 }, s = busy({ jobs: [job], boost: on, skills: knows('longBurst', 'hotBurst', 'labs') })
    expect(after([rebuild([])], { state: s })).toMatchObject({ jobs: [job], boost: on })
    expect(after([rebuild(['longBurst', 'hotBurst', 'labs', 'dense'])], { state: s })).toMatchObject({ jobs: [job], boost: on })
    const bare = busy({ jobs: [job], boost: { ...on, cyclesBps: 20_000, opsBps: 30_000 } })
    expect(after([rebuild(['longBurst', 'hotBurst', 'labs'])], { state: bare })).toMatchObject({ jobs: [{ ...job, dueTick: 50 }], boost: { ...on, endTick: 67 } })
    // Shorter but stronger: only the strength counts.
    const swap = edited(c => { c.tree[1]!.places[1]![0]!.effects = [{ raises: 'overclockLength', bonus: 9000 }] })
    expect(after([rebuild(['longBurst'])], { state: { ...s, skills: [...knows('longBurst'), { item: 'hotBurst', cost: 3, bonuses: [9000] }] }, catalog: swap }).boost).toEqual(on)
  })
  // @spec ECO-REB-011
  test('two projects finish even if the second lab is dropped', () => {
    const jobs = [['a', 'parallelism', 4, 50], ['b', 'cooling', 1, 90]].map(([startId, feature, level, dueTick]) => ({ startId, feature, level, dueTick, paid: '1', bonusBps: 500 })) as SkillsState['jobs'], s = busy({ skills: knows('labs', 'notes', 'refinement', 'secondLab'), jobs })
    const r = after([rebuild(['labs'])], { state: s })
    expect(r.jobs).toEqual(jobs)
    const start = (state: SkillsState) => ask(state, { kind: 'startResearch', item: 'pipelining' })
    expect(start(r)).toEqual(no('slotBusy'))
    expect(start(after([wait(60)], { state: r }))).toEqual(no('slotBusy'))
    const both = play([wait(100)], { state: r })
    expect(both.effects.map(e => [e.kind, e.sourceId, e.tick])).toEqual([['jobFinished', 'a', 50], ['jobFinished', 'b', 90]])
    expect(start(both.state)).toMatchObject({ allowed: true })
  })
  // @spec ECO-REB-012
  test('a name twice or an unknown one is no decision', () => {
    expect(attempt([rebuild(['dense'])], { state: known() })).toMatchObject({ result: 'complete' })
    expect(attempt([act({ kind: 'rebuild', skills: ['dense', 'dense'], quotedInsights: 4 })], { state: known() })).toEqual(fault('malformed'))
    expect(attempt([act({ kind: 'rebuild', skills: ['wing'], quotedInsights: 4 })], { state: known() })).toEqual(fault('malformed'))
    expect(ask(known(), { kind: 'rebuild', skills: ['dense', 'dense'] })).toEqual(fault('malformed'))
    expect(attempt([act({ kind: 'learn', item: 'wing', quotedInsights: 4 })], { state: known() })).toEqual(fault('malformed'))
  })
})
