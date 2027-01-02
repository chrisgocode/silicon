import { playNetworks, type NetworksJourney, type NetworksSetup } from '../balance/networks'
import type { NetworksState } from '../src/index'
import { shipped } from './fixed-support'
import { kinds as everyone } from './pace-fixed-support'
import { published } from './pace-support'
import { engine } from './support'

export const DAY = 86_400, LAST = 'digitalSingularity.5', START = 'neuralNetwork.1', players = everyone, perks = shipped('perks.1').perks!.kinds.map(k => k.item)
type More = Partial<NetworksSetup>
const kept = <T>(work: (key: string) => T) => { const all = new Map<string, T>(); return (key: string) => { if (!all.has(key)) all.set(key, work(key)); return all.get(key)! } }
export const play = (more: More = {}, id: 'perks.1' | 'perks.2' | 'tree.2' = 'perks.1'): NetworksJourney => playNetworks({ engine, catalog: published(id), reaction: 180, until: LAST, days: 120, ...more })
/** The moment at which perks open, for each kind of player. Everybody who differs only in perks shares the time before it. */
export const early = kept(who => play({ ...players[who], until: START }))
/** The regular player, who buys nothing with money, from there to the last step of the game. */
export const ended = kept(more => play({ state: structuredClone(early('regular').state), ...JSON.parse(more) as More }))
export const ending = (more: More = {}) => ended(JSON.stringify(more)).steps[LAST]! / DAY
/** The steps that come after the first perks. */
export const after = Object.keys(ended('{}').steps).filter(s => s !== START)
/** From a machine on until a star is full. */
export const stars = (from: NetworksState, last: number, more: More = {}) => play({ state: structuredClone(from), until: `star.${last}`, days: from.tick / DAY + 12 * last, ...more })
