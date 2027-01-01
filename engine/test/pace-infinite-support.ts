import { playNetworks, type NetworksJourney, type NetworksSetup } from '../balance/networks'
import { players } from '../balance/simulator'
import type { NetworksState } from '../src/index'
import { shipped } from './fixed-support'
import { published } from './pace-support'
import { engine } from './support'

export const HOUR = 3600, DAY = 24 * HOUR, EVE = 'interstellarNetwork.5', LAST = 'digitalSingularity.5', vast = shipped('infinite.1'), before8 = shipped('expansion.1')
/** Every question is asked on four calendars, in hours before and after the usual one. */
export const calendars = [-0.3, -0.1, 0.1, 0.3].slice(0, Number(process.env.CALENDARS ?? 4))
type More = Partial<NetworksSetup>
const mean = (all: number[]) => all.reduce((sum, x) => sum + x, 0) / all.length
const kept = <T>(work: (key: string) => T) => { const all = new Map<string, T>(); return (key: string) => { if (!all.has(key)) all.set(key, work(key)); return all.get(key)! } }
export const play = (more: More = {}, id: 'infinite.1' | 'infinite.3' | 'expansion.1' | 'tree.2' = 'infinite.1'): NetworksJourney => playNetworks({ engine, catalog: published(id), reaction: 60, until: LAST, days: 150, ...more })

/** The machine at the last step of Interstellar Network, on each calendar. Nobody gets there later with the newer catalog, see ECO-PACE-065. */
export const eve = kept(k => play({ shift: calendars[+k]!, until: EVE }, 'expansion.1'))
/** The regular player from there up to a step. */
const upTo = kept(key => { const [k, until] = key.split(' '); return until === EVE ? eve(k!) : play({ shift: calendars[+k!]!, state: structuredClone(eve(k!).state), until: until! }) })
/** The rest of the era from a step on, for one kind of player. */
const rest = kept(key => {
  const [k, from, more] = key.split(' '), { state } = upTo(`${k} ${from}`), game = play({ shift: calendars[+k!]!, state: structuredClone(state), ...JSON.parse(more!) })
  return { ...game, seconds: (game.steps[LAST] ?? Infinity) - state.tick }
})
/** The era of a player on one calendar. Two players who do the same up to `from` share the time before it. */
export const era = (k: number, more: More = {}, from = EVE) => {
  const game = rest(`${k} ${from} ${JSON.stringify(more).replaceAll(' ', '')}`), start = eve(String(k)).state.tick
  return { ...game, start, seconds: game.seconds + upTo(`${k} ${from}`).state.tick - start }
}
const seconds = (more: More, from?: string) => calendars.map((_, k) => era(k, more, from).seconds)
/** By which share of the usual time these players need longer for the era. */
export const longer = (more: More, from?: string, than: More = {}) => mean(seconds(more, from).map((t, k) => t - seconds(than, from)[k]!)) / mean(seconds(than, from))
const old = new Set([...before8.upgrades, ...before8.designs].map(x => x.item).concat(before8.research.map(p => p.feature)))
/** Everything of the era that a player can leave out, with the step that brings it. Several files share the list and use several cores. */
export const entries = [...[...vast.upgrades, ...vast.designs].map(x => [x.item, `${x.from}.1`] as const), ...vast.research.map(p => [p.feature, `${p.from}.1`] as const)].filter(([id]) => !old.has(id))
export const share = <T>(list: readonly T[], file: number, files: number) => list.filter((_, i) => i % files === file - 1)
const all = vast.stages.flatMap(s => [1, 2, 3, 4, 5].map(n => `${s.feature}.${n}`))
/** The last step before one, when what comes with it is not there yet. */
export const before = (step: string) => all[all.indexOf(step) - 1]!
export const steps = (s: NetworksState) => all.slice(0, s.steps)
/** The skills of the last branch, one after the other. */
export const branch = vast.tree.at(-1)!.places.flat().map(s => s.item)

/** The three kinds of players after the ending. */
export const kinds: Record<string, More> = { regular: {}, light: { player: players.light }, keen: { player: players.keen } }
/** The machine of a kind of player at the last step of the game. */
export const ended = kept(kind => play({ ...kinds[kind], days: 200, reaction: 180 }).state)
/** The days that a player needs for each star after the first one that is not full yet at the start. */
export function stars(state: NetworksState, last: number, more: More = {}) {
  const days: number[] = []; let now = structuredClone(state)
  for (let star = now.universes!.full + 1; star <= last; star++) { const at = now.tick; now = play({ state: now, until: `star.${star}`, days: at / DAY + 40, reaction: 180, ...more }).state; days.push((now.tick - at) / DAY) }
  return { days, state: now }
}
