import type { Daily, DailyKind, NetworksCatalog, NetworksEvent, NetworksProposal, NetworksState } from '../src/index'
import { shipped } from './fixed-support'
import * as N from './networks-support'
import * as T from './tree-support'

/** The published list with goals and prizes. daily.test.ts compares it with the tables of the design. */
export const list = shipped('daily.1'), rules = list.daily!, DAY = 86_400, WEEK = 7 * DAY
export const edited = (change: (c: NetworksCatalog) => void) => T.edited(change, list)
export const goal = (item: DailyKind, need: number | bigint, done: number | bigint = 0): Daily['goals'][number] => ({ item, need: String(BigInt(need) * 1000n), done: String(BigInt(done) * 1000n) })
/** A machine at a step that makes next to nothing, with this in its state of Daily. Its day began with its clock. */
export const at = (step: string, daily: Partial<Daily> = {}, changes: Partial<NetworksState> = {}): NetworksState => {
  const s = T.still(step, changes)
  return { ...s, stateVersion: 11, daily: { done: 0, goals: [], next: 0, prizes: [], shift: (DAY - s.tick % DAY) % DAY + DAY, ...daily } }
}
/** The same before Daily started. */
export const fresh = (step: string, changes: Partial<NetworksState> = {}): NetworksState => { const s = at(step, {}, changes); delete s.daily!.shift; return s }
/** A distance of the weeks with so many seconds left of the day, or of the week. */
export const left = (s: NetworksState, seconds: number, week = false) => (10 * WEEK - s.tick - seconds - (week ? 0 : 3 * DAY)) % WEEK
export const attempt = (events: NetworksEvent[], state: NetworksState, catalog = list) => N.attempt(events, { catalog, state })
export const play = (events: NetworksEvent[], state: NetworksState, catalog = list) => N.play(events, { catalog, state })
export const ask = (s: NetworksState, a: NetworksProposal, catalog = list) => N.ask(s, a, catalog)
export const begin = (number: number, after = 0) => N.act({ kind: 'startDaily', number }, after)
export const swap = (item: DailyKind, after = 0) => N.act({ kind: 'swapGoal', item }, after)
export const open = (number: number, after = 0) => N.act({ kind: 'openPrize', number }, after)
export const kinds = (s: NetworksState) => s.daily!.goals.map(g => g.item)
export const worth = (s: NetworksState) => N.present(s, list).daily!
