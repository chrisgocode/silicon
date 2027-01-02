import { playNetworks, type NetworksJourney, type NetworksSetup } from '../balance/networks'
import { DAY, LAST, WEEK, play as daily } from './pace-daily-support'
import { published } from './pace-support'
import { engine } from './support'

export { DAY, LAST, WEEK, daily }
/** The regular player with the published list of seasons, who collects every reward at the next look. */
export const play = (more: Partial<NetworksSetup> = {}): NetworksJourney => playNetworks({ engine, catalog: published('season.1'), reaction: 180, until: LAST, days: 120, ...more })
