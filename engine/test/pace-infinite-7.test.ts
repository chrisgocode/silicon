import { expect, test } from 'vitest'
import type { NetworksState } from '../src/index'
import { behind, kinds } from './pace-fixed-support'
import { DAY, EVE, LAST, calendars, eve, play, steps } from './pace-infinite-support'

// @spec ECO-PACE-063
test('moving from expansion.1 at each of twelve moments makes no later step come later', () => {
  let old: NetworksState | undefined
  for (const days of [0.05, 0.5, 1.5, 4, 8, 12, 16, 20, 25, 30, 35, 40]) {
    old = play({ until: 'none', days, ...(old ? { state: old } : {}) }, 'expansion.1').state
    const stay = play({ state: structuredClone(old), until: EVE }, 'expansion.1').steps, go = play({ state: structuredClone(old), until: EVE }).steps
    expect(behind(stay, go), `after ${days} days`).toEqual([])
  }
})
// @spec ECO-PACE-064
test('whoever waited longer after Interstellar Network enters at the same step or a later one, and after two weeks still has a day before them', () => {
  let state = structuredClone(eve(String(calendars.length - 1)).state), entered = 0; const from = state.tick
  for (const days of [14, 30, 60, 120]) {
    state = play({ state, until: 'none', days: from / DAY + days, reaction: 180 }, 'expansion.1').state
    const at = steps(play({ state: structuredClone(state), until: 'none', days: state.tick / DAY }).state).length, game = play({ state: structuredClone(state), days: state.tick / DAY + 30 })
    expect(at, `after ${days} days`).toBeGreaterThanOrEqual(entered); entered = at
    if (days === 14) expect((game.steps[LAST]! - state.tick) / DAY).toBeGreaterThanOrEqual(1)
  }
})
// @spec ECO-PACE-065
test.each(Object.entries(kinds))('%s reaches every step before Interstellar Network on the same tick as before, and its steps no later', (_, who) => {
  const old = play({ until: EVE, ...who }, 'expansion.1').steps
  expect(Object.keys(old).length).toBeGreaterThan(95)
  // Parts double once more there than under expansion.1, where the list of milestones ends.
  const now = play({ until: EVE, ...who }).steps
  expect(now).toMatchObject(Object.fromEntries(Object.entries(old).filter(([step]) => !step.startsWith('interstellarNetwork')))); expect(behind(old, now)).toEqual([])
})
