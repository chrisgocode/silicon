import { expect, test } from 'vitest'
import type { NetworksState } from '../src/index'
import { behind, kinds } from './pace-fixed-support'
import { calendars, DAY, EVE, eve, LAST, play, steps } from './pace-awakening-support'

// @spec ECO-PACE-042
test('moving from networks.2 at each of twelve moments makes no later step come later', () => {
  let old: NetworksState | undefined
  for (const days of [0.05, 0.3, 0.8, 1.6, 2.7, 4, 5.3, 6.6, 8, 9.6, 11.4, 14]) {
    old = play({ until: 'none', days, ...(old ? { state: old } : {}) }, 'networks.2').state
    const stay = play({ state: structuredClone(old), until: EVE }, 'networks.2').steps, go = play({ state: structuredClone(old), until: EVE }).steps
    expect(behind(stay, go), `after ${days} days`).toEqual([])
  }
})
// @spec ECO-PACE-043
test('whoever waited longer after Neural Network enters further on and still has days before them', () => {
  let state = structuredClone(eve(String(calendars.length - 1)).state), entered = 0; const from = state.tick
  for (const days of [14, 30, 60, 120]) {
    state = play({ state, until: 'none', days: from / DAY + days, reaction: 180 }, 'networks.2').state
    const at = steps(play({ state: structuredClone(state), until: 'none', days: state.tick / DAY }).state).length, game = play({ state: structuredClone(state), days: state.tick / DAY + 30 })
    expect(at, `after ${days} days`).toBeGreaterThanOrEqual(entered); entered = at
    expect((game.steps[LAST]! - state.tick) / DAY, `after ${days} days`).toBeGreaterThanOrEqual(3)
  }
  expect(entered).toBeGreaterThan(steps(eve('0').state).length)
})
// @spec ECO-PACE-044
test.each(Object.entries(kinds))('%s reaches every step of the earlier eras on the same tick as before', (_, who) => {
  const old = play({ until: EVE, ...who }, 'networks.2').steps
  expect(Object.keys(old).length).toBeGreaterThan(40)
  expect(play({ until: EVE, ...who }).steps).toEqual(old)
})
