import type { Daily, NetworksCatalog, NetworksEvent, NetworksProposal, NetworksState, Pass, PassSeason } from '../src/index'
import * as Y from './daily-support'
import { shipped } from './fixed-support'
import * as N from './networks-support'
import * as T from './tree-support'

/** The published list with seasons. pass.test.ts compares it with the table of the design. */
export const list = shipped('season.1'), rules = list.pass!, track = rules.tracks[0]!, { DAY, WEEK, left } = Y
export const edited = (change: (c: NetworksCatalog) => void) => T.edited(change, list)
/** The goals of the whole way to the last level: twenty for the first ten, three for each of the other forty. */
export const LAST_LEVEL = 50, ALL_GOALS = 140
/** A save that has not begun its first season. */
export const FIRST: Pass = { item: 'copper', number: 1, goals: 0, rewards: [], medals: [], played: [] }
export const medal = (item: string, number: number) => ({ item, number })
/** A season that the app has never heard of. */
export const frost = (track = 'standard'): PassSeason => ({ item: 'frost', name: 'Frost', color: '9fe8ff', light: 'e4f9ff', track })
/** A machine with one Overclock to go for a goal, in the third week of its first season. */
export const at = (step: string, pass: Partial<Pass> = {}, daily: Partial<Daily> = {}, changes: Partial<NetworksState> = {}): NetworksState =>
  ({ ...Y.at(step, { goals: [Y.goal('overclocks', 5, 4)], ...daily }, changes), stateVersion: 12, pass: { ...FIRST, weeks: 3, ...pass } })
export const fresh = (step: string, changes: Partial<NetworksState> = {}): NetworksState => ({ ...Y.fresh(step, changes), stateVersion: 12, pass: structuredClone(FIRST) })
/** The same machine with so many seconds left of its week. */
export const turning = (s: NetworksState, seconds: number): NetworksState => ({ ...s, daily: { ...s.daily!, shift: left(s, seconds, true) } })
export const attempt = (events: NetworksEvent[], state: NetworksState, catalog = list) => N.attempt(events, { catalog, state })
export const play = (events: NetworksEvent[], state: NetworksState, catalog = list) => N.play(events, { catalog, state })
export const ask = (s: NetworksState, a: NetworksProposal, catalog = list) => N.ask(s, a, catalog)
export const collect = (after = 0) => N.act({ kind: 'collectPass' }, after)
/** What an hour and a step would pay now. */
export const worth = (s: NetworksState) => { const { pays } = N.present(s, list).pass!; return { cycles: pays.find(p => p.seconds)!.cycles!, insights: pays.find(p => p.steps)!.insights! } }
