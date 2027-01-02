import type { NetworksCatalog, PassSeason, PassTrack } from '../engine/src/contract'
export function withSeason(list: NetworksCatalog, season: Omit<PassSeason, 'track'> & { place?: number; track: string | PassTrack }, catalogId: string): NetworksCatalog
