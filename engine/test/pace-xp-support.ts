import type { NetworksSetup } from '../balance/networks'
import { kinds } from './pace-fixed-support'
import { DAY, LAST, play as goals } from './pace-pass-support'
import { published } from './pace-support'

export { DAY, LAST, goals }
/** The XP of all fifty levels, and the days of a season before its last four. */
export const WHOLE = 10_000, BEFORE = 31
/** The regular player, or another one, with the published list whose seasons fill with XP. */
export const play = (more: Partial<NetworksSetup> = {}, kind = 'regular') => goals({ catalog: published('season.2'), ...kinds[kind], ...more })
/** A player for whom Daily does not exist. Without its calendar no season ends, so the XP only grows. */
export const without = (kind: string) => {
  const quiet = (more: Partial<NetworksSetup>) => play({ daily: 'none', ...more }, kind), xp = (j: ReturnType<typeof play>) => j.state.pass!.xp!, end = quiet({})
  return { end, xp, quiet, /** So many more days. */ on: (from: typeof end, days: number) => quiet({ state: structuredClone(from.state), until: 'never', days: from.state.tick / DAY + days }) }
}
/** Every season of a player with Daily reaches its last level before its last week. */
export const everySeason = (kind: string, monday: number) => {
  const end = play({ monday }, kind), { levels, seasons } = play({ monday, state: structuredClone(end.state), until: 'never', days: 78 }, kind), tops = [...end.levels, ...levels].filter(l => l.level === 50)
  return { seasons, tops, spare: seasons.map((s, i) => (s.at - (tops[i]?.at ?? Infinity)) / DAY) }
}
