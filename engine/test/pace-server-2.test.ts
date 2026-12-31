import { expect, test } from 'vitest'
import { players } from '../balance/simulator'
import { play } from './infinite-support'
import { behind } from './pace-fixed-support'
import { shipped } from './fixed-support'
import { DAY, HOUR, game, sooner } from './pace-server-support'

const half = { player: { first: 1800, visits: [[8, 1800], [13, 1800], [20, 1800]] as [number, number][] } }
// @spec ECO-PACE-068
test.each([['regular', {}], ['light', { player: players.light }], ['keen', { player: players.keen }], ['three visits of half an hour', half]])('Server and Supercomputer keep %s busy', (_, who) => {
  const s = sooner('infinite.3', who), all = ['server', 'supercomputer'].flatMap(stage => [1, 2, 3, 4, 5].map(n => s[`${stage}.${n}`]!)).concat(s['dataCenter.1']!)
  expect((s['supercomputer.1']! - s['server.1']!) / DAY).toBeLessThanOrEqual(1.75)
  expect((s['dataCenter.1']! - s['supercomputer.1']!) / DAY).toBeLessThanOrEqual(2.5)
  expect(Math.max(...all.slice(1).map((t, i) => t - all[i]!)) / HOUR).toBeLessThanOrEqual(18)
})
const ids = shipped('infinite.3').stages.flatMap(s => [s, ...s.steps].map((_, i) => `${s.feature}.${i + 1}`))
// @spec ECO-PACE-069
test('a machine that moves in one of eight moments reaches no later step later', () => {
  let old = game('infinite.2', { until: 'none', days: 0.7 }).state
  for (const days of [0.7, 1.1, 1.7, 2.4, 3.1, 3.7, 4.5, 5.5]) {
    if (days > 0.7) old = game('infinite.2', { until: 'none', days, state: structuredClone(old) }).state
    const catalog = shipped('infinite.3'), moved = play([], { state: structuredClone(old), catalog }).state, stay = sooner('infinite.2', { state: structuredClone(old) }), go = sooner('infinite.3', { state: moved })
    const later = Object.fromEntries(Object.entries(stay).filter(([id]) => !ids.slice(0, moved.steps).includes(id)))
    expect(behind(later, go), `after ${days} days`).toEqual([])
  }
})
