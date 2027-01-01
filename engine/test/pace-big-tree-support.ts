import { playNetworks, type NetworksJourney, type NetworksSetup } from '../balance/networks'
import type { NetworksState } from '../src/index'
import { shipped } from './fixed-support'
import { kinds as everyone } from './pace-fixed-support'
import { published } from './pace-support'
import { engine } from './support'

export const DAY = 86_400, LAST = 'digitalSingularity.5', START = 'neuralNetwork.1', tall = shipped('tree.1'), players = everyone
type More = Partial<NetworksSetup>
const kept = <T>(work: (key: string) => T) => { const all = new Map<string, T>(); return (key: string) => { if (!all.has(key)) all.set(key, work(key)); return all.get(key)! } }
export const play = (more: More = {}, id: 'tree.1' | 'infinite.3' = 'tree.1'): NetworksJourney => playNetworks({ engine, catalog: published(id), reaction: 180, until: LAST, days: 120, ...more })
/** The day before which a player has no new skill. Everybody who differs only in those shares the time before it. */
export const early = kept(who => play({ ...players[who], until: START }))
/** The regular player, who buys nothing with money, at the last step of the game. */
export const ended = kept(more => play({ state: structuredClone(early('regular').state), ...JSON.parse(more) as More }))
export const ending = (more: More = {}) => ended(JSON.stringify(more)).steps[LAST]! / DAY
/** The new skills of a branch without its crown, in the order of the catalog. */
export const fresh = (branch: string) => tall.tree.find(b => b.branch === branch)!.places.flat().filter(s => s.from && !s.levelBps).map(s => s.item)
export const branches = tall.tree.map(b => b.branch), crowns = tall.tree.map(b => b.places.at(-1)![0]!)
/** The days of each star from a machine on. */
export function stars(from: NetworksState, last: number, more: More = {}) {
  const g = play({ state: structuredClone(from), until: `star.${last}`, days: from.tick / DAY + 12 * last, ...more }), t = Object.values(g.stars)
  return { days: t.slice(1).map((x, i) => (x - t[i]!) / DAY), at: t.map(x => x / DAY), state: g.state, learned: g.learned }
}
/** These two fill mostly after the ending, so they count at the tenth full star. */
export const LATE = ['intelligence', 'singularity']
/** The day of the tenth full star. */
export const tenth = (more: More = {}) => stars(ended(JSON.stringify(more)).state, 10, more).at.at(-1)!
export const spent = (state: NetworksState) => state.skills.reduce((sum, s) => sum + s.cost, 0)
