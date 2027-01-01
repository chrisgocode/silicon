import { playNetworks, type NetworksSetup } from '../balance/networks'
import { published } from './pace-support'
import { engine } from './support'

export const HOUR = 3600, DAY = 24 * HOUR
type List = 'infinite.2' | 'infinite.3' | 'tree.1' | 'tree.2'
export const game = (list: List, more: Partial<NetworksSetup> = {}) => playNetworks({ engine, catalog: published(list), reaction: 60, until: 'dataCenter.1', days: 60, ...more })
/** Every step up to Data Center. Its second one can fall on the same tick. */
export const sooner = (list: List, more?: Partial<NetworksSetup>) => Object.fromEntries(Object.entries(game(list, more).steps).filter(([id]) => id !== 'dataCenter.2'))
