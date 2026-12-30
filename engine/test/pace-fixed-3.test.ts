import { describe, expect, test } from 'vitest'
import { fixed, play } from './fixed-support'
import { behind, game } from './pace-fixed-support'
import { DAY, HOUR } from './pace-networks-support'
import { players } from '../balance/simulator'
import type { NetworksState } from '../src/index'

describe('moving from networks.1', () => {
  // The same game for both, so its later part is only played once.
  const moments = [0.05, 0.3, 0.8, 1.6, 2.7, 4, 5.3, 6.6, 8, 9.6, 11.4, 14], old: { state: NetworksState }[] = []
  // @spec ECO-PACE-029
  test('at each of twelve moments no later step comes later', () => {
    for (const days of moments) old.push(game('networks.1', { until: 'none', days, ...(old.length ? { state: old.at(-1)!.state } : {}) }))
    for (const [i, { state }] of old.entries()) {
      const { state: moved } = play([], { state: structuredClone(state) }), stay = game('networks.1', { state: structuredClone(state) }).steps, go = game('networks.2', { state: moved }).steps
      const passed = fixed.stages.flatMap(s => [1, ...s.steps.map((_, k) => k + 2)].map(n => `${s.feature}.${n}`)).slice(0, moved.steps)
      expect(behind(Object.fromEntries(Object.entries(stay).filter(([id]) => !passed.includes(id))), go), `after ${moments[i]} days`).toEqual([])
    }
  })
})

describe('what a player notices', () => {
  // @spec ECO-PACE-030
  test('in the first hour the next new thing is never more than 20 minutes away', () => {
    // The game goes on a little, so that a wait which begins in the first hour is seen to its end.
    const long = 1.5 * HOUR, { bought, learned, steps } = game('networks.2', { player: { ...players.keen, first: long }, reaction: 15, until: 'none', days: long / DAY })
    const fresh = [0, ...Object.values(bought).map(at => Math.min(...at)), ...Object.values(learned), ...Object.values(steps), long].sort((a, b) => a - b)
    expect(fresh.length).toBeGreaterThan(20)
    expect(Math.max(...fresh.slice(1).map((t, i) => fresh[i]! < HOUR ? t - fresh[i]! : 0)) / 60).toBeLessThanOrEqual(20)
  })
  // @spec ECO-PACE-031
  test('a stage never makes the next visits empty', () => {
    const { bought, reached } = game('networks.2'), all = Object.values(bought).flat()
    const counts = fixed.stages.slice(4).map(({ feature }) => all.filter(t => t > reached[feature]! && t <= reached[feature]! + DAY).length)
    for (const n of counts) expect(n).toBeGreaterThanOrEqual(500)
  })
})
