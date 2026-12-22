import type { Engine } from '../src/contract'

/** A first sitting in seconds, then visits on every day as [hour, seconds]. */
export interface Player { first: number; visits: [hour: number, seconds: number][] }
/** The players of the economy design, under Checking the pace. */
export const players = {
  light: { first: 600, visits: [8, 12.5, 18, 22].map(h => [h, 60]) },
  regular: { first: 1200, visits: [8, 10, 12.5, 15, 18, 20, 22].map(h => [h, 180]) },
  keen: { first: 3600, visits: [8, 9.5, 11, 12.5, 14, 15.5, 17, 18.5, 20, 21.5, 23].map(h => [h, 420]) }
} satisfies Record<string, Player>

export interface Setup {
  engine: Engine
  /** The published catalog, byte for byte. */
  catalog: Uint8Array
  player: Player
  days: number
  /** One choice this player never makes: the ID of an upgrade or project, `cooler`, or `plan` for plans with several projects. */
  without?: string
}
/** The second at which the machine reached each stage. A stage it did not reach is absent. */
export type Reached = Partial<Record<string, number>>

/** Plays a catalog through the engine with a scripted player who buys the limiting part. */
export function simulate(_setup: Setup): Reached { throw new Error('The balance simulator is not built yet') }
