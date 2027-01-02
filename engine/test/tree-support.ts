import type { NetworkSkill, NetworksCatalog, NetworksEvent, NetworksProposal, NetworksState } from '../src/index'
import * as A from './awakening-support'
import * as E from './expansion-support'
import { shipped } from './fixed-support'
import * as I from './infinite-support'
import * as N from './networks-support'
import { bytes, engine, parse } from './support'

/** The published list with 90 skills. A test compares it with the tables of the design. */
export const tall = shipped('tree.1')
export const edited = (change: (c: NetworksCatalog) => void, c = tall) => { const next = structuredClone(c); change(next); return next }
export const rungs = N.steps(tall), rung = (id: string) => rungs.find(r => r.id === id)!, place = (id: string) => rungs.findIndex(r => r.id === id) + 1, pays = tall.universes!.insights!
/** What the steps up to one pay in all. */
export const sum = (n: number) => rungs.slice(0, n).reduce((all, r) => all + r.insights, 0)
export const list = tall.tree.flatMap(b => b.places.flat()), skill = (item: string) => list.find(s => s.item === item)!, spot = (item: string) => tall.tree.flatMap(branch => branch.places.map((place, i) => ({ branch, place, i }))).find(x => x.place.some(s => s.item === item))!
export const crowns = list.filter(s => s.levelBps), added = list.filter(s => s.from)
export const bonus = (item: string, raises = skill(item).effects[0]!.raises) => skill(item).effects.find(e => e.raises === raises)!.bonus
export const price = (s: NetworkSkill, level: number) => Math.floor(s.cost * (s.levelBps! / 10_000) ** (level - 1) / 10 + 1e-9) * 10
/** Every skill below one, in the order of the catalog, with the first of each choice. */
export function below(item: string): string[] {
  const { branch, i } = spot(item), all = new Set<string>(), add = (n: number) => { for (const p of branch.needs![n]!) { all.add(branch.places[p - 1]![0]!.item); add(p - 1) } }
  add(i); return list.map(s => s.item).filter(s => all.has(s))
}
/** Learned skills in the order of the catalog, each with what it cost. A crown can say its level. */
export const knows = (...items: (string | [string, number])[]): NetworksState['skills'] => list.flatMap(s => {
  const mine = items.find(i => (Array.isArray(i) ? i[0] : i) === s.item), level = Array.isArray(mine) ? mine[1] : 1
  return mine ? [{ item: s.item, cost: s.levelBps ? Array.from({ length: level }, (_, n) => price(s, n + 1)).reduce((a, b) => a + b) : s.cost, bonuses: s.effects.map(e => e.bonus), ...(s.levelBps ? { level } : {}) }] : []
})
const paid = (steps: number, s: Partial<NetworksState>) => ({ steps: sum(steps), universes: (s.universes?.done ?? 0) * pays.each + (s.universes?.full ?? 0) * pays.full })
/** A machine at a step with plenty of Insights, and everything that follows from the step. */
export function at(step: string, changes: Partial<NetworksState> = {}): NetworksState {
  const { boost, ...old } = I.at(step), s = { ...old, ...changes }
  return { ...s, stateVersion: 10, insights: changes.insights ?? 90_000, paidInsights: changes.paidInsights ?? paid(s.steps, s), ...(changes.boost ?? boost ? { boost: { since: s.tick, ...(changes.boost ?? boost)! } } : {}) }
}
/** A machine whose Operations never reach another step while a test looks. */
export const still = (step: string, changes: Partial<NetworksState> = {}) => at(step, { cores: '1', memory: '1', supplies: '1', links: '1', ...changes })
const using = (o: N.Options) => ({ catalog: tall, ...o })
export const attempt = (events: NetworksEvent[], o: N.Options = {}) => N.attempt(events, using(o))
export const play = (events: NetworksEvent[], o: N.Options = {}) => N.play(events, using(o))
export const after = (events: NetworksEvent[], o: N.Options = {}) => play(events, o).state
export const present = (s: NetworksState, c = tall) => N.present(s, c)
export const normal = (s: NetworksState, c = tall) => N.normal(s, c)
export const ask = (s: NetworksState, a: NetworksProposal, c = tall) => N.ask(s, a, c)
export const learn = (item: string, quotedInsights = skill(item).cost, after = 0) => N.act({ kind: 'learn', item, quotedInsights }, after)
export const order = (after = 0) => N.act({ kind: 'placeOrder' }, after)
/** A machine after 50 full stars that does all it can by itself. */
export function alone(): NetworksState {
  const n = `9${'0'.repeat(330)}`, learned = tall.tree.flatMap(b => b.places.map(p => p.at(-1)!)), skills = knows(...learned.map((k): string | [string, number] => k.levelBps ? [k.item, 4] : k.item))
  const s = at('digitalSingularity.5', { cycles: `9${'0'.repeat(990)}`, operations: `9${'0'.repeat(1000)}`, cores: n, memory: n, supplies: n, links: n, upgrades: [N.own('cooler', 24)], skills, insights: 200_000, orders: { parts: true, upgrades: true, designs: true, reserveBps: 0 }, pairs: tall.companions!.pairs.map(p => A.result(p.results[0]!.item)),
    outposts: tall.outposts!.places.map((p, i) => E.post(p.item, tall.companions!.kinds[i]!.item, 60 + 5 * i)), universes: { ...I.none(), full: 50, begun: 750, done: 750, laws: I.owned(Object.fromEntries(I.laws.map((l, i) => [l, [500, i < 2 ? 9 : 8]]))) } })
  return { ...s, tasks: { ...s.tasks, auto: true } }
}
/** A history to its end, however many pieces the engine needs. */
export const entire = (events: NetworksEvent[], state: NetworksState, catalog = tall) => { const input = N.inputOf(events, { catalog, state }); let r = parse<any>(engine.evaluate(bytes(input))); while (r.result === 'yield') r = parse<any>(engine.evaluate(bytes({ ...input, continuation: r.continuation }))); return r }
