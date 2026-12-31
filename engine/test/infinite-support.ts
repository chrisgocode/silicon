import type { NetworksCatalog, NetworksEvent, NetworksProposal, NetworksState, Universes } from '../src/index'
import * as E from './expansion-support'
import { shipped } from './fixed-support'
import * as N from './networks-support'

export type Pair = [string, string]
/** The published list with universes. A test compares it with the tables of the design. */
export const vast = shipped('infinite.1')
export const edited = (change: (c: NetworksCatalog) => void, c = vast) => { const next = structuredClone(c); change(next); return next }
export const rungs = N.steps(vast), rung = (id: string) => rungs.find(r => r.id === id)!
export const place = (id: string) => rungs.findIndex(r => r.id === id) + 1
export const rules = vast.universes!, laws = rules.laws.map(l => l.item), lines = laws.flatMap((a, i) => laws.slice(i + 1).map((b): Pair => [a, b]))
export const whole = ([n, zeros]: [number, number]) => BigInt(n) * 10n ** BigInt(zeros)
export const LAST = 'digitalSingularity.5', FIRST = 'galacticIntelligence.1'
export const none = (): Universes => ({ begun: 0, done: 0, full: 0, laws: [], running: [], stars: [] })
/** Universes of a machine whose first star has these lines, and that has nothing else. */
export const sky = (lit: Pair[], changes: Partial<Universes> = {}): Universes => ({ ...none(), begun: lit.length, done: lit.length, stars: lit.length ? [{ star: 1, begun: lit.length, lit }] : [], ...changes })
export const owned = (all: Record<string, [marks: number, hearts?: number]>) => laws.filter(l => all[l]).map(item => ({ item, marks: all[item]![0], hearts: all[item]![1] ?? 0 }))
/** A machine at a step, with everything that follows from it. */
export function at(step: string, changes: Partial<NetworksState> = {}): NetworksState {
  const n = place(step), { stage } = rung(step), index = vast.stages.findIndex(s => s.feature === stage), passed = vast.stages.slice(0, index + 1), next = vast.stages[index + 1] ?? vast.stages.at(-1)!, old = E.at('interstellarNetwork.5')
  return {
    ...old, stateVersion: 9, operations: rung(step).operations, speed: String(passed.reduce((x, s) => x * BigInt(s.speed), 1n)), goal: { feature: next.feature, operations: next.operations }, unlocks: passed.map(s => N.reached(s.feature, 0, 'infinite.1')), steps: n, insights: 700,
    challengesDone: vast.challenges.filter(c => c.item !== 'theEdge').map(c => c.item), tasks: { ...old.tasks, finished: vast.tasks.kinds.map(k => ({ item: k.item, count: 12 })) }, universes: none(), ...changes
  }
}
/** A machine whose Operations never reach another step while a test looks. */
export const still = (step: string, changes: Partial<NetworksState> = {}) => at(step, { cores: '1', memory: '1', supplies: '1', links: '1', ...changes })
/** A universe that ends within one second. */
export const ending = (number: number, laws: Pair, star = 1) => ({ number, star, laws, size: '1000', done: '999' })
const using = (o: N.Options) => ({ catalog: vast, ...o })
export const attempt = (events: NetworksEvent[], o: N.Options = {}) => N.attempt(events, using(o))
export const play = (events: NetworksEvent[], o: N.Options = {}) => N.play(events, using(o))
export const after = (events: NetworksEvent[], o: N.Options = {}) => play(events, o).state
export const present = (s: NetworksState, c = vast) => N.present(s, c)
export const normal = (s: NetworksState, c = vast) => N.normal(s, c)
export const ask = (s: NetworksState, a: NetworksProposal, c = vast) => N.ask(s, a, c)
export const pick = (laws: Pair, number: number, after = 0) => N.act({ kind: 'chooseUniverse', laws, number }, after)
export const heart = (item: string, after = 0) => N.act({ kind: 'chooseHeart', item }, after)
