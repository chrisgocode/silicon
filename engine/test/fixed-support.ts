import type { NetworksCatalog, NetworksEvent, NetworksState } from '../src/index'
import one from '../catalogs/networks.1.json'
import two from '../catalogs/networks.2.json'
import three from '../catalogs/awakening.1.json'
import four from '../catalogs/expansion.1.json'
import five from '../catalogs/infinite.1.json'
import six from '../catalogs/infinite.2.json'
import seven from '../catalogs/infinite.3.json'
import eight from '../catalogs/tree.1.json'
import nine from '../catalogs/tree.2.json'
import ten from '../catalogs/perks.1.json'
import eleven from '../catalogs/perks.2.json'
import twelve from '../catalogs/daily.1.json'
import thirteen from '../catalogs/season.1.json'
import fourteen from '../catalogs/season.2.json'
import * as N from './networks-support'

const lists = { 'networks.1': one, 'networks.2': two, 'awakening.1': three, 'expansion.1': four, 'infinite.1': five, 'infinite.2': six, 'infinite.3': seven, 'tree.1': eight, 'tree.2': nine, 'perks.1': ten, 'perks.2': eleven, 'daily.1': twelve, 'season.1': thirteen, 'season.2': fourteen }
export const shipped = (id: keyof typeof lists) => structuredClone(lists[id]) as unknown as NetworksCatalog
/** The published list with fixed prices. A test compares it with the tables of the design. */
export const fixed = shipped('networks.2')
export const edited = (change: (c: NetworksCatalog) => void, c = fixed) => { const next = structuredClone(c); change(next); return next }
export const goalOf = (stage: string, c = fixed) => ({ feature: stage, operations: c.stages.find(s => s.feature === stage)!.operations })
/** A machine under fixed prices that has reached every stage up to the named one. */
export function at(stage: string | undefined, changes: Partial<NetworksState> = {}): NetworksState {
  const index = stage ? N.names.indexOf(stage) : -1, passed = fixed.stages.slice(0, index + 1), old = N.at(stage)
  return {
    ...old, stateVersion: 6, operations: passed.at(-1)?.operations ?? '0', speed: String(passed.reduce((x, s) => x * BigInt(s.speed), 1n)), priceLevel: '1', goal: goalOf(N.names[index + 1] ?? N.names.at(-1)!),
    unlocks: passed.map(s => N.reached(s.feature, 0, 'networks.2')), ...changes
  }
}
const using = (o: N.Options) => ({ catalog: fixed, ...o })
export const attempt = (events: NetworksEvent[], o: N.Options = {}) => N.attempt(events, using(o))
export const play = (events: NetworksEvent[], o: N.Options = {}) => N.play(events, using(o))
export const after = (events: NetworksEvent[], o: N.Options = {}) => play(events, o).state
export const present = (state: NetworksState, catalog = fixed) => N.present(state, catalog)
