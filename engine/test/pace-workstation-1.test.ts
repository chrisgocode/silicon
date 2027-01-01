import { expect, test } from 'vitest'
import { players, startingAt, type Player } from '../balance/simulator'
import { behind, kinds } from './pace-fixed-support'
import { HOUR, sooner } from './pace-server-support'

// @spec ECO-PACE-079
test.each(Object.entries(kinds))('with a shorter Workstation %s reaches no step later and Server at least an hour earlier', (_, who) => {
  const old = sooner('tree.1', who), now = sooner('tree.2', who)
  expect(Object.keys(old).length).toBe(Object.keys(now).length); expect(behind(old, now)).toEqual([])
  expect((old['server.1']! - now['server.1']!) / HOUR).toBeGreaterThanOrEqual(1)
})
const half: Player = { first: 1800, visits: [[8, 1800], [13, 1800], [20, 1800]] }
// @spec ECO-PACE-080
test.each([...Object.entries(players).flatMap(([name, p]) => [[name, p], [`${name} from 9`, startingAt(p, 9)]]), ['three visits of half an hour', half]] as [string, Player][])('Workstation and Server keep %s busy', (_, player) => {
  const s = sooner('tree.2', { player }), all = [...[1, 2, 3].map(n => s[`workstation.${n}`]!), ...[1, 2, 3, 4, 5].map(n => s[`server.${n}`]!), s['supercomputer.1']!]
  expect((s['server.1']! - s['workstation.1']!) / HOUR).toBeLessThanOrEqual(16); expect((s['supercomputer.1']! - s['server.1']!) / HOUR).toBeLessThanOrEqual(37)
  expect(Math.max(...all.slice(1).map((t, i) => t - all[i]!)) / HOUR).toBeLessThanOrEqual(12)
})
