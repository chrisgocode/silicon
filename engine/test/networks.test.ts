import { createHash } from 'node:crypto'
import { existsSync, readFileSync } from 'node:fs'
import { URL, fileURLToPath } from 'node:url'
import { describe, expect, test } from 'vitest'
import type { NetworksCatalog, NetworksEvent, NetworksState, SkillsState } from '../src/index'
import * as D from './designs-support'
import { gentle } from './gentle-support'
import * as M from './machines-support'
import { act, after, allOrders, ask, at, at4, attempt, begin, boost, broke, built, buying, done, edited, goalOf, gone, idle, knows, learn, list, names, networks, offered, own, path, planOn, play, present, rich, skillOf, steps, take, wait, weak } from './networks-support'
import * as K from './skills-support'
import { beyondOracle, bytes, canonical, engine, foundation, machine, text } from './support'

const file = (path: string) => fileURLToPath(new URL(`../../${path}`, import.meta.url))
const fault = (cause: string) => ({ result: 'fault', cause }), refused = (reason: string, index = 0) => ({ result: 'reject', index, reason }), no = (reason: string) => ({ allowed: false, reason })
const much = { insights: 1000 }, e = (lead: number, zeros: number) => `${lead}${'0'.repeat(zeros)}`
/** One second before a number of Operations, at a rate of at least one a second. */
const before = (operations: string) => String(BigInt(operations) - 1n)
/** Production at speed 1 in thousandths of an Operation. */
const base = (stage: string, changes: Partial<NetworksState>, catalog = networks) => BigInt(present(at(stage, { speed: '1', ...changes }), catalog).rates.operationsMilli)
const raising = (item: string, ...effects: ReturnType<typeof skillOf>['effects']) => edited(c => { skillOf(item, c).effects = effects })
/** A machine on which every skill has something to act on. */
const busy = (changes: Partial<NetworksState> = {}) => at('computeGrid', { cycles: rich, ...much, cores: '200', memory: '150', supplies: '120', links: '90', upgrades: [own('clock', 10)], designs: built('copper', 'refresh'), research: [done('parallelism', 3)], ...changes })
const PARTS = [['core', 'cores'], ['memory', 'memory'], ['supply', 'supplies'], ['link', 'links']] as const

describe('rule version 5', () => {
  // @spec ECO-VER-020
  test.skipIf(beyondOracle)('an engine with rule 5 still returns the published bytes of all earlier catalogs', () => {
    expect(attempt([wait(1)])).toMatchObject({ result: 'complete' })
    // Pinned here so that rewriting the shared cases cannot hide a change.
    for (const [name, digest] of [
      ['foundation-1', '744f0e47aa63a9699b532d4ff02d6f3b7ac6320cb870f33ba534312083822078'], ['machines-1', '7cd3af31c12a8faf1f9c55b7e7bd7278f534623a69be6981102d99300a60eb02'], ['machines-2', 'aee02b80d027782d18cc4cb29dadacb7e3efce39414535ffed507c4499e7d8a9'],
      ['machines-3', '7d23ce482125ab795008ae0339c97952cab9e95d87257736d73f30aa993ffad4'], ['machines-4', '57d833596c4cdf2d9f16ad2f88a60515294dd30efd85e39a3f1fca62476b91f7']
    ] as const) {
      const published = readFileSync(file(`engine/corpus/${name}.json`), 'utf8')
      expect(createHash('sha256').update(published).digest('hex'), name).toBe(digest)
      for (const c of JSON.parse(published) as { name: string; call: 'evaluate' | 'quote'; input: string; output: string }[]) expect(text(engine[c.call](bytes(c.input))), c.name).toBe(c.output)
    }
  })
  // @spec ECO-VER-021
  test('a rule 5 save cannot go back', () => {
    expect(attempt([wait(1)], { state: at('register') })).toMatchObject({ result: 'complete' })
    for (const catalog of [foundation, M.machines, D.designs, K.skills, gentle]) expect(attempt([wait(1)], { state: at('register'), catalog: catalog as never })).toEqual(fault('versionMismatch'))
  })
  // @spec ECO-VER-022
  test('a quote never moves an older save', () => {
    expect(ask(at('register'), { kind: 'overclock' })).toMatchObject({ allowed: true })
    for (const old of [machine(), M.at('register'), D.at('register'), at4('register')]) expect(ask(old as never, { kind: 'overclock' })).toEqual(fault('versionMismatch'))
  })
  // @spec ECO-VER-023
  test('the shipped catalog has every number of the design', () => {
    const path = file('engine/catalogs/networks.1.json')
    expect(existsSync(path), 'engine/catalogs/networks.1.json exists').toBe(true)
    const raw = readFileSync(path, 'utf8'), shipped = JSON.parse(raw) as NetworksCatalog
    expect(raw).toBe(canonical(shipped))
    // The first build whose engine knows links, jobs and Challenges.
    expect(shipped.minimumBuild).toBeGreaterThanOrEqual(30_000_024)
    expect({ ...shipped, minimumBuild: 1 }).toEqual(networks)
  })
  // The tables that people approved, read from the design itself.
  // @spec ECO-VER-023
  test('the tests use the numbers of the design', () => {
    const rules = readFileSync(file('docs/intent/economy/economy-design.md'), 'utf8').split('## Networks rules\n')[1]!.split('\n## ')[0]!
    /** The table under a heading whose first line starts like this, without that line. */
    const under = (heading: string, first: string) => {
      const tables = rules.split(`### ${heading}\n`)[1]!.split('\n### ')[0]!.split('\n\n').map(t => t.split('\n').filter(l => l.startsWith('| ')).map(l => l.split('|').slice(1, -1).map(c => c.trim())))
      const table = tables.find(t => t[0]?.join('|').startsWith(first))
      expect(table, `${heading}: ${first}`).toBeDefined()
      return table!.slice(1)
    }
    const amount = (t: string) => { const m = t.match(/^(?:([\d.]+) × )?10\^(\d+)$/); if (!m) return t.replaceAll(',', ''); const [whole = '1', part = ''] = (m[1] ?? '1').split('.'); return String(BigInt(whole + part) * 10n ** BigInt(Number(m[2]) - part.length)) }
    const feature = (name: string) => name[0]!.toLowerCase() + name.slice(1).replace(' ', ''), numbers = (t: string) => t.replaceAll(',', '').match(/\d+/g)!.map(Number), title = (f: string) => f[0]!.toUpperCase() + f.slice(1).replace(/[A-Z]/, m => ` ${m}`)
    const fresh = networks.stages.slice(8), named = new Set(fresh.map(s => s.feature))
    expect(under('Links', 'Part|From').map(r => r.slice(0, 2)).concat([[...rules.matchAll(/\| 30 × \(n − 1\)² \| ([\d,]+) Operations/g)].map(m => amount(m[1]!))])).toEqual([['Link', 'Data Center'], [String(networks.parts[3]!.rate)]])
    expect(under('Stages', 'Stage|Threshold').map(([name, ...cells]) => ({ feature: feature(name!), operations: cells.slice(0, 5).map(c => amount(c)), speed: Number(cells[5]), prices: Number(cells[6]), insights: Number(cells[7]) }))).toEqual(fresh.map(s => ({ feature: s.feature, operations: [s.operations, ...s.steps.map(x => x.operations)], speed: s.speed, prices: s.prices, insights: s.insights })))
    expect(fresh.every(s => s.steps.every(x => x.insights === s.insights))).toBe(true)
    expect(under('Stages', 'Shortened stage|Threshold').map(([name, ...cells]) => [feature(name!), ...cells.map(amount)])).toEqual(networks.stages.slice(6, 8).map(s => [s.feature, s.operations, ...s.steps.map(x => x.operations)]))
    expect(rules).toContain('Compute Grid has 14,400'); expect(networks.stages.filter(s => s.awaySeconds).map(s => [s.feature, s.awaySeconds])).toEqual([['computeGrid', 14_400]])
    expect(under('Upgrades, designs and projects', 'Section|Upgrade').map(r => [r[1], r[2], amount(r[3]!), r[4], numbers(r[5]!)[0]])).toEqual(networks.upgrades.slice(14).map(u => [u.name, title(u.from), u.baseCost, u.raises, u.bonus]))
    const parts: Record<string, string> = { cores: 'core', memory: 'memory', supplies: 'supply', links: 'link' }
    expect(under('Upgrades, designs and projects', 'Design|From').map(r => ({ name: r[0], from: r[1], needs: r[2]!.split(', ').map(n => { const at = n.lastIndexOf(' '); return { item: parts[n.slice(at + 1)], count: amount(n.slice(0, at)) } }), baseCost: amount(r[3]!), effects: r[4]!.split(' and ').map(raises => ({ raises, bonus: numbers(r[5]!)[0] })) })))
      .toEqual(networks.designs.slice(23).map(({ item: _, from, ...d }) => ({ ...d, from: title(from!) })))
    expect(under('Upgrades, designs and projects', 'Project|From').map(r => [r[0], r[1], numbers(r[2]!)[0], numbers(r[3]!)[0], r[4], Number(r[5]), Number(r[6])])).toEqual(networks.research.filter(p => named.has(p.from)).map(p => [p.name, title(p.from), Number(p.baseCost), p.seconds, p.raises, p.bonusBps, p.limit]))
    // Branches and what opens each place.
    const branches = under('Branches that split', 'Branch|First').map(([name, first, plain, choice]) => ({ name, first, plain: plain!.split(', '), choice: choice!.replace(', then ', ' or ').split(' or ') }))
    expect(branches).toEqual(networks.tree.map(b => {
      const next = (place: number) => b.places.flatMap((p, i) => b.after![i] === place ? [i + 1] : []), named = (place: number) => b.places[place - 1]!.map(s => s.name), ends = (place: number): number[] => [place, ...next(place).flatMap(ends)]
      const [a, z] = next(1), leads = ends(a!).some(p => named(p).length > 1) ? [z!, a!] : [a!, z!]
      return { name: b.name, first: named(1)[0], plain: ends(leads[0]!).flatMap(named), choice: ends(leads[1]!).flatMap(named) }
    }))
    expect(under('The Networking branch', 'Place, cost').map(r => ({ place: numbers(r[0]!)[0], cost: numbers(r[0]!)[1], opened: r[1] === 'the branch' ? 0 : Number(r[1]), name: r[2], effects: r[3]!.split(', ').map((raises, i) => [raises, numbers(r[4]!)[i]]) })))
      .toEqual(networks.tree[4]!.places.flatMap((p, i) => p.map(s => ({ place: i + 1, cost: s.cost, opened: networks.tree[4]!.after![i], name: s.name, effects: s.effects.map(e => [e.raises, e.bonus]) }))))
    expect(under('Skills that become stronger', 'Skill|Raises').map(r => [r[0], r[1], numbers(r[2]!)[0], numbers(r[3]!)[0]])).toEqual(['twin', 'planes', 'autopilot', 'quick'].map(item => [skillOf(item).name, skillOf(item).effects[0]!.raises, K.skillOf(item, gentle).effects[0]!.bonus, skillOf(item).effects[0]!.bonus]))
    // Jobs, the Challenge and what it brings.
    const kinds = networks.tasks.kinds, of = (length: string, pays: string) => kinds.filter(k => k.length === length && k.pays === pays).map(k => k.name), share = (t: string) => Math.round(Number(t.replace('%', '')) * 100)
    expect(under('Jobs', 'Length|Work').map(r => ({ length: r[0]!.toLowerCase(), seconds: numbers(r[1]!)[0], cyclesBps: share(r[2]!), labBps: share(r[3]!) }))).toEqual(networks.tasks.lengths)
    expect(under('Jobs', 'Length|Work').map(r => [r[4]!.split(', '), r[5]!.split(', ')])).toEqual(networks.tasks.lengths.map(l => [of(l.length, 'cycles'), of(l.length, 'labTime')]))
    expect(rules).toContain(`catalog order decides: ${kinds.map(k => k.name).join(', ')}.`)
    expect(amount(rules.match(/Its goal is ([\d.]+ × 10\^\d+) of normal/)![1]!)).toBe(networks.challenges[0]!.operations)
    expect(under('Breakthroughs', 'Breakthrough|Raises').map(r => [r[0], r[1]!.split(', ').map((raises, i) => ({ raises, bonus: numbers(r[2]!)[i] }))])).toEqual(networks.breakthroughs.map(b => [b.name, b.effects]))
    // Totals that the design states in words.
    const all = steps(networks), sum = (list: { insights: number }[]) => list.reduce((n, s) => n + s.insights, 0), cost = (b: NetworksCatalog['tree'][number]) => b.places.reduce((n, p) => n + p[0]!.cost, 0), paid = sum(all), whole = networks.tree.reduce((n, b) => n + cost(b), 0)
    expect(rules).toContain(`The branch costs ${cost(networks.tree[4]!)} and the tree ${whole}. The steps up to Neural Network V pay ${paid}`)
    expect(rules).toContain(`The ${paid + kinds.length - whole} that are left`); expect(rules).toContain('Server and Supercomputer pay 5 Insights for each step')
    expect(sum(all.slice(0, all.findIndex(s => s.stage === 'dataCenter')))).toBeGreaterThanOrEqual(networks.tree.slice(0, 4).reduce((n, b) => n + cost(b), 0))
  })
  // Everything that the section does not name is as in machines.4.
  // @spec ECO-VER-023
  test('nothing else differs from machines.4', () => {
    const factors = (s: { feature: string; speed: number; prices: number }) => [s.feature, s.speed, s.prices]
    expect(networks.stages.slice(0, 8).map(factors)).toEqual(gentle.stages.map(factors))
    // The two that the section shortens only open sooner.
    for (const [i, s] of networks.stages.slice(0, 8).entries()) expect(BigInt(s.operations)).toBeLessThanOrEqual(BigInt(gentle.stages[i]!.operations))
    expect(networks.stages.slice(0, 6)).toEqual(gentle.stages.slice(0, 6))
    expect(networks.upgrades.slice(0, 14)).toEqual(gentle.upgrades)
    expect(networks.designs.slice(0, 23).map(d => [d.item, d.effects, d.needs.map(n => [n.item, Number(n.count)]), d.baseCost, d.from])).toEqual(gentle.designs.map(d => [d.item, [{ raises: d.raises, bonus: d.bonus, ...(d.grows ? { grows: d.grows } : {}) }], d.needs.map(n => [n.item, n.count]), d.baseCost, d.from]))
    expect([networks.boost, networks.startCycles, networks.awaySeconds, networks.planFrom, networks.planSkill, networks.earlierGoals]).toEqual([gentle.boost, gentle.startCycles, gentle.awaySeconds, gentle.planFrom, gentle.planSkill, gentle.earlierGoals])
    expect(networks.research.filter(p => !['networkTheory', 'quantumAlgorithms'].includes(p.feature))).toEqual(gentle.research)
    expect(networks.parts.slice(0, 3).map(({ limit: _, ...p }) => p)).toEqual(gentle.parts.map(({ limit: _, ...p }) => p))
    expect(networks.milestones.slice(0, 9)).toEqual(gentle.milestones.map(String))
    expect(networks.tree.slice(0, 4).map(b => b.places.map(p => p.map(s => [s.item, s.name, s.cost, s.effects.map(e => e.raises)])))).toEqual(gentle.tree.map(b => b.places.map(p => p.map(s => [s.item, s.name, s.cost, s.effects.map(e => e.raises)]))))
  })
  // @spec ECO-VER-024
  test('a new machine starts without links, jobs, a Challenge or Breakthroughs', () => {
    expect(play([])).toEqual({
      result: 'complete', effects: [], incomeIntervals: expect.any(Number), state: {
        stateVersion: 5, tick: 0, cycles: '100', operations: '0', cyclesRemainder: 0, opsRemainder: 0, speed: '1', priceLevel: '1', cores: '1', memory: '1', supplies: '0', links: '0', upgrades: [], designs: [], cooldownUntil: 0, research: [], unlocks: [],
        jobs: [], steps: 0, insights: 0, skills: [], rebuild: false, orders: { parts: true, upgrades: true, designs: true, reserveBps: 5000 }, goal: { feature: 'logicGate', operations: '1000' },
        tasks: { running: [], finished: [], labSeconds: 0, auto: true }, challengesDone: [], breakthroughs: []
      }
    })
  })
  // Rule 4 runs beside rule 5 on the same machine. Before Networks nothing that they share may differ.
  // @spec ECO-VER-019
  test('before Data Center a machine behaves as under rule 4', () => {
    // The same strengths and Insights in both lists, so that only the rules differ.
    const same = edited(c => { c.stages = c.stages.map((s, i) => i < 8 ? structuredClone(gentle.stages[i]!) : s); for (const b of gentle.tree) for (const p of b.places) for (const s of p) skillOf(s.item, c).effects = structuredClone(s.effects) })
    const shared = ({ links, tasks, challengesDone, breakthroughs, challenge, stateVersion, designs, ...s }: NetworksState) => ({ ...s, stateVersion: 4, cores: Number(s.cores), memory: Number(s.memory), supplies: Number(s.supplies), designs: designs.map(d => ({ item: d.item, bonus: d.bonuses[0] })) })
    const now = (stage: string, changes: Partial<SkillsState>): SkillsState => at4(stage, { goal: goalOf(names[names.indexOf(stage) + 1]!, same), operations: goalOf(stage, same).operations, unlocks: at(stage).unlocks, ...changes })
    const both = (stage: string, changes: Partial<SkillsState>, list: (K.SkillsEvent | NetworksEvent)[]) => {
      const events = list as K.SkillsEvent[]
      const old = now(stage, changes), upgraded: NetworksState = { ...old, stateVersion: 5, cores: String(old.cores), memory: String(old.memory), supplies: String(old.supplies), links: '0', designs: old.designs.map(d => ({ item: d.item, bonuses: [d.bonus] })), tasks: idle, challengesDone: [], breakthroughs: [] }
      const four = K.play(events, { state: old, catalog: { ...gentle, catalogId: 'networks.1' } }), five = play(events.map(x => 'levels' in x.action ? { ...x, action: { ...x.action, levels: String(x.action.levels) } } : x) as never, { state: upgraded, catalog: same })
      expect(shared(five.state)).toEqual(four.state)
      const number = (effects: { kind: string; level?: number; levels?: number; owned?: string; bought?: string }[]) => effects.map(({ owned, bought, ...x }) => ({ ...x, ...(owned ? { level: Number(owned) } : {}), ...(bought ? { levels: Number(bought) } : {}) }))
      expect(number(five.effects)).toEqual(four.effects)
      const { growing: _, growingSkills: __, shares: ___, tasks: ____, ...worth } = present(upgraded, same)
      expect(K.present(old, { ...gentle, catalogId: 'networks.1' })).toMatchObject(worth)
    }
    both('register', { cycles: rich, cores: 30, memory: 24 }, [K.take('memory', 1, '138240'), wait(40), boost(), K.take('trench', 1, '400000', 5), wait(200), gone(9000), wait(3)])
    both('register', { cycles: '9', cores: 50, memory: 30, operations: before(goalOf('adder').operations) }, [wait(30), K.take('supply', 1, '48000000', 9)])
    both('workstation', { cycles: '9'.repeat(40), ...much, cores: 200_000, memory: 200_000, supplies: 200_000, skills: K.knows('orders', 'autoclock', 'labs').map(s => ({ ...s })) }, [planOn(['lowPower', 'lithography', 'parallelism'], rich), gone(9000), wait(400), K.learn('dense'), boost(), gone(20_000)])
    both('server', { cycles: rich, ...much, cores: 500_000, memory: 9, supplies: 9, upgrades: [own('capacitor', 20), own('cooler', 5)], skills: K.knows('labs', 'notes', 'refinement', 'secondLab', 'dense') }, [boost(), begin('parallelism', String(200n * BigInt(at('server').priceLevel))), gone(5000), boost(200), K.rebuild(['dense', 'labs']), gone(20_000)])
    // Every skill of both sides, and everything that skills act on: designs that grow, upgrades and projects of every kind.
    const price = BigInt(gentle.research[0]!.baseCost) * 3n ** BigInt(gentle.research[0]!.costPower) * BigInt(at('server').priceLevel)
    const full = { cycles: String(price * 2n), speed: '1', ...much, cores: 50_000, memory: 40_000, supplies: 30_000, upgrades: K.skills.upgrades.map(u => own(u.item, 3)), designs: gentle.designs.map(d => ({ item: d.item, bonus: d.bonus })), research: gentle.research.map(p => ({ feature: p.feature, level: 2, bonusBps: 2 * p.bonusBps })) }
    const all = gentle.tree.flatMap(b => b.places.flatMap(p => p.map(s => s.item))), first = gentle.tree.map(b => b.places.at(-1)![0]!.item), second = gentle.tree.map(b => b.places.at(-1)![1]!.item)
    for (const [mine, learnt] of [[first, first[2]!], [second, second[3]!]] as const) both('server', { ...full, skills: K.knows(...all.filter(x => x !== learnt && !(mine === first ? second : first).includes(x))) }, [boost(), begin('parallelism', String(price)), K.learn(learnt, 30), wait(500), gone(9000), gone(20_000)])
  })
})

describe('what earlier rules say and still holds', () => {
  const job = (feature: string, level: number, dueTick: number) => ({ startId: 'j', feature, level, dueTick, paid: '1', bonusBps: 500 })
  // @spec ECO-LAB-009, ECO-SLOT-006
  test('a dropped skill never makes a running project longer', () => {
    const s = busy({ skills: knows(...path('quick')), jobs: [job('cooling', 1, 601)] }), kept = path('quick').slice(0, -1)
    const r = after([act({ kind: 'rebuild', skills: kept, quotedInsights: kept.reduce((n, item) => n + skillOf(item).cost, 0) })], { state: s })
    expect(r.skills.map(k => k.item)).not.toContain('quick'); expect(r.jobs[0]!.dueTick).toBe(601)
    expect(after([learn('quick')], { state: { ...s, skills: knows(...kept) } }).jobs[0]!.dueTick).toBe(151)
  })
  // @spec ECO-PLAN-016
  test('the research plan goes with its skill, and only then', () => {
    const skill = networks.planSkill!, plan = { order: ['cooling'], ceiling: '1' }, s = busy({ skills: knows(...path(skill), 'dense'), plan }), tree = (skills: string[]) => after([act({ kind: 'rebuild', skills, quotedInsights: skills.reduce((n, item) => n + skillOf(item).cost, 0) })], { state: s })
    expect(tree(path(skill)).plan).toEqual(plan); expect(tree(['dense'])).not.toHaveProperty('plan')
  })
  // @spec ECO-LAB-001, ECO-LAB-008
  test('two levels of one project run side by side and end in order', () => {
    const s = busy({ skills: knows(...path('secondLab')), jobs: [job('parallelism', 4, 100_000)] }), price = String(200n * 5n * BigInt(s.priceLevel))
    const r = after([begin('parallelism', price)], { state: s })
    expect(r.jobs).toMatchObject([{ level: 4, dueTick: 100_000 }, { level: 5, dueTick: 100_000, paid: price }])
    // On its own it takes its usual time.
    expect(after([begin('parallelism', price)], { state: { ...s, jobs: [job('parallelism', 4, 5)] } }).jobs[1]!.dueTick).toBe(180 * 5 / 2)
  })
  // @spec ECO-SKILL-003
  test('a skill that only helps links waits for links', () => {
    const c = edited(c => { c.catalogId = 'networks.9'; skillOf('dense', c).effects = [{ raises: 'link', bonus: 5000 }] }), can = (stage: string) => ask(at(stage, much), { kind: 'learn', item: 'dense' }, c)
    expect(can('supercomputer')).toEqual(no('locked')); expect(can('dataCenter')).toMatchObject({ allowed: true })
  })
  // @spec ECO-AUTO-007
  test('orders keep the reserve to the last Cycle', () => {
    const design = networks.designs.find(d => d.item === 'copper')!, price = BigInt(design.baseCost)
    const s = at('register', { priceLevel: '1', cores: '4', orders: { parts: false, upgrades: false, designs: true, reserveBps: 5000 }, ...much, skills: knows('orders'), away: { used: 3599, allowance: 28_800 } })
    // What it has at the moment of the order, after the last second of income.
    const left = (cycles: bigint) => { const milli = cycles * 1000n - BigInt(present(s).away.rates.cyclesMilli); return after([gone(1)], { state: { ...s, cycles: String(milli / 1000n), cyclesRemainder: Number(milli % 1000n) } }) }
    expect(left(2n * price).designs.map(d => d.item)).toEqual(['copper']); expect(left(2n * price - 1n)).toMatchObject({ designs: [], cycles: String(2n * price - 1n) })
  })
})

describe('numbers of parts', () => {
  const large = (changes: Partial<NetworksState> = {}) => at('neuralNetwork', { cycles: '9'.repeat(200), cores: e(12, 30), memory: e(3, 25), supplies: e(1, 16), links: e(7, 40), ...changes })
  // @spec ECO-COUNT-001, ECO-NUM-003
  test('they are exact far beyond what an integer holds', () => {
    const s = large(), many = '123456789012345678901', price = buying(s, 'memory', many).price, r = play([take('memory', many, price)], { state: s })
    expect(r.state.memory).toBe(String(BigInt(e(3, 25)) + BigInt(many)))
    expect(r.effects).toEqual([{ sourceId: expect.any(String), kind: 'purchase', targetId: 'memory', cyclesDelta: `-${price}`, owned: r.state.memory, tick: 0, ordinal: 0 }])
    expect(after([wait(5)], { state: r.state }).memory).toBe(r.state.memory)
    // A need is met by exactly its number.
    const layers = networks.designs.find(d => d.item === 'layers')!.needs[0]!.count
    expect(ask(large({ cores: layers }), { kind: 'buy', item: 'layers', levels: '1' })).toMatchObject({ allowed: true })
    expect(ask(large({ cores: String(BigInt(layers) - 1n) }), { kind: 'buy', item: 'layers', levels: '1' })).toEqual(no('locked'))
  })
  // @spec ECO-COUNT-001
  test.each(networks.milestones.slice(-3))('production doubles at %s of a part', milestone => {
    const rate = (cores: bigint) => base('dataCenter', { cores: String(cores), memory: '1', supplies: '1', links: '0' }) , m = BigInt(milestone), few = rate(m - 1n), full = rate(m)
    // The other parts add the same small amount to both.
    expect(full - 10_000n).toBe((few - 10_000n) / (m - 1n) * m * 2n)
  })
  // @spec ECO-COUNT-002
  test('any number of levels costs the sum of its levels', () => {
    const s = at('adder', { priceLevel: '1' }), sum = (from: bigint, n: bigint, price: bigint) => { let all = 0n; for (let i = from; i < from + n; i++) all += price * i * i; return String(all) }
    for (const n of [1n, 2n, 37n, 400n]) expect(buying({ ...s, cores: '17' }, 'core', String(n)).price).toBe(sum(17n, n, 40n))
    // Two halves cost as much as the whole, where nobody can count level by level.
    const half = '60000000000000000000', first = buying(large(), 'core', half), rest = buying(large({ cores: String(BigInt(large().cores) + BigInt(half)) }), 'core', half)
    expect(BigInt(first.price) + BigInt(rest.price)).toBe(BigInt(buying(large(), 'core', e(12, 19)).price))
    // The closed formula on numbers of thirty digits: n(n+1)(2n+1)/6.
    const f = (n: bigint) => (n - 1n) * n * (2n * n - 1n) / 6n, own_ = BigInt(large().links), more = BigInt(e(5, 20))
    expect(buying(large(), 'link', String(more)).price).toBe(String(30n * (f(own_ + more) - f(own_)) * BigInt(large().priceLevel)))
  })
  // @spec ECO-COUNT-002
  test('a price with points off is rounded up once, at the end', () => {
    // 40 for the first level and 160 for the second, at 95% times 45%.
    const s = at('dataCenter', { priceLevel: '1', cores: '1', research: [done('lithography', 1)], designs: built('leasing') }), off = 9500n * BigInt(10_000 - built('leasing')[0]!.bonuses[0]!), up = (n: bigint) => String((n * off + 10n ** 8n - 1n) / 10n ** 8n)
    expect(40n * off % 10n ** 8n).not.toBe(0n)
    expect([1, 2, 7].map(n => buying(s, 'core', n).price)).toEqual([up(40n), up(200n), up(40n * 140n)])
  })
  // @spec ECO-COUNT-002
  test('the limit of a part is the last one that can be bought', () => {
    const limit = BigInt(networks.parts[0]!.limit), s = large({ cores: String(limit - 5n), cycles: '9'.repeat(255) })
    expect(ask(s, { kind: 'buy', item: 'core', levels: '5' })).toMatchObject({ allowed: true, most: '5' })
    expect(ask(s, { kind: 'buy', item: 'core', levels: '6' })).toEqual(no('maxLevel'))
    expect(ask({ ...s, cores: String(limit) }, { kind: 'buy', item: 'core', levels: '1' })).toEqual(no('maxLevel'))
  })
  // @spec ECO-COUNT-003
  test('a number of levels is a canonical amount above zero, and an integer in earlier rules', () => {
    const s = at('register', { cycles: rich }), buy = (levels: unknown, item = 'core') => attempt([act({ kind: 'buy', item, levels, quotedCost: '320' } as never)], { state: s })
    expect(buy('1')).toMatchObject({ result: 'complete' })
    for (const wrong of ['0', '', '01', '+1', '-1', '1.5', '1e3', ' 1', 1, 0, null, '9'.repeat(257)]) for (const item of ['core', 'clock', 'copper']) expect(buy(wrong, item), `${wrong} of ${item}`).toEqual(fault('malformed'))
    expect(ask(s, { kind: 'buy', item: 'core', levels: '0' })).toEqual(fault('malformed'))
    expect(K.attempt([K.act({ kind: 'buy', item: 'core', levels: '1', quotedCost: '320' } as never)], { state: at4('register', { cycles: rich }) })).toEqual(fault('malformed'))
  })
  // @spec ECO-COUNT-004
  test('a quote names the largest number that the balance pays for', () => {
    for (const cycles of [e(1, 160), '9'.repeat(150), String(3n ** 330n)]) for (const [item] of PARTS) {
      const s = large({ cycles }), q = offered(s, { kind: 'buy', item, levels: '1' }) as ReturnType<typeof buying>, most = BigInt(q.most)
      expect(most).toBeGreaterThan(10n ** 5n)
      expect(BigInt(buying(s, item, String(most)).price)).toBeLessThanOrEqual(BigInt(cycles))
      expect(BigInt(buying(s, item, String(most + 1n)).price)).toBeGreaterThan(BigInt(cycles))
    }
    expect((offered(at('register', { cycles: '320' }), { kind: 'buy', item: 'core', levels: '1' }) as ReturnType<typeof buying>).most).toBe('1')
  })
  // @spec ECO-COUNT-005
  test.skipIf(beyondOracle)('10^20 levels are answered within 100 milliseconds', () => {
    const s = large(), many = e(1, 20), price = buying(s, 'core', many).price, took = (work: () => void) => { const t = performance.now(); work(); return performance.now() - t }
    const best = (work: () => void) => Math.min(...Array.from({ length: 5 }, () => took(work)))
    expect(best(() => buying(s, 'core', many))).toBeLessThan(100)
    expect(best(() => play([take('core', many, price)], { state: s }))).toBeLessThan(100)
  })
  // @spec ECO-COUNT-006
  test('what grows with a part counts its full steps up to the highest value', () => {
    const c = edited(c => { c.catalogId = 'networks.9'; c.designs.find(d => d.item === 'grid')!.effects = [{ raises: 'link', bonus: 150, grows: { with: 'link', every: 10_000_000, most: 20_000 } }]; skillOf('dense', c).effects = [{ raises: 'production', bonus: 5, grows: { with: 'link', every: 10_000_000_000 } }] })
    const grows = (links: string) => { const o = present(at('dataCenter', { links, ...much }), c); return [o.growing.find(g => g.item === 'grid')!.bonuses, o.growingSkills.find(g => g.item === 'dense')!.bonuses] }
    expect(grows('9999999')).toEqual([[0], [0]]); expect(grows('10000000')).toEqual([[150], [0]]); expect(grows('1339999999')).toEqual([[133 * 150], [0]])
    expect(grows('1340000000')).toEqual([[20_000], [0]]); expect(grows(e(1, 13))).toEqual([[20_000], [5000]]); expect(grows('123456789012345678')).toEqual([[20_000], [12_345_678 * 5]])
  })
  // @spec ECO-GAIN-006, ECO-SKILL-008, ECO-SKILL-009, ECO-SKILL-010
  test('what grows with research or designs counts one more than there are, and what grows with skills counts itself once', () => {
    const grows = (changes: Partial<NetworksState>) => { const o = present(busy(changes)), of = (all: typeof o.growing, item: string) => all.find(g => g.item === item)!.bonuses[0]!; return [of(o.growing, 'knowledge'), ...['notes', 'tuning', 'teamwork'].map(item => of(o.growingSkills, item))] }
    expect(grows({ designs: [], research: [] })).toEqual([100, 200, 200, 500])
    expect(grows({ designs: built('copper', 'refresh'), research: [done('parallelism', 3), done('lithography', 1)], skills: knows('twin', 'notes') })).toEqual([500, 1000, 600, 1500])
    expect(grows({ designs: built('copper', 'refresh', 'knowledge'), skills: knows('twin', 'notes', 'teamwork') })).toEqual([400, 800, 800, 1500])
  })
})

describe('links', () => {
  // @spec ECO-LINK-001, ECO-GAIN-001, ECO-GAIN-002
  test('they add their own contribution to that of the other parts', () => {
    const three = base('dataCenter', { cores: '10', memory: '10', supplies: '10', links: '0' })
    expect(three).toBe(150_000n)
    expect(base('dataCenter', { cores: '10', memory: '10', supplies: '10', links: '7' })).toBe(three + 7n * 30_000_000n * 1000n)
    expect(base('dataCenter', { cores: '10', memory: '10', supplies: '10', links: '25' })).toBe(three + 25n * 30_000_000n * 2n * 1000n)
    // Before their stage nothing counts them.
    expect(base('supercomputer', { cores: '10', memory: '10', supplies: '10', links: '7' })).toBe(three)
    const o = present(at('dataCenter', { cores: '3000000', memory: '1000000', supplies: '1000000', links: '1' }))
    expect(o.shares.map(x => x.item)).toEqual(['core', 'memory', 'supply', 'link'])
    expect(o.shares.reduce((n, x) => n + x.bps, 0)).toBeGreaterThan(9995)
    expect(present(at('supercomputer')).shares.map(x => x.item)).toEqual(['core', 'memory', 'supply'])
  })
  // @spec ECO-LINK-002
  test('the stage brings as many as the machine has cores', () => {
    const s = at('supercomputer', { cores: '1234567890123', operations: before(goalOf('dataCenter').operations) }), r = play([wait(1)], { state: s })
    expect(r.state.links).toBe('1234567890123')
    expect(r.effects.filter(x => x.kind === 'grant')).toEqual([{ sourceId: 'dataCenter', kind: 'grant', targetId: 'link', owned: '1234567890123', tick: 1, ordinal: expect.any(Number) }])
    const more = play([wait(1)], { state: { ...s, links: '9999999999999' } })
    expect(more.state.links).toBe('9999999999999'); expect(more.effects.filter(x => x.kind === 'grant')).toEqual([])
    // Power still arrives with Adder.
    const early = play([wait(1)], { state: at('register', { cores: '30', operations: before(goalOf('adder').operations) }) })
    expect(early.state).toMatchObject({ supplies: '30', links: '0' })
    expect(early.effects.filter(x => x.kind === 'grant')).toMatchObject([{ targetId: 'supply', owned: '30' }])
  })
  // @spec ECO-LINK-003
  test('nobody can buy one before', () => {
    expect(ask(at('supercomputer', { cycles: rich }), { kind: 'buy', item: 'link', levels: '1' })).toEqual(no('locked'))
    expect(attempt([take('link', 1, '30')], { state: at('supercomputer', { cycles: rich }) })).toEqual(refused('locked'))
    expect(ask(at('dataCenter', { cycles: rich }), { kind: 'buy', item: 'link', levels: '1' })).toMatchObject({ allowed: true, price: String(30n * BigInt(at('dataCenter').priceLevel)) })
  })
  // @spec ECO-LINK-004
  test.each(names.slice(7))('every part raises both rates at %s', stage => {
    // As a machine of the design is when it arrives, and one with a hundred times as much of three parts.
    const sizes = [e(1, 6), e(1, 12), e(1, 24)]
    for (const size of sizes) for (const [item, field] of PARTS) {
      if (item === 'link' && stage === 'supercomputer') continue
      const s = at(stage, { cores: `${size}00`, memory: `${size}00`, supplies: `${size}00`, links: stage === 'supercomputer' ? '0' : `${size}00`, [field]: size }), levels = String(BigInt(size) / 10n), q = buying(s, item, levels)
      for (const rate of ['operationsMilli', 'cyclesMilli'] as const) expect(BigInt(q.rates[rate]), `${item} ${rate}`).toBeGreaterThan(BigInt(q.present.rates[rate]))
    }
  })
  /** Everything that a purchase can make better. */
  const worth = (s: NetworksState, c = networks) => { const o = present(s, c); return { operations: BigInt(o.rates.operationsMilli), cycles: BigInt(o.rates.cyclesMilli), awayOps: BigInt(o.away.rates.operationsMilli), awayCycles: BigInt(o.away.rates.cyclesMilli), awaySeconds: BigInt(o.away.seconds), overclock: BigInt(o.overclock.seconds * o.overclock.opsBps), price: -BigInt(o.partPrices), time: -BigInt(o.researchTime), slots: BigInt(o.tasks.slots), pay: BigInt(o.tasks.pay), work: BigInt(o.tasks.work), labs: BigInt(o.labs) } }
  const gains = (a: NetworksState, b: NetworksState, what: string) => { const x = worth(a), y = worth(b), keys = Object.keys(x) as (keyof typeof x)[]; expect(keys.some(k => y[k] > x[k]), `${what} adds something`).toBe(true); expect(keys.filter(k => y[k] < x[k]), `${what} takes nothing`).toEqual([]) }
  // @spec ECO-LINK-005, ECO-GAIN-012
  test('every upgrade, design, project and Breakthrough adds something', () => {
    const s = at('neuralNetwork', { cycles: '9'.repeat(230), ...much, cores: e(1, 24), memory: e(1, 24), supplies: e(1, 24), links: e(1, 24), upgrades: [own('clock', 10)], challengesDone: ['firstThought'], challenge: undefined })
    for (const u of networks.upgrades) { const q = buying(s, u.item); gains(s, after([take(u.item, 1, q.price)], { state: s }), u.name) }
    for (const d of networks.designs) { const q = buying(s, d.item); gains(s, after([take(d.item, 1, q.price)], { state: s }), d.name) }
    for (const p of networks.research) gains(s, { ...s, research: [done('parallelism', 1), { feature: p.feature, level: 1, bonusBps: p.bonusBps }].slice(p.feature === 'parallelism' ? 1 : 0).filter((x, i, l) => l.findIndex(y => y.feature === x.feature) === i) } as NetworksState, p.name)
    for (const b of networks.breakthroughs) gains(s, after([act({ kind: 'chooseBreakthrough', item: b.item })], { state: s }), b.name)
  })
  // @spec ECO-NET-004
  test('what raises links leaves the other parts alone', () => {
    const s = { cores: '1000000000', memory: '1', supplies: '1', links: '100' }, none = base('edgeNetwork', { ...s, links: '0' }), links = base('edgeNetwork', s) - none
    const with_ = (more: Partial<NetworksState>, catalog?: NetworksCatalog) => base('edgeNetwork', { ...s, ...much, ...more }, catalog) - none
    expect(with_({ upgrades: [{ item: 'fiber', level: 1, bonus: 200 }] })).toBe(links * 10_200n / 10_000n)
    expect(with_({ designs: built('backbone') })).toBe(links * 45_000n / 10_000n)
    expect(with_({ breakthroughs: broke('photonic') })).toBe(links * 7n)
    expect(with_({ skills: [{ item: 'lanes', cost: 11, bonuses: [20_000] }] }, raising('lanes', { raises: 'link', bonus: 20_000 }))).toBe(links * 3n)
    expect(with_({ designs: built('backbone'), upgrades: [{ item: 'fiber', level: 1, bonus: 200 }], breakthroughs: broke('photonic') })).toBe(links * 45n * 102n * 7n / 1000n)
  })
})

describe('stages and designs', () => {
  // @spec ECO-NET-001
  test('Compute Grid makes an absence four hours longer', () => {
    const away = (stage: string, coolers: number) => after([gone(100_000)], { state: at(stage, { upgrades: coolers ? [own('cooler', coolers)] : [] }) }).away
    expect(away('edgeNetwork', 24)).toEqual({ used: 28_800, allowance: 28_800 })
    expect(away('computeGrid', 24)).toEqual({ used: 43_200, allowance: 43_200 })
    expect(away('neuralNetwork', 0)).toEqual({ used: 21_600, allowance: 21_600 })
    expect([present(at('edgeNetwork')).away.seconds, present(at('computeGrid')).away.seconds]).toEqual([7200, 21_600])
    const two = edited(c => { c.stages[10]!.awaySeconds = 100; c.stages[8]!.awaySeconds = 11 })
    expect(present(at('computeGrid'), two).away.seconds).toBe(7200 + 100 + 11)
  })
  // @spec ECO-NET-002, ECO-AWAY-009
  test('an absence that reaches it keeps its length', () => {
    const r = after([gone(50)], { state: at('edgeNetwork', { operations: before(goalOf('computeGrid').operations) }) })
    expect(r.unlocks.at(-1)!.feature).toBe('computeGrid'); expect(r.away).toEqual({ used: 50, allowance: 7200 })
    expect(after([wait(1), gone(1)], { state: r }).away).toEqual({ used: 1, allowance: 21_600 })
  })
  // @spec ECO-NET-003
  test('a design with two effects multiplies both parts, each by its own factor', () => {
    const s = at('dataCenter', { cycles: rich, cores: e(1, 13), memory: e(1, 13), supplies: '1', links: '1' }), q = buying(s, 'blades'), r = after([take('blades', 1, q.price)], { state: { ...s, cycles: '9'.repeat(230) } })
    expect(r.designs).toEqual([{ item: 'blades', bonuses: [30_000, 30_000] }])
    const part = (which: 'cores' | 'memory', state: NetworksState) => { const with_ = (n: string) => base('dataCenter', { designs: state.designs, cores: '1', memory: '1', supplies: '0', links: '0', [which]: n }); return with_('11') - with_('1') }
    expect(part('cores', r)).toBe(4n * part('cores', s)); expect(part('memory', r)).toBe(4n * part('memory', s))
    // Different strengths, side by side with a design for one of them.
    const c = edited(c => { c.designs.find(d => d.item === 'blades')!.effects = [{ raises: 'core', bonus: 5000 }, { raises: 'cycles', bonus: 20_000 }] }), o = present(at('dataCenter', { speed: '1', cores: '10', memory: '1', supplies: '0', links: '0', designs: [...built('copper'), { item: 'blades', bonuses: [5000, 20_000] }] }), c)
    expect(o.rates).toEqual({ operationsMilli: '230000', cyclesMilli: '690000' }) // 50 × 3 × 1.5 and 5 of memory, and three times that
  })
})

describe('branches that split', () => {
  const can = (item: string, skills: string[], changes: Partial<NetworksState> = {}, catalog = networks) => ask(busy({ skills: knows(...skills), ...changes }), { kind: 'learn', item }, catalog)
  // @spec ECO-PATH-001
  test.each(list.map(s => [s.item]))('%s waits for the skill that opens it, and for no other', item => {
    const way = path(item).slice(0, -1), opener = way.at(-1)
    expect(can(item, way)).toMatchObject({ allowed: true })
    if (opener) expect(can(item, way.slice(0, -1))).toEqual(no('locked'))
    // All other skills of the branch do not help.
    const b = networks.tree.find(b => b.places.some(p => p.some(s => s.item === item)))!, others = b.places.filter(p => !p.some(s => s.item === item)).map(p => p[0]!.item).filter(x => x !== opener)
    if (opener) expect(can(item, others)).toEqual(no('locked'))
  })
  // @spec ECO-PATH-002
  test('without named openers a branch is a row', () => {
    const row = edited(c => { delete c.tree[0]!.after })
    expect(can('masks', ['dense'])).toMatchObject({ allowed: true }); expect(can('masks', ['dense'], {}, row)).toEqual(no('locked'))
    expect(can('wide', ['dense'], {}, row)).toMatchObject({ allowed: true }); expect(can('masks', ['dense', 'wide', 'planes'], {}, row)).toMatchObject({ allowed: true })
  })
  // @spec ECO-PATH-003
  test('after the first skill both paths are open, in any order', () => {
    for (const { places, after: opens } of networks.tree) {
      const first = places[0]![0]!.item, next = places.filter((_, i) => opens![i] === 1).map(p => p[0]!.item)
      expect(next).toHaveLength(2)
      for (const order of [next, [...next].reverse()]) expect(after([first, ...order].map(item => learn(item)), { state: busy() }).skills.map(s => s.item).sort()).toEqual([first, ...next].sort())
    }
  })
  // @spec ECO-PATH-004
  test('the branch opens with Data Center II', () => {
    const step = steps().find(s => s.id === 'dataCenter.2')!, s = busy({ ...at('dataCenter'), cycles: rich, ...much })
    expect(ask(s, { kind: 'learn', item: 'lanes' })).toEqual(no('locked'))
    expect(ask(s, { kind: 'learn', item: 'dense' })).toMatchObject({ allowed: true })
    const r = after([wait(1)], { state: { ...s, operations: before(step.operations) } })
    expect(r.steps).toBe(s.steps + 1); expect(ask(r, { kind: 'learn', item: 'lanes' })).toMatchObject({ allowed: true })
    // It is the step that counts, so a save that was paid for it earlier is not asked again.
    expect(ask({ ...s, steps: s.steps + 1 }, { kind: 'learn', item: 'lanes' })).toMatchObject({ allowed: true })
  })
  // @spec ECO-PATH-005, ECO-PATH-006
  test('one effect that can act is enough, and jobs must be open for those that only help them', () => {
    const at_ = (stage: string, item: string, catalog = networks) => ask(at(stage, { cycles: rich, ...much, steps: at(stage).steps + 1, skills: knows(...path(item).slice(0, -1)) }), { kind: 'learn', item }, catalog)
    expect(at_('dataCenter', 'secondJob')).toMatchObject({ allowed: true }); expect(at_('dataCenter', 'autoJobs')).toMatchObject({ allowed: true }); expect(at_('dataCenter', 'priority')).toMatchObject({ allowed: true })
    expect(at_('dataCenter', 'reputation')).toEqual(no('locked')); expect(at_('edgeNetwork', 'reputation')).toMatchObject({ allowed: true })
    for (const raises of ['taskPay', 'taskWork', 'autoTasks'] as const) expect(at_('dataCenter', 'lanes', raising('lanes', { raises, bonus: 1 }, { raises: 'taskPay', bonus: 9 })), raises).toEqual(no('locked'))
    // Two older kinds that both have nothing to act on.
    const idle_ = raising('lanes', { raises: 'projects', bonus: 9 }, { raises: 'levels', bonus: 9 })
    expect(at_('dataCenter', 'lanes', idle_)).toEqual(no('locked')); expect(can('lanes', [], {}, idle_)).toMatchObject({ allowed: true })
  })
  // @spec ECO-PATH-007
  test.each(list.map(s => [s.item]))('%s adds something', item => {
    const s = busy({ skills: knows(...path(item).slice(0, -1)), steps: steps().length }), a = offered(s, { kind: 'learn', item }), b = a.present
    const better = [a.rates.operationsMilli !== b.rates.operationsMilli, a.rates.cyclesMilli !== b.rates.cyclesMilli, a.away.seconds > b.away.seconds, a.away.rates.cyclesMilli !== b.away.rates.cyclesMilli, a.overclock.seconds > b.overclock.seconds, a.overclock.opsBps > b.overclock.opsBps, a.partPrices < b.partPrices, a.researchTime < b.researchTime, a.labs > b.labs, a.tasks.slots > b.tasks.slots, a.tasks.pay > b.tasks.pay, a.tasks.work > b.tasks.work]
    const alone = (skills: NetworksState['skills']) => { const r = play([gone(21_600)], { state: { ...s, skills, orders: { ...allOrders, parts: true } } }); return [BigInt(r.state.operations), r.effects.filter(x => x.kind === 'taskStarted').length] as const }
    const taught = after([learn(item)], { state: s }).skills
    expect(better.some(Boolean) || alone(taught)[0] > alone(s.skills)[0] || alone(taught)[1] > alone(s.skills)[1]).toBe(true)
    if (item === 'autoJobs') expect(alone(taught)[1]).toBeGreaterThan(alone(s.skills)[1])
  })
  // @spec ECO-PATH-008
  test('a rebuild must name what opens each skill', () => {
    const tree = (skills: string[], changes: Partial<NetworksState> = {}, catalog = networks) => ask(busy({ skills: knows('dense'), ...changes }), { kind: 'rebuild', skills }, catalog)
    expect(tree(['dense', 'masks', 'scaling'])).toMatchObject({ allowed: true }); expect(tree(['lanes', 'autoJobs', 'priority'])).toMatchObject({ allowed: true })
    for (const wrong of [['masks'], ['dense', 'planes'], ['dense', 'wide', 'planes', 'twin'], ['lanes', 'bundles'], ['lanes', 'autoJobs', 'bundles', 'priority']]) expect(tree(wrong), wrong.join()).toEqual(no('locked'))
    expect(tree(['dense', 'masks'], {}, edited(c => { delete c.tree[0]!.after }))).toEqual(no('locked'))
    const { steps: at_, unlocks, operations } = at('dataCenter')
    expect(tree(['dense', 'lanes'], { steps: at_, unlocks, operations })).toEqual(no('locked'))
    expect(tree(['lanes', 'secondJob', 'reputation'], { steps: at_ + 1, unlocks, operations })).toEqual(no('locked'))
  })
})

describe('quotes', () => {
  // @spec ECO-CON-028
  test('they show the machine before and after, for four parts', () => {
    const s = busy({ challengesDone: ['firstThought'] })
    for (const q of [buying(s, 'link', 10), offered(s, { kind: 'learn', item: 'lanes' }), offered(s, { kind: 'startResearch', item: 'networkTheory' }), offered(s, { kind: 'overclock' })]) for (const o of [q, q.present]) {
      expect(o.shares.map(x => x.item)).toEqual(['core', 'memory', 'supply', 'link'])
      expect(o).toMatchObject({ rates: { operationsMilli: expect.any(String) }, away: { seconds: expect.any(Number) }, overclock: { seconds: expect.any(Number) }, partPrices: expect.any(Number), researchTime: expect.any(Number), labs: 1, tasks: { slots: 1, work: 1_000_000 } })
      expect(o.growing.map(g => g.item)).toEqual(networks.designs.filter(d => d.effects.some(e => e.grows)).map(d => d.item)); expect(o.growingSkills.map(g => g.item)).toEqual(['notes', 'tuning', 'teamwork'])
    }
    // What it promises is what the machine then has.
    for (const [action, quote] of [[(p: string) => take('link', 10, p), buying(s, 'link', 10)], [() => learn('lanes'), offered(s, { kind: 'learn', item: 'lanes' })]] as const) {
      const { present: _, price, allowed: __, ...promised } = quote as never as Record<string, unknown>, now = present(after([action(price as string)], { state: { ...s, cycles: '9'.repeat(230) } })) as never as Record<string, unknown>
      for (const k of Object.keys(now)) expect(promised[k], k).toEqual(now[k])
    }
    expect(offered(s, { kind: 'learn', item: 'lanes' }).insights).toBe(11)
    const paid = busy({ skills: knows('lanes', 'secondJob') }), taught = offered(paid, { kind: 'learn', item: 'reputation' })
    expect([taught.present.tasks, taught.tasks]).toEqual([{ slots: 2, pay: 1_000_000, work: 1_000_000 }, { slots: 2, pay: 2_000_000, work: 1_000_000 }])
  })
  // @spec ECO-CON-030
  test('a Breakthrough shows both and has no price', () => {
    const s = busy({ challengesDone: ['firstThought'] }), q = offered(s, { kind: 'chooseBreakthrough', item: 'errorFree' })
    expect(q).not.toHaveProperty('price'); expect(q).not.toHaveProperty('insights')
    expect([q.present.tasks, q.tasks]).toEqual([{ slots: 1, pay: 1_000_000, work: 1_000_000 }, { slots: 1, pay: 2_500_000, work: 2_000_000 }])
    const { present: now, allowed: _, ...rest } = q
    expect(present(s)).toEqual(now); expect(present(after([act({ kind: 'chooseBreakthrough', item: 'errorFree' })], { state: s }))).toEqual(rest)
    expect(ask(busy(), { kind: 'chooseBreakthrough', item: 'errorFree' })).toEqual(no('locked'))
  })
})

describe('moving a save to rule 5', () => {
  const old = (stage: string, changes: Partial<SkillsState> = {}) => at4(stage, { goal: goalOf(stage === 'supercomputer' ? stage : names[names.indexOf(stage) + 1]!), operations: goalOf(stage).operations, unlocks: at(stage).unlocks, ...changes })
  // @spec ECO-MOVE-028, ECO-MOVE-029, ECO-MOVE-030
  test('it keeps everything and begins without anything new', () => {
    const s = old('server', {
      tick: 77, cycles: '123', cyclesRemainder: 4, opsRemainder: 5, cores: 1_234_567, memory: 9, supplies: 8, upgrades: [K.own('cooler', 3)], designs: D.built('copper', 'grid'), research: [done('parallelism', 3)], cooldownUntil: 90, rebuild: false, insights: 100, steps: at4('server').steps + 2,
      jobs: [{ startId: 'j', feature: 'cooling', level: 1, dueTick: 900, paid: '5', bonusBps: 500 }], boost: { startId: 'b', endTick: 99, cyclesBps: 90_000, opsBps: 90_000 }, away: { used: 6, allowance: 7000 }, plan: { order: ['cooling', 'parallelism'], ceiling: '77' }, orders: { parts: false, upgrades: true, designs: false, reserveBps: 77 }, skills: K.knows('dense', 'labs')
    })
    const { designs, cores, memory, supplies, stateVersion: _, ...kept } = s, r = play([], { state: s })
    expect(r.state).toEqual({ ...kept, stateVersion: 5, cores: '1234567', memory: '9', supplies: '8', links: '0', designs: designs.map(d => ({ item: d.item, bonuses: [d.bonus] })), tasks: { running: [], finished: [], labSeconds: 0, auto: true }, challengesDone: [], breakthroughs: [] })
    expect(r.effects).toEqual([])
    // The move comes before any second.
    expect(after([wait(1)], { state: s })).toEqual(after([wait(1)], { state: r.state }))
  })
  // @spec ECO-MOVE-031
  test('a machine that waited gets everything it has earned, once', () => {
    const third = steps().find(s => s.id === 'edgeNetwork.3')!, s = old('supercomputer', { tick: 9, operations: third.operations, cycles: '5', cores: 777, memory: 5, supplies: 5, steps: steps().findIndex(x => x.id === 'dataCenter.1'), insights: 58, skills: K.knows('dense', 'twin').map(k => ({ ...k, cost: 1 })) }), r = play([], { state: s })
    expect(r.effects.map(x => [x.kind, x.targetId, x.tick])).toEqual([['unlock', 'dataCenter', 9], ['grant', 'link', 9], ['unlock', 'edgeNetwork', 9], ['steps', 'edgeNetwork', 9]])
    const { speed, priceLevel, steps: count } = at('edgeNetwork')
    expect(r.state).toMatchObject({ links: '777', speed, priceLevel, cycles: '32000', steps: count + 2, goal: goalOf('computeGrid'), insights: steps().slice(0, count + 2).reduce((n, x) => n + x.insights, 0) })
    // Learned skills take the strength of the new list.
    expect(r.state.skills).toEqual(knows('dense', 'twin').map(k => ({ ...k, cost: 1 }))); expect(r.state.skills[1]!.bonuses).toEqual([25_000])
    expect(play([], { state: r.state })).toMatchObject({ state: r.state, effects: [] })
    // The first list pays its steps, also those of stages that now pay more.
    const paid = old('supercomputer', { insights: 58, steps: 26 }), more = after([], { state: paid })
    expect(more.insights).toBeGreaterThan(58)
    // A goal that rose multiplies the machine before stages are counted.
    const higher = play([], { state: old('server', { goal: { feature: 'supercomputer', operations: String(BigInt(goalOf('supercomputer').operations) / 4n) }, operations: before(String(BigInt(goalOf('supercomputer').operations) / 4n)) }) })
    expect(higher.effects.map(x => [x.kind, x.level]).slice(0, 1)).toEqual([['goal', 4]]); expect(higher.state.unlocks.at(-1)!.feature).toBe('server')
  })
  // @spec ECO-GOAL-004, ECO-MOVE-031
  test('a machine that is past a goal that came down gets that stage at once', () => {
    const [server, last] = [gentle.stages[6]!, gentle.stages[7]!], s = old('server', { goal: { feature: last.feature, operations: last.operations }, operations: goalOf('supercomputer').operations, cycles: '7', steps: steps().findIndex(x => x.id === 'server.5') + 1 })
    expect(BigInt(server.operations) < BigInt(s.operations) && BigInt(s.operations) < BigInt(last.operations)).toBe(true)
    const r = play([], { state: s })
    expect(r.effects.map(x => [x.kind, x.targetId])).toEqual([['unlock', 'supercomputer'], ['steps', 'supercomputer']])
    expect(r.state).toMatchObject({ operations: s.operations, cycles: String(7 * 80), speed: at('supercomputer').speed, goal: goalOf('dataCenter') })
  })
  // @spec ECO-MOVE-032
  test('a save of any earlier version moves in one evaluation', () => {
    const saves = [machine({ tick: 3, cycles: '500', operations: '20000', cores: 9, memory: 8, unlocks: [M.reached('parallelism'), M.reached('logicGate'), M.reached('register')] }), M.at('workstation', { cores: 900, memory: 800, supplies: 950, coolers: 3 }), D.at('server', { cores: 900_000, memory: 800_000, supplies: 700_000, designs: D.built('copper') })]
    for (const state of saves) {
      const goals = { ...gentle, catalogId: 'networks.1', stages: gentle.stages.map((s, i) => ({ ...networks.stages[i]!, insights: s.insights, steps: networks.stages[i]!.steps.map((x, k) => ({ ...x, insights: s.steps[k]!.insights })) })) }, four = K.play([], { state, catalog: goals }), { state: r, effects } = play([], { state }), direct = play([], { state: four.state })
      expect(r).toEqual(direct.state)
      expect(r.stateVersion).toBe(5); expect(effects.every(x => x.tick === state.tick)).toBe(true)
      expect(effects.map(x => x.kind)).toEqual([...four.effects.map(x => x.kind), ...direct.effects.map(x => x.kind)])
      expect(r.unlocks.map(u => u.feature)).toEqual(expect.arrayContaining(state.unlocks.map(u => u.feature)))
    }
  })
  // @spec ECO-MOVE-033, ECO-MOVE-020
  test('no save becomes weaker', () => {
    const own4 = (stage: string) => old(stage, { cores: 90_000, memory: 80_000, supplies: 70_000, ...much, upgrades: ['clock', 'cooler', 'capacitor', 'voltage'].map(i => ({ item: i, level: 4, bonus: 700 })), designs: D.built('copper', 'heatsink', 'trench'), research: [done('parallelism', 9)], skills: K.knows('dense', 'longBurst', 'hotBurst', 'nightMode', 'labs', 'orders') })
    for (const stage of ['workstation', 'server', 'supercomputer']) {
      const at = gentle.stages.findIndex(x => x.feature === stage), heading = gentle.stages[Math.min(at + 1, 7)]!
      const s = { ...own4(stage), goal: { feature: heading.feature, operations: heading.operations }, operations: gentle.stages[at]!.operations }, was = K.present(s, gentle), is = present(after([], { state: s }))
      for (const [a, b] of [[was.rates.operationsMilli, is.rates.operationsMilli], [was.rates.cyclesMilli, is.rates.cyclesMilli], [was.away.rates.cyclesMilli, is.away.rates.cyclesMilli]]) expect(BigInt(b!)).toBeGreaterThanOrEqual(BigInt(a!))
      expect(is.away.seconds).toBeGreaterThanOrEqual(was.away.seconds); expect(is.overclock.seconds).toBeGreaterThanOrEqual(was.overclock.seconds); expect(is.overclock.opsBps).toBeGreaterThanOrEqual(was.overclock.opsBps)
    }
  })
  // @spec ECO-MOVE-034, ECO-MOVE-021, ECO-MOVE-022, ECO-MOVE-023
  test('a later list only makes better what a machine has', () => {
    const s = busy({ designs: [{ item: 'copper', bonuses: [20_000] }, { item: 'blades', bonuses: [30_000, 30_000] }], breakthroughs: broke('errorFree'), challengesDone: ['firstThought'], skills: knows('lanes') })
    const later = edited(c => { c.catalogId = 'networks.2'; c.designs.find(d => d.item === 'blades')!.effects[0]!.bonus = 10; c.designs.find(d => d.item === 'blades')!.effects[1]!.bonus = 44_000; c.breakthroughs[2]!.effects[0]!.bonus = 1; c.breakthroughs[2]!.effects[1]!.bonus = 12_000; skillOf('lanes', c).effects[0]!.bonus = 1; skillOf('lanes', c).effects[1]!.bonus = 4000 })
    const r = after([], { state: s, catalog: later })
    expect(r.designs).toEqual([{ item: 'copper', bonuses: [20_000] }, { item: 'blades', bonuses: [30_000, 44_000] }]); expect(r.breakthroughs).toEqual([{ item: 'errorFree', bonuses: [15_000, 12_000] }]); expect(r.skills[0]!.bonuses).toEqual([20_000, 4000])
    // A quote already counts with them.
    expect(present(s, later)).toEqual(present(r, later))
    expect(after([], { state: s, catalog: weak })).toMatchObject({ designs: s.designs, breakthroughs: s.breakthroughs, skills: s.skills })
    // Fewer seconds between orders are better.
    const every = (seconds: number) => after([], { state: busy({ skills: [{ item: 'orders', cost: 2, bonuses: [seconds, 2500] }] }) }).skills[0]!.bonuses[0]
    expect([every(1800), every(3600), every(7200)]).toEqual([1800, 3600, 3600])
  })
  // @spec ECO-MOVE-035
  test('an owned design gets an effect that a later list adds', () => {
    const c = edited(c => { c.catalogId = 'networks.2'; c.designs.find(d => d.item === 'copper')!.effects.push({ raises: 'cycles', bonus: 5000 }) }), s = busy({ designs: built('copper') })
    expect(after([], { state: s, catalog: c }).designs).toEqual([{ item: 'copper', bonuses: [20_000, 5000] }])
    const cycles = (catalog: NetworksCatalog) => BigInt(present(s, catalog).rates.cyclesMilli)
    expect(cycles(c)).toBe(cycles(networks) * 3n / 2n)
  })
  // @spec ECO-MOVE-036
  test('a machine that has passed Quantum Computer starts the Challenge with the move', () => {
    const r = play([], { state: old('supercomputer', { tick: 4, operations: goalOf('quantumComputer').operations }) })
    expect(r.state.challenge).toEqual({ item: 'firstThought', goal: `${networks.challenges[0]!.operations}000`, done: '0' })
    expect(r.effects.filter(x => x.kind === 'challengeStarted')).toMatchObject([{ sourceId: 'quantumComputer', targetId: 'firstThought', tick: 4 }])
  })
})
