import type { Daily, NetworksCatalog, NetworksEvent, NetworksProposal, NetworksState, Pass } from '../src/index'
import * as Y from './daily-support'
import { shipped } from './fixed-support'
import * as N from './networks-support'
import * as T from './tree-support'

/** The published list with seasons. pass.test.ts compares it with the table of the design. */
export const list = shipped('season.1'), rules = list.pass!, { DAY, WEEK, left } = Y
export const edited = (change: (c: NetworksCatalog) => void) => T.edited(change, list)
/** The goals of the whole way to the last level: twenty for the first ten, three for each of the other forty. */
export const LAST_LEVEL = 50, ALL_GOALS = 140
/** A machine with one Overclock to go for a goal, in the third week of its first season. */
export const at = (step: string, pass: Partial<Pass> = {}, daily: Partial<Daily> = {}, changes: Partial<NetworksState> = {}): NetworksState =>
  ({ ...Y.at(step, { goals: [Y.goal('overclocks', 5, 4)], ...daily }, changes), stateVersion: 12, pass: { number: 1, goals: 0, weeks: 3, rewards: [], medals: [], ...pass } })
export const fresh = (step: string, changes: Partial<NetworksState> = {}): NetworksState => ({ ...Y.fresh(step, changes), stateVersion: 12, pass: { number: 1, goals: 0, rewards: [], medals: [] } })
/** The same machine with so many seconds left of its week. */
export const turning = (s: NetworksState, seconds: number): NetworksState => ({ ...s, daily: { ...s.daily!, shift: left(s, seconds, true) } })
export const attempt = (events: NetworksEvent[], state: NetworksState, catalog = list) => N.attempt(events, { catalog, state })
export const play = (events: NetworksEvent[], state: NetworksState, catalog = list) => N.play(events, { catalog, state })
export const ask = (s: NetworksState, a: NetworksProposal, catalog = list) => N.ask(s, a, catalog)
export const collect = (after = 0) => N.act({ kind: 'collectPass' }, after)
export const worth = (s: NetworksState) => N.present(s, list).pass!
