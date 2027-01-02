import type { Daily, NetworksCatalog, NetworksEvent, NetworksProposal, NetworksState, Pass, PassKind } from '../src/index'
import * as Y from './daily-support'
import { shipped } from './fixed-support'
import * as N from './networks-support'
import * as T from './tree-support'

/** The published list whose seasons fill with XP. xp.test.ts compares it with the table of the design. */
export const list = shipped('season.2'), rules = list.pass!, track = rules.tracks[0]!, gains = rules.gains!, LEVEL = 200, LAST = 50
export const edited = (change: (c: NetworksCatalog) => void) => T.edited(change, list)
export const worthOf = (kind: PassKind) => gains.find(g => g.item === kind)!.xp
/** A save that has not begun its first season. */
export const FIRST: Pass = { item: 'copper', number: 1, xp: 0, counts: [], rewards: [], medals: [], played: [] }
/** A machine without goals of the day, in the third week of its first season. */
export const at = (step: string, pass: Partial<Pass> = {}, daily: Partial<Daily> = {}, changes: Partial<NetworksState> = {}): NetworksState =>
  ({ ...Y.at(step, daily, changes), stateVersion: 13, pass: { ...FIRST, weeks: 3, ...pass } })
/** The same before Daily started. */
export const fresh = (step: string, pass: Partial<Pass> = {}, changes: Partial<NetworksState> = {}): NetworksState => ({ ...Y.fresh(step, changes), stateVersion: 13, pass: { ...structuredClone(FIRST), ...pass } })
/** A machine just below a step, which it reaches at once. */
export const below = (step: string, pass: Partial<Pass> = {}, changes: Partial<NetworksState> = {}): NetworksState => {
  const all = N.steps(list), i = all.findIndex(x => x.id === step), s = fresh(all[i - 1]!.id, pass, changes)
  return { ...s, operations: String(BigInt(all[i]!.operations) - 1n), opsRemainder: 999, cores: '9', memory: '9' }
}
export const turning = (s: NetworksState, seconds: number): NetworksState => ({ ...s, daily: { ...s.daily!, shift: Y.left(s, seconds, true) } })
export const attempt = (events: NetworksEvent[], state?: NetworksState, catalog = list) => N.attempt(events, { catalog, ...(state ? { state } : {}) })
export const play = (events: NetworksEvent[], state?: NetworksState, catalog = list) => N.play(events, { catalog, ...(state ? { state } : {}) })
export const ask = (s: NetworksState, a: NetworksProposal, catalog = list) => N.ask(s, a, catalog)
export const collect = (after = 0) => N.act({ kind: 'collectPass' }, after)
/** What an hour and a step would pay now. */
export const worth = (s: NetworksState) => { const { pays } = N.present(s, list).pass!; return { cycles: pays.find(p => p.seconds)!.cycles!, insights: pays.find(p => p.steps)!.insights! } }
