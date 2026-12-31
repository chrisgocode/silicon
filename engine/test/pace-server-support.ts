import { playNetworks, type NetworksSetup } from '../balance/networks'
import { published } from './pace-support'
import { engine } from './support'

export const HOUR = 3600, DAY = 24 * HOUR
type List = 'infinite.2' | 'infinite.3'
export const game = (list: List, more: Partial<NetworksSetup> = {}) => playNetworks({ engine, catalog: published(list), reaction: 60, until: 'dataCenter.1', days: 60, ...more })
export const sooner = (list: List, more?: Partial<NetworksSetup>) => game(list, more).steps
