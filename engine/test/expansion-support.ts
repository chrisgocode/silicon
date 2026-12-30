import type { NetworksCatalog, NetworksEvent, NetworksProposal, NetworksState } from '../src/index'
import * as A from './awakening-support'
import { shipped } from './fixed-support'
import * as N from './networks-support'

/** The published list with outposts. A test compares it with the tables of the design. */
export const wide = shipped('expansion.1')
export const edited = (change: (c: NetworksCatalog) => void, c = wide) => { const next = structuredClone(c); change(next); return next }
export const rungs = N.steps(wide), rung = (id: string) => rungs.find(r => r.id === id)!
export const place = (id: string) => rungs.findIndex(r => r.id === id) + 1
export const rules = wide.outposts!, everybody = wide.companions!.kinds.map(k => k.item)
/** An outpost after so many climbs, with the share and the cost of the list. */
export const post = (item: string, companion: string, climbed = 0, worked = 0) => { const p = rules.places.find(p => p.item === item)!; return { item, companion, climbed, worked, cost: p.cost, bonus: p.bonus } }
/** A machine at a step, with everything that follows from it. Every kind of job was done twelve times, and nothing starts by itself. */
export function at(step: string, changes: Partial<NetworksState> = {}): NetworksState {
  const n = place(step), { stage } = rung(step), index = wide.stages.findIndex(s => s.feature === stage), passed = wide.stages.slice(0, index + 1), next = wide.stages[index + 1] ?? wide.stages.at(-1)!
  const old = A.at('planetaryComputer.5')
  return {
    ...old, stateVersion: 8, operations: rung(step).operations, speed: String(passed.reduce((x, s) => x * BigInt(s.speed), 1n)), goal: { feature: next.feature, operations: next.operations },
    unlocks: passed.map(s => N.reached(s.feature, 0, 'expansion.1')), steps: n, insights: 700, challengesDone: ['firstThought', 'firstChoice'], tasks: { ...old.tasks, finished: wide.tasks.kinds.map(k => ({ item: k.item, count: 12 })), auto: false },
    outposts: [], spareSeconds: 0, leaderChange: false, ...changes
  }
}
const using = (o: N.Options) => ({ catalog: wide, ...o })
export const attempt = (events: NetworksEvent[], o: N.Options = {}) => N.attempt(events, using(o))
export const play = (events: NetworksEvent[], o: N.Options = {}) => N.play(events, using(o))
export const after = (events: NetworksEvent[], o: N.Options = {}) => play(events, o).state
export const present = (s: NetworksState, c = wide) => N.present(s, c)
export const normal = (s: NetworksState, c = wide) => N.normal(s, c)
export const ask = (s: NetworksState, a: NetworksProposal, c = wide) => N.ask(s, a, c)
export const open = (item: string, companion: string, quotedInsights = rules.places.find(p => p.item === item)?.cost ?? 6, after = 0) => N.act({ kind: 'openOutpost', item, companion, quotedInsights }, after)
export const lead = (item: string, companion: string, after = 0) => N.act({ kind: 'leadOutpost', item, companion }, after)
