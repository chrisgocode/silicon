import { playNetworks, type NetworksJourney, type NetworksSetup } from '../balance/networks'
import type { NetworksState } from '../src/index'
import { awake } from './awakening-support'
import { shipped } from './fixed-support'
import { published } from './pace-support'
import { engine } from './support'

export const HOUR = 3600, DAY = 24 * HOUR, EVE = 'planetaryComputer.5', LAST = 'interstellarNetwork.5', wide = shipped('expansion.1')
/** Every question is asked on four calendars, in hours before and after the usual one. */
export const calendars = [-0.3, -0.1, 0.1, 0.3].slice(0, Number(process.env.CALENDARS ?? 4))
type More = Partial<NetworksSetup>
const mean = (all: number[]) => all.reduce((sum, x) => sum + x, 0) / all.length
const kept = <T>(work: (key: string) => T) => { const all = new Map<string, T>(); return (key: string) => { if (!all.has(key)) all.set(key, work(key)); return all.get(key)! } }
export const play = (more: More = {}, id: 'expansion.1' | 'awakening.1' = 'expansion.1'): NetworksJourney => playNetworks({ engine, catalog: published(id), reaction: 60, until: LAST, days: 110, ...more })

/** The machine at the last step of Planetary Computer, on each calendar. Both catalogs are the same up to there, see ECO-PACE-054. */
export const eve = kept(k => play({ shift: calendars[+k]!, until: EVE }, 'awakening.1'))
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
const old = new Set([...awake.upgrades, ...awake.designs].map(x => x.item).concat(awake.research.map(p => p.feature)))
/** Everything of the era that a player can leave out, with the step that brings it. Several files share the list and use several cores. */
export const entries = [...[...wide.upgrades, ...wide.designs].map(x => [x.item, `${x.from}.1`] as const), ...wide.research.map(p => [p.feature, `${p.from}.1`] as const), ...wide.outposts!.places.map(p => [p.item, p.from] as const)].filter(([id]) => !old.has(id))
export const share = <T>(list: readonly T[], file: number, files: number) => list.filter((_, i) => i % files === file - 1)
const all = wide.stages.flatMap(s => [1, 2, 3, 4, 5].map(n => `${s.feature}.${n}`))
/** The last step before one, when what comes with it is not there yet. */
export const before = (step: string) => all[all.indexOf(step) - 1]!
export const steps = (s: NetworksState) => wide.stages.flatMap(x => [1, ...x.steps.map((_, i) => i + 2)].map(n => `${x.feature}.${n}`)).slice(0, s.steps)
