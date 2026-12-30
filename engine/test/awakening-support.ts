import type { NetworksCatalog, NetworksEvent, NetworksProposal, NetworksState } from '../src/index'
import { shipped } from './fixed-support'
import * as N from './networks-support'

/** The published list with companions. A test compares it with the tables of the design. */
export const awake = shipped('awakening.1')
export const edited = (change: (c: NetworksCatalog) => void, c = awake) => { const next = structuredClone(c); change(next); return next }
export const rungs = N.steps(awake), rung = (id: string) => rungs.find(r => r.id === id)!
export const place = (id: string) => rungs.findIndex(r => r.id === id) + 1
export const mates = (...lessons: [string, number][]) => lessons.map(([item, n]) => ({ item, lessons: n }))
/** Everybody who has arrived with a step, without a lesson. */
export const arrived = (step: string) => awake.companions!.kinds.filter(k => place(k.from) <= place(step)).map(k => ({ item: k.item, lessons: 0 }))
const kinds = awake.tasks.kinds.map(k => ({ item: k.item, count: 12 }))
/** A machine at a step, with everything that follows from it. Every kind of job was done twelve times, and the job of a companion runs, so that nothing starts by itself. */
export function at(step: string, changes: Partial<NetworksState> = {}): NetworksState {
  const n = place(step), { stage } = rung(step), index = awake.stages.findIndex(s => s.feature === stage), passed = awake.stages.slice(0, index + 1), companions = changes.companions ?? arrived(step)
  const harmony = { item: 'harmony', startId: 'own.task.0', seconds: 10_800, size: '9'.repeat(200), done: '0', pay: '5000' }, next = awake.stages[index + 1] ?? awake.stages.at(-1)!
  return {
    ...N.at('neuralNetwork'), stateVersion: 7, operations: rung(step).operations, speed: String(passed.reduce((x, s) => x * BigInt(s.speed), 1n)), priceLevel: '1', goal: { feature: next.feature, operations: next.operations },
    unlocks: passed.map(s => N.reached(s.feature, 0, 'awakening.1')), cores: '100000', memory: '100000', supplies: '100000', links: '100000', steps: n, insights: 500, orders: { parts: false, upgrades: false, designs: false, reserveBps: 0 },
    tasks: { running: companions.some(k => k.item === 'chorus') ? [harmony] : [], finished: kinds, labSeconds: 0, auto: true }, challengesDone: ['firstThought'], breakthroughs: [{ item: 'photonic', bonuses: awake.breakthroughs[0]!.effects.map(e => e.bonus) }], pairs: [], exchange: false, ...changes, companions
  }
}
const using = (o: N.Options) => ({ catalog: awake, ...o })
export const attempt = (events: NetworksEvent[], o: N.Options = {}) => N.attempt(events, using(o))
export const play = (events: NetworksEvent[], o: N.Options = {}) => N.play(events, using(o))
export const after = (events: NetworksEvent[], o: N.Options = {}) => play(events, o).state
export const present = (s: NetworksState, c = awake) => N.present(s, c)
export const normal = (s: NetworksState, c = awake) => N.normal(s, c)
export const ask = (s: NetworksState, a: NetworksProposal, c = awake) => N.ask(s, a, c)
export const price = (item: string) => awake.companions!.pairs.flatMap(p => p.results).find(r => r.item === item)!.cost
export const result = (item: string) => { const r = awake.companions!.pairs.flatMap(p => p.results).find(r => r.item === item)!; return { item, cost: r.cost, bonuses: r.effects.map(e => e.bonus) } }
export const train = (item: string, companion?: string, after = 0) => N.act({ kind: 'startTask', item, ...(companion ? { companion } : {}) }, after)
export const later = (item: string, companion?: string, after = 0) => N.act({ kind: 'nextTask', item, ...(companion ? { companion } : {}) }, after)
export const join = (item: string, quotedInsights = price(item), after = 0) => N.act({ kind: 'choosePair', item, quotedInsights }, after)
