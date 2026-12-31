import { expect, test } from 'vitest'
import { playNetworks } from '../balance/networks'
import { kinds } from './pace-fixed-support'
import { published } from './pace-support'
import { engine } from './support'

const LAST = 'supercomputer.5', game = (list: 'infinite.1' | 'infinite.2', who: (typeof kinds)[string]) => playNetworks({ engine, catalog: published(list), reaction: 60, until: LAST, days: 60, ...who }).steps
// Whoever plans two projects between Processor and Computer sees other visits hit or miss a price afterwards, so later steps move by minutes in both directions.
// @spec ECO-PACE-066
test.each(Object.entries(kinds))('with every project in the plan from the first stage on, %s reaches Computer no later', (_, who) => {
  const old = game('infinite.1', who), now = game('infinite.2', who), steps = Object.keys(old), computer = steps.indexOf('computer.1')
  expect(steps.at(-1)).toBe(LAST); expect(computer).toBeGreaterThan(4)
  for (const [i, step] of steps.entries()) expect(now[step]! / old[step]!, step).toBeLessThanOrEqual(i <= computer ? 1 : 1.01)
})
