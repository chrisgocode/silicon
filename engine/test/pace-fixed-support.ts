import { players, type Player } from '../balance/simulator'
import { playNetworks, type NetworksJourney, type NetworksSetup } from '../balance/networks'
import { published } from './pace-support'
import { LAST } from './pace-networks-support'
import { engine } from './support'

const twice: Player = { first: 600, visits: [[8, 180], [20, 180]] }, short: Player = { first: 300, visits: [[9, 60], [21, 60]] }
/** Every kind of player that ECO-PACE-028 names. */
export const kinds: Record<string, Partial<NetworksSetup>> = { regular: {}, light: { player: players.light }, keen: { player: players.keen }, 'two visits of three minutes': { player: twice }, 'two visits of one minute': { player: short }, 'always the cheapest': { style: 'cheapest' } }
export const game = (list: 'networks.1' | 'networks.2', more: Partial<NetworksSetup> = {}): NetworksJourney => playNetworks({ engine, catalog: published(list), reaction: 60, until: LAST, days: 60, ...more })
/** Steps that come later in the second game, with the hours. */
export const behind = (than: Record<string, number>, steps: Record<string, number>) => Object.entries(than).filter(([id, t]) => (steps[id] ?? Infinity) > t).map(([id, t]) => `${id} by ${((steps[id] ?? Infinity) - t) / 3600} h`)
