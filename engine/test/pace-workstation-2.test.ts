import { expect, test } from 'vitest'
import { behind } from './pace-fixed-support'
import { shipped } from './fixed-support'
import { game, sooner } from './pace-server-support'
import { after } from './tree-support'

const ids = shipped('tree.2').stages.flatMap(s => [s, ...s.steps].map((_, i) => `${s.feature}.${i + 1}`))
// @spec ECO-PACE-081
test('a machine that moves in one of eight moments reaches no later step later', () => {
  let old = game('tree.1', { until: 'none', days: 0.7 }).state
  for (const days of [0.7, 0.9, 1.2, 1.6, 2.2, 2.9, 3.6, 4.3]) {
    if (days > 0.7) old = game('tree.1', { until: 'none', days, state: structuredClone(old) }).state
    const moved = after([], { state: structuredClone(old), catalog: shipped('tree.2') }), stay = sooner('tree.1', { state: structuredClone(old) }), go = sooner('tree.2', { state: moved })
    const later = Object.fromEntries(Object.entries(stay).filter(([id]) => !ids.slice(0, moved.steps).includes(id)))
    expect(behind(later, go), `after ${days} days`).toEqual([])
  }
})
