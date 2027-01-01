import type { NetworksCatalog, NetworksEvent, NetworksProposal, NetworksState } from '../src/index'
import { shipped } from './fixed-support'
import * as N from './networks-support'
import * as T from './tree-support'

/** The published list with perks. perks.test.ts compares it with the tables of the design. */
export const perked = shipped('perks.1'), perks = perked.perks!.kinds, perk = (item: string) => perks.find(k => k.item === item)!
export const edited = (change: (c: NetworksCatalog) => void) => T.edited(change, perked)
/** What level n of a perk costs, in whole Insights. */
export const price = (item: string, level: number) => Math.floor(perk(item).cost * 1.35 ** (level - 1) + 1e-9)
/** A learned perk with everything paid for its levels. */
export const owns = (item: string, level: number): NetworksState['skills'][number] => ({ item, cost: Array.from({ length: level }, (_, n) => price(item, n + 1)).reduce((a, b) => a + b, 0), bonuses: perk(item).effects.map(e => e.bonus), level })
export const learn = (item: string, quotedInsights = price(item, 1), after = 0) => N.act({ kind: 'learn', item, quotedInsights }, after)
export const attempt = (events: NetworksEvent[], state: NetworksState, catalog = perked) => N.attempt(events, { catalog, state })
export const play = (events: NetworksEvent[], state: NetworksState, catalog = perked) => N.play(events, { catalog, state })
export const ask = (s: NetworksState, a: NetworksProposal) => N.ask(s, a, perked)
