import { expect, test } from 'vitest'
import type { NetworksState } from '../src/index'
import { behind, kinds } from './pace-fixed-support'
import { calendars, DAY, EVE, eve, LAST, play, steps } from './pace-expansion-support'

// @spec ECO-PACE-052
test('moving from awakening.1 at each of twelve moments makes no later step come later', () => {
  let old: NetworksState | undefined
  for (const days of [0.05, 0.5, 1.5, 3, 5, 7.5, 10, 13, 16, 19, 22, 25]) {
    old = play({ until: 'none', days, ...(old ? { state: old } : {}) }, 'awakening.1').state
    const stay = play({ state: structuredClone(old), until: EVE }, 'awakening.1').steps, go = play({ state: structuredClone(old), until: EVE }).steps
    expect(behind(stay, go), `after ${days} days`).toEqual([])
  }
})
// @spec ECO-PACE-053
test('whoever waited longer after Planetary Computer enters at the same step or a later one and still has days before them', () => {
  let state = structuredClone(eve(String(calendars.length - 1)).state), entered = 0; const from = state.tick
  for (const days of [14, 30, 60, 120]) {
    state = play({ state, until: 'none', days: from / DAY + days, reaction: 180 }, 'awakening.1').state
    const at = steps(play({ state: structuredClone(state), until: 'none', days: state.tick / DAY }).state).length, game = play({ state: structuredClone(state), days: state.tick / DAY + 30 })
    expect(at, `after ${days} days`).toBeGreaterThanOrEqual(entered); entered = at
    expect((game.steps[LAST]! - state.tick) / DAY, `after ${days} days`).toBeGreaterThanOrEqual(3)
  }
})
// @spec ECO-PACE-054
test.each(Object.entries(kinds))('%s reaches every step of the earlier eras on the same tick as before', (_, who) => {
  const old = play({ until: EVE, ...who }, 'awakening.1').steps
  expect(Object.keys(old).length).toBeGreaterThan(70)
  // A short visit can end with the first step of the new era already reached.
  expect(play({ until: EVE, ...who }).steps).toMatchObject(old)
})
