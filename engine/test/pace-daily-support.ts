import { playNetworks, type NetworksJourney, type NetworksSetup } from '../balance/networks'
import type { NetworksState } from '../src/index'
import { kinds as everyone } from './pace-fixed-support'
import { published } from './pace-support'
import { engine } from './support'

export const DAY = 86_400, WEEK = 7 * DAY, LAST = 'digitalSingularity.5', players = everyone
type More = Partial<NetworksSetup>
export const play = (more: More = {}): NetworksJourney => playNetworks({ engine, catalog: published('daily.1'), reaction: 180, until: LAST, days: 120, ...more })
export const stars = (from: NetworksState, last: number, more: More = {}) => play({ state: structuredClone(from), until: `star.${last}`, days: from.tick / DAY + 12 * last, ...more })
/** How many goals were finished in each week that ended before the last step, without the week in which Daily opened. `monday` is the first day of a week. */
export function weeks({ goals, steps }: NetworksJourney, monday = 0) {
  const from = Math.ceil((steps['computer.1']! - monday * DAY) / WEEK), to = Math.floor((steps[LAST]! - monday * DAY) / WEEK)
  return Array.from({ length: to - from }, (_, i) => goals.filter(g => g.at > monday * DAY + (from + i) * WEEK && g.at <= monday * DAY + (from + i + 1) * WEEK).length)
}
