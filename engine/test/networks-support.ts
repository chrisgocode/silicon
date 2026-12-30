import type { Cause, NetworkBranch, NetworkEffect, NetworkSkill, NetworksCatalog, NetworksEffect, NetworksEvent, NetworksOutput, NetworksProposal, NetworksQuote, NetworksState, SkillsReason, TaskOffer } from '../src/index'
import { gentle } from './gentle-support'
import * as K from './skills-support'
import { bytes, engine, parse } from './support'
export { allOrders, rich } from './skills-support'
export type { NetworksEvent } from '../src/index'

type Design = NetworksCatalog['designs'][number]
const e = (lead: number, zeros: number) => `${lead}${'0'.repeat(zeros)}`
const design = (item: string, name: string, from: string, needs: Partial<Record<Design['needs'][number]['item'], string>>, baseCost: string, ...effects: NetworkEffect[]): Design =>
  ({ item, name, from, needs: Object.entries(needs).map(([item, count]) => ({ item, count })) as Design['needs'], baseCost, effects })
const skill = (item: string, name: string, cost: number, ...effects: NetworkEffect[]): NetworkSkill => ({ item, name, cost, effects })
/** Each new stage with the goals of its steps, speed, prices and the Insights of every step. */
const goals: [string, string[], number, number, number][] = [
  ['dataCenter', [e(75, 48), e(58, 51), e(6, 53), e(87, 53), e(1, 56)], 100, 80, 6],
  ['edgeNetwork', [e(56, 55), e(74, 58), e(11, 60), e(1, 62), e(13, 62)], 100, 80, 5],
  ['computeGrid', [e(63, 62), e(22, 66), e(45, 67), e(35, 68), e(57, 69)], 100, 80, 4],
  ['quantumComputer', [e(36, 70), e(11, 75), e(14, 77), e(61, 79), e(13, 81)], 100, 80, 2],
  ['neuralNetwork', [e(53, 82), e(54, 87), e(32, 89), e(43, 94), e(22, 96)], 250, 200, 1]
]
/** Server and Supercomputer open sooner than in machines.4, so each lasts about three days at most. */
const sooner: Record<string, string[]> = {
  server: [e(43, 28), e(44, 38), e(1, 42), e(15, 42), e(1, 44)],
  supercomputer: [e(34, 43), e(14, 46), e(55, 46), e(38, 47), e(1, 49)]
}
const upgrades: NetworksCatalog['upgrades'] = ([
  ['fiber', 'Fiber optics', 'dataCenter', e(17, 34), 'link', 200],
  ['hypervisor', 'Virtualization', 'dataCenter', e(17, 34), 'operations', 150],
  ['routing', 'Smart routing', 'edgeNetwork', e(15, 39), 'link', 200],
  ['edgeCache', 'Edge cache', 'edgeNetwork', e(15, 39), 'cycles', 100],
  ['smartGrid', 'Smart grid', 'computeGrid', e(42, 44), 'production', 100],
  ['decoding', 'Faster decoding', 'quantumComputer', e(1, 51), 'production', 150],
  ['learningRate', 'Learning rate', 'neuralNetwork', e(23, 58), 'production', 200]
] as const).map(([item, name, from, baseCost, raises, bonus]) => ({ item, name, raises, from, baseCost, growth: 13, bonus, limit: 1000, compounds: true }))
const designs: NetworksCatalog['designs'] = [
  design('backbone', 'Backbone', 'dataCenter', { link: e(99, 10) }, e(18, 34), { raises: 'link', bonus: 35_000 }),
  design('blades', 'Blade servers', 'dataCenter', { core: e(16, 11), memory: e(18, 11) }, e(59, 36), { raises: 'core', bonus: 30_000 }, { raises: 'memory', bonus: 30_000 }),
  design('aisles', 'Cold aisles', 'dataCenter', { supply: e(51, 11) }, e(1, 39), { raises: 'core', bonus: 30_000 }, { raises: 'supply', bonus: 30_000 }),
  design('cloud', 'Cloud region', 'dataCenter', { core: e(28, 12), memory: e(21, 12), supply: e(21, 12), link: e(21, 12) }, e(56, 39), { raises: 'production', bonus: 4_000 }),
  design('edgeNodes', 'Edge nodes', 'edgeNetwork', { link: e(47, 12) }, e(71, 40), { raises: 'memory', bonus: 30_000 }, { raises: 'link', bonus: 30_000 }),
  design('batteries', 'Battery banks', 'edgeNetwork', { supply: e(14, 13) }, e(96, 41), { raises: 'memory', bonus: 30_000 }, { raises: 'supply', bonus: 30_000 }),
  design('delivery', 'Content delivery', 'edgeNetwork', { link: e(35, 13), memory: e(76, 13) }, e(16, 43), { raises: 'cycles', bonus: 10_000 }),
  design('leasing', 'Equipment leasing', 'edgeNetwork', { core: e(1, 15), supply: e(13, 14) }, e(64, 43), { raises: 'partPrices', bonus: 5_500 }),
  design('accelerators', 'Accelerator cards', 'computeGrid', { core: e(32, 14) }, e(82, 45), { raises: 'core', bonus: 40_000 }, { raises: 'supply', bonus: 40_000 }),
  design('federation', 'Shared grid', 'computeGrid', { link: e(15, 15) }, e(52, 47), { raises: 'production', bonus: 5_000 }),
  design('volunteers', 'Volunteer computing', 'computeGrid', { core: e(51, 15), link: e(36, 15) }, e(52, 48), { raises: 'away', bonus: 6_000 }),
  design('storage', 'Distributed storage', 'computeGrid', { memory: e(14, 16) }, e(12, 50), { raises: 'cycles', bonus: 10_000 }),
  design('qubitArray', 'Qubit array', 'quantumComputer', { core: e(43, 16) }, e(46, 51), { raises: 'core', bonus: 60_000 }, { raises: 'memory', bonus: 60_000 }),
  design('entangled', 'Entangled links', 'quantumComputer', { link: e(33, 17) }, e(1, 56), { raises: 'supply', bonus: 30_000 }, { raises: 'link', bonus: 30_000 }),
  design('cryostat', 'Cryostat', 'quantumComputer', { supply: e(24, 18) }, e(23, 56), { raises: 'overclock', bonus: 10_000 }),
  design('surfaceCode', 'Surface code', 'quantumComputer', { core: e(12, 19), memory: e(13, 19) }, e(12, 59), { raises: 'production', bonus: 12_000 }),
  design('layers', 'Deep layers', 'neuralNetwork', { core: e(65, 19) }, e(68, 61), { raises: 'production', bonus: 16_000 }),
  design('synapses', 'Synapses', 'neuralNetwork', { link: e(15, 20) }, e(29, 62), { raises: 'memory', bonus: 40_000 }, { raises: 'link', bonus: 40_000 }),
  design('selfWiring', 'Self-wiring', 'neuralNetwork', { core: e(91, 19), memory: e(13, 20), supply: e(88, 19), link: e(25, 20) }, e(35, 63), { raises: 'production', bonus: 20_000 }),
  design('rewards', 'Reward signals', 'neuralNetwork', { memory: e(55, 21) }, e(73, 67), { raises: 'cycles', bonus: 70_000 })
]
/** The place that opens each place of a branch. */
const openers: Record<string, number[]> = { architecture: [0, 1, 2, 1, 4], efficiency: [0, 1, 1, 2, 3], intelligence: [0, 1, 2, 1, 4], automation: [0, 1, 1, 2, 3] }
const stronger: Record<string, number> = { twin: 25_000, planes: 30_000, autopilot: 12_000, quick: 7500 }
const networking: NetworkBranch = { branch: 'networking', name: 'Networking', from: 'dataCenter.2', after: [0, 1, 2, 1, 4], places: [
  [skill('lanes', 'More lanes', 11, { raises: 'link', bonus: 20_000 }, { raises: 'production', bonus: 3000 })], [skill('secondJob', 'Second job', 14, { raises: 'taskSlots', bonus: 1 }, { raises: 'cycles', bonus: 3000 })],
  [skill('reputation', 'Good reputation', 18, { raises: 'taskPay', bonus: 10_000 })], [skill('autoJobs', 'Automatic jobs', 22, { raises: 'autoTasks', bonus: 1 }, { raises: 'away', bonus: 3000 })],
  [skill('bundles', 'Link bundles', 26, { raises: 'link', bonus: 30_000 }, { raises: 'production', bonus: 5000 }), skill('priority', 'Priority lanes', 26, { raises: 'taskWork', bonus: 10_000 }, { raises: 'production', bonus: 7000 })]
] }
const { parts, milestones, upgrades: older, designs: built_, research, stages, tree, ...rest } = structuredClone(gentle)
/** The catalog of the design, typed by hand. A test compares it with the tables there and with the shipped file. */
export const networks: NetworksCatalog = {
  ...rest, catalogId: 'networks.1', ruleVersion: 5, stateVersion: 5,
  parts: [...parts, { item: 'link' as const, baseCost: '30', rate: 30_000_000, from: 'dataCenter' }].map(p => ({ ...p, limit: e(1, 60) })),
  milestones: [...milestones.map(String), ...[12, 13, 14, 15, 16, 17, 18, 19].map(n => e(1, n))],
  upgrades: [...older, ...upgrades],
  designs: [...built_.map(({ raises, bonus, grows, needs, ...d }): Design => ({ ...d, needs: needs.map(n => ({ ...n, count: String(n.count) })), effects: [{ raises, bonus, ...(grows ? { grows } : {}) }] })), ...designs],
  research: [
    ...research.slice(0, -1), { feature: 'networkTheory', name: 'Network theory', raises: 'cycles', from: 'dataCenter', baseCost: '20000000', costPower: 2, seconds: 3600, bonusBps: 700, limit: 20 },
    { feature: 'quantumAlgorithms', name: 'Quantum algorithms', raises: 'production', from: 'quantumComputer', baseCost: '20000000', costPower: 2, seconds: 3600, bonusBps: 700, limit: 20 }, ...research.slice(-1)
  ],
  stages: [
    // Server and Supercomputer pay five Insights for each step, so the first four branches are complete when Networking opens.
    ...stages.map(s => sooner[s.feature] ? { ...s, operations: sooner[s.feature]![0]!, insights: 5, steps: sooner[s.feature]!.slice(1).map(operations => ({ operations, insights: 5 })) } : s),
    ...goals.map(([feature, [operations, ...steps], speed, prices, insights]) => ({ feature, operations: operations!, speed, prices, insights, ...(feature === 'computeGrid' ? { awaySeconds: 14_400 } : {}), steps: steps.map(operations => ({ operations, insights })) }))
  ],
  tree: [...tree.map(b => ({ ...b, after: openers[b.branch]!, places: b.places.map(p => p.map(s => ({ ...s, effects: s.effects.map((x, i) => i || !stronger[s.item] ? x : { ...x, bonus: stronger[s.item]! }) }))) })), networking],
  tasks: {
    from: 'edgeNetwork', overclock: 2,
    lengths: [{ length: 'short', seconds: 3600, cyclesBps: 1500, labBps: 8000 }, { length: 'medium', seconds: 10_800, cyclesBps: 1350, labBps: 8000 }, { length: 'long', seconds: 28_800, cyclesBps: 1200, labBps: 8000 }],
    kinds: ([['weather', 'Weather', 'short', 'cycles'], ['traffic', 'Traffic', 'short', 'cycles'], ['search', 'Web search', 'short', 'labTime'], ['proteins', 'Proteins', 'medium', 'labTime'], ['crash', 'Crash test', 'medium', 'cycles'], ['speech', 'Speech', 'medium', 'cycles'], ['primes', 'Primes', 'long', 'cycles'], ['galaxies', 'Galaxies', 'long', 'cycles'], ['medicine', 'Medicine', 'long', 'labTime']] as const)
      .map(([item, name, length, pays]) => ({ item, name, length, pays, insights: 1 }))
  },
  challenges: [{ item: 'firstThought', name: 'The First Thought', from: 'quantumComputer', operations: e(2, 79), taskBps: 50 }],
  breakthroughs: [
    { item: 'photonic', name: 'Photonic links', from: 'firstThought', effects: [{ raises: 'link', bonus: 60_000 }] }, { item: 'stacked', name: 'Stacked circuits', from: 'firstThought', effects: [{ raises: 'doublings', bonus: 560 }] },
    { item: 'errorFree', name: 'Error-free qubits', from: 'firstThought', effects: [{ raises: 'taskPay', bonus: 15_000 }, { raises: 'taskWork', bonus: 10_000 }] }
  ]
}
export const names = networks.stages.map(s => s.feature)
export const list = networks.tree.flatMap(b => b.places.flat())
export const skillOf = (item: string, c = networks) => c.tree.flatMap(b => b.places.flat()).find(s => s.item === item)!
export const goalOf = (feature: string, c = networks) => ({ feature, operations: c.stages.find(s => s.feature === feature)!.operations })
export const edited = (edit: (c: NetworksCatalog) => void) => { const c = structuredClone(networks); edit(c); return c }
/** Bonuses so small that any other bonus in a save stands, because a stronger catalog would raise it. */
export const weak = edited(c => { for (const x of [...c.designs, ...c.breakthroughs, ...c.tree.flatMap(b => b.places.flat())]) for (const f of x.effects) f.bonus = 1; for (const u of c.upgrades) u.bonus = 1; for (const p of c.research) p.bonusBps = 1 })
/** Levels as if they only added up. The engine raises those that compound to what the list promises. */
export const own = (item: string, level: number, bonus = level * networks.upgrades.find(u => u.item === item)!.bonus) => ({ item, level, bonus })
export const done = (feature: string, level: number, bonusBps = level * networks.research.find(p => p.feature === feature)!.bonusBps) => ({ feature, level, bonusBps })
export const knows = (...items: string[]) => list.filter(s => items.includes(s.item)).map(s => ({ item: s.item, cost: s.cost, bonuses: s.effects.map(e => e.bonus) }))
export const built = (...items: string[]) => networks.designs.filter(d => items.includes(d.item)).map(d => ({ item: d.item, bonuses: d.effects.map(e => e.bonus) }))
export const broke = (...items: string[]) => networks.breakthroughs.filter(b => items.includes(b.item)).map(b => ({ item: b.item, bonuses: b.effects.map(e => e.bonus) }))
/** The skills that a player must learn to have one of them, itself last. */
export function path(item: string): string[] {
  const { places, after } = networks.tree.find(b => b.places.some(p => p.some(s => s.item === item)))!, open = (place: number): string[] => place ? [...open(after![place - 1]!), places[place - 1]![0]!.item] : []
  return [...open(after![places.findIndex(p => p.some(s => s.item === item))]!), item]
}
export const steps = (c = networks) => c.stages.flatMap(s => [{ id: `${s.feature}.1`, stage: s.feature, number: 1, operations: s.operations, insights: s.insights }, ...s.steps.map((x, i) => ({ id: `${s.feature}.${i + 2}`, stage: s.feature, number: i + 2, ...x }))])
export const kindOf = (item: string, c = networks) => c.tasks.kinds.find(k => k.item === item)!
export const lengthOf = (item: string, c = networks) => c.tasks.lengths.find(l => l.length === kindOf(item, c).length)!

/** Everything but purchases looks the same in rules 4 and 5. */
type Same<T extends (...a: never[]) => unknown> = (...a: Parameters<T>) => NetworksEvent
const same = <T extends (...a: never[]) => unknown>(f: T) => f as unknown as Same<T>
export const wait = same(K.wait), gone = same(K.gone), boost = same(K.boost), begin = same(K.begin), planOn = same(K.planOn), planOff = same(K.planOff)
let n = 0
export const act = (action: NetworksEvent['action'], after = 0, activity: NetworksEvent['activity'] = 'active'): NetworksEvent => ({ eventId: `n${++n}`, deltaSeconds: after, activity, action })
export const take = (item: string, levels: string | number, quotedCost: string, after = 0) => act({ kind: 'buy', item, levels: String(levels), quotedCost }, after)
export const learn = (item: string, after = 0, quotedInsights = skillOf(item).cost) => act({ kind: 'learn', item, quotedInsights }, after)
export const rebuild = (items: string[], after = 0, quotedInsights = items.reduce((sum, i) => sum + skillOf(i).cost, 0)) => act({ kind: 'rebuild', skills: items, quotedInsights }, after)
export const start = (item: string, after = 0, activity: NetworksEvent['activity'] = 'active') => act({ kind: 'startTask', item }, after, activity)
export const choose = (item: string, after = 0) => act({ kind: 'chooseBreakthrough', item }, after)
export const auto = (on: boolean, after = 0) => act({ kind: 'setAutoTasks', on }, after)

type Event = NetworksEvent | K.SkillsEvent
type Answer =
  | { result: 'complete'; state: NetworksState; effects: NetworksEffect[]; incomeIntervals: number }
  | { result: 'yield'; continuation: unknown; effects: NetworksEffect[] } | { result: 'reject'; index: number; reason: SkillsReason } | { result: 'fault'; cause: Cause }
export interface Options { state?: NetworksState | NonNullable<K.Options['state']>; catalog?: NetworksCatalog; mode?: 'solo' | 'season'; allowance?: number }
export const inputOf = (events: Event[], o: Options = {}) => {
  const initialTick = o.state?.tick ?? 0
  return { context: { mode: o.mode ?? 'solo', initialTick, targetTick: initialTick + events.reduce((sum, e) => sum + e.deltaSeconds, 0), eventAllowance: o.allowance ?? 1_000_000 }, catalog: o.catalog ?? networks, events, ...(o.state ? { state: o.state } : {}) }
}
export const attempt = (events: Event[], o: Options = {}) => parse<Answer>(engine.evaluate(bytes(inputOf(events, o))))
export function play(events: Event[], o: Options = {}) {
  const r = attempt(events, o)
  if (r.result !== 'complete') throw new Error(`expected complete, got ${JSON.stringify(r).slice(0, 300)}`)
  return r
}
export const after = (events: Event[], o: Options = {}) => play(events, o).state
export const ask = (state: NetworksState, action: NetworksProposal, catalog = networks) => parse<NetworksQuote>(engine.quote(bytes({ catalog, state, action })))
type Offer = Extract<NetworksQuote, { allowed: true; present: NetworksOutput }>
export function offered(state: NetworksState, action: Exclude<NetworksProposal, { kind: 'startTask' }>, catalog = networks) {
  const q = ask(state, action, catalog)
  if (!('allowed' in q) || !q.allowed) throw new Error(`expected an offer, got ${JSON.stringify(q).slice(0, 300)}`)
  return q as Offer
}
/** What starting a job offers, with or without a free slot. */
export function job(state: NetworksState, item: string, catalog = networks) {
  const q = ask(state, { kind: 'startTask', item }, catalog)
  if (!('size' in q)) throw new Error(`expected a job, got ${JSON.stringify(q).slice(0, 300)}`)
  const { allowed: _, reason: __, ...offer } = q as TaskOffer & { allowed: boolean; reason?: string }
  return offer
}
/** What a machine is worth now. Starting an Overclock that has cooled down is always allowed, so its quote always answers. */
export const present = (state: NetworksState, catalog = networks) => offered({ ...state, cooldownUntil: 0 }, { kind: 'overclock' }, catalog).present
/** Without Overclock, in thousandths of an Operation for each second. */
export const normal = (state: NetworksState, catalog = networks) => { const { boost: _, ...s } = state; return BigInt(present(s, catalog).rates.operationsMilli) }
export const buying = (state: NetworksState, item: string, levels: string | number = 1, catalog = networks) => offered({ ...state, cycles: '9'.repeat(230) }, { kind: 'buy', item, levels: String(levels) }, catalog) as Offer & { price: string; most: string }
export const reached = (stage: string, tick = 0, catalogId = 'networks.1') => ({ feature: stage, source: stage, catalogId, tick })
export const idle: NetworksState['tasks'] = { running: [], finished: [], labSeconds: 0, auto: true }
/** Kinds that were done before, so that they pay no Insights. */
export const finished = (...items: (string | [string, number])[]) => networks.tasks.kinds.flatMap(k => { const x = items.find(i => (Array.isArray(i) ? i[0] : i) === k.item); return x ? [{ item: k.item, count: Array.isArray(x) ? x[1] : 1 }] : [] })
/** A machine that has reached every stage up to the named one and every step before it, with everything that follows from that. A Challenge that this would start is left to the test. */
export function at(stage: string | undefined, changes: Partial<NetworksState> = {}): NetworksState {
  const index = stage ? names.indexOf(stage) : -1, passed = networks.stages.slice(0, index + 1), product = (k: 'speed' | 'prices') => String(passed.reduce((x, s) => x * BigInt(s[k]), 1n))
  const count = changes.steps ?? (stage ? steps().findIndex(s => s.id === `${stage}.1`) + 1 : 0)
  return {
    stateVersion: 5, tick: 0, cycles: '0', operations: passed.at(-1)?.operations ?? '0', cyclesRemainder: 0, opsRemainder: 0, speed: product('speed'), priceLevel: product('prices'), cores: '1', memory: '1', supplies: index >= 2 ? '1' : '0', links: index >= names.indexOf('dataCenter') ? '1' : '0',
    upgrades: [], designs: [], cooldownUntil: 0, research: [], jobs: [], unlocks: passed.map(s => reached(s.feature)),
    steps: count, insights: steps().slice(0, count).reduce((sum, s) => sum + s.insights, 0), skills: [], rebuild: index >= 2, orders: K.allOrders, goal: goalOf(names[index + 1] ?? names.at(-1)!),
    tasks: idle, challengesDone: [], breakthroughs: [], ...changes
  }
}
/** The same machine as a save of rule 4, 3 and 2. */
export { at as at4, at3, at2 } from './skills-support'
