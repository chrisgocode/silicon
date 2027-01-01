import { journey, players, startingAt } from '../balance/simulator'
import { playNetworks, type NetworksJourney, type NetworksSetup } from '../balance/networks'
import { createEngine, type NetworksState, type SkillsState } from '../src/index'
import { fixed as networks, shipped } from './fixed-support'
import { published } from './pace-support'
import { canonical, engine } from './support'

export const HOUR = 3600, DAY = 24 * HOUR, LAST = 'neuralNetwork.5', EVE = 'supercomputer.5'
/** Every question is asked on four calendars, in hours before and after the usual one. */
export const calendars = [-0.3, -0.1, 0.1, 0.3].slice(0, Number(process.env.CALENDARS ?? 4))
type More = Partial<NetworksSetup>
const mean = (all: number[]) => all.reduce((sum, x) => sum + x, 0) / all.length
const once = <T>(work: () => T) => { let value: { it: T } | undefined; return () => (value ??= { it: work() }).it }
/** One game of networks.2. Comparisons look at the machine once a minute, which is enough for them. */
export const play = (more: More = {}): NetworksJourney => playNetworks({ engine, catalog: published('networks.2'), reaction: 60, until: LAST, days: 45, ...more })

/** The regular player up to the last step of Supercomputer. The games of the era go on from there. */
const eves = calendars.map(shift => once(() => play({ shift, until: EVE })))
/** The Networks era on one calendar, from the last step of Supercomputer. */
export const era = (k: number, more: More | ((s: NetworksState) => More) = {}) => {
  const { state, steps } = eves[k]!(), from = steps[EVE]!, game = play({ shift: calendars[k]!, state: structuredClone(state), ...(typeof more === 'function' ? more(structuredClone(state)) : more) })
  return { ...game, from, seconds: (game.steps[LAST] ?? Infinity) - from }
}
export const usual = calendars.map((_, k) => once(() => era(k)))
export const usualSeconds = () => mean(usual.map(g => g().seconds))
const times = (more: Parameters<typeof era>[1]) => calendars.map((_, k) => era(k, more).seconds)
/** By which share of the usual time these players need longer for the era than others, or than the regular player. */
export const longer = (more: Parameters<typeof era>[1], than?: number[]) => mean(times(more).map((t, k) => t - (than ? than[k]! : usual[k]!().seconds))) / usualSeconds()
const branch = networks.tree.at(-1)!, choice = branch.places.at(-1)!
/** The order of the Networking branch with one of its two paths first. */
export const networking = (path: 'jobs' | 'links' = 'jobs', last = choice[0]!.item) => path === 'jobs' ? ['lanes', 'secondJob', 'reputation', 'autoJobs', last] : ['lanes', 'autoJobs', last, 'secondJob', 'reputation']
const networkers = new Map(choice.map(({ item }) => [item, once(() => times({ first: networking('jobs', item) }))]))
/** The era of a player who learns Networking first and takes one of the two last skills. */
export const networker = (last = choice[0]!.item) => networkers.get(last)!()

/** The goals of the newest list on the last rules that the player below can do without a skill of. Nothing of the big tree opens before Neural Network. */
const newest = (() => {
  const c = shipped('infinite.3'), now = shipped('tree.2')
  for (const [i, s] of c.stages.entries()) { s.operations = now.stages[i]!.operations; s.steps.forEach((x, k) => { x.operations = now.stages[i]!.steps[k]!.operations }) }
  return new TextEncoder().encode(canonical(c))
})()
/** The regular player who starts at every second hour of the day. One visit more or less at night weighs as much as a whole upgrade, so few starting times measure the calendar instead. */
const starts = Array.from({ length: Number(process.env.STARTS ?? 12) }, (_, i) => i * 24 / Number(process.env.STARTS ?? 12)).map(hour => startingAt(players.regular, hour))
/** The time up to the last step of Supercomputer under the newest goals, and by which share others need longer for it. */
const first = (more: More) => playNetworks({ engine, catalog: newest, reaction: 60, until: EVE, days: 45, ...more }).steps[EVE] ?? Infinity
const early = starts.map(player => once(() => first({ player }))), mornings = new Map<string, number[]>()
export function dawn(more: More): number[] {
  const key = JSON.stringify(more)
  if (!mornings.has(key)) mornings.set(key, starts.map(player => first({ player, ...more })))
  return mornings.get(key)!
}
/** The economy design names these five, which stay just below a tenth. */
export const least = (item: string) => ['balancing', 'cluster', 'wide', 'planes', 'rhythm'].includes(item) ? 0.07 : 0.1
export const later = (more: More, than = early.map(t => t())) => mean(dawn(more)) / mean(than) - 1

/** The regular player on machines.4, seen at certain seconds, also after its last stage. */
export const watch4 = (days: number, moments: number[]) => {
  const { states, ...game } = journey({ engine: createEngine(), catalog: published('machines.4'), player: players.regular, days, moments, reaction: 60 })
  return { ...game, states: states as SkillsState[] }
}

const era5 = (from?: string) => from !== undefined && networks.stages.findIndex(s => s.feature === from) >= networks.stages.findIndex(s => s.feature === 'dataCenter')
const entries = [...networks.upgrades.map(u => [u.item, u.from] as const), ...networks.designs.map(d => [d.item, d.from] as const), ...networks.research.map(p => [p.feature, p.from] as const)]
/** Everything of the Networks era, and everything before it, that a player can leave out. Several files share the lists and use several cores. */
export const choices5 = (file: number, files: number) => entries.filter(([, from]) => era5(from)).map(([item]) => item).filter((_, i) => i % files === file - 1)
export const choicesBefore = (file: number, files: number) => [...entries.filter(([, from]) => !era5(from)).map(([item]) => item), 'plan'].filter((_, i) => i % files === file - 1)
