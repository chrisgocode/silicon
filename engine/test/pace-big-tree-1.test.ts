import { expect, test } from 'vitest'
import { DAY, LAST, ending, ended, play, players } from './pace-big-tree-support'

// @spec ECO-PACE-070
test('the ending comes in the fourth week, and for nobody later than before', () => {
  expect(ending()).toBeGreaterThanOrEqual(25); expect(ending()).toBeLessThanOrEqual(32)
  for (const who of ['light', 'keen']) expect(play(players[who]).steps[LAST]!, who).toBeLessThanOrEqual(play(players[who], 'infinite.3').steps[LAST]!)
})
// @spec ECO-PACE-071
test('from day 10 on a new skill is never more than two days away', () => {
  const { learned, steps } = ended('{}'), end = steps[LAST]!, t = [10 * DAY, ...Object.values(learned).filter(x => x > 10 * DAY && x < end), end].sort((a, b) => a - b)
  expect(t.length).toBeGreaterThan(30); expect(Math.max(...t.slice(1).map((x, i) => x - t[i]!)) / 3600).toBeLessThanOrEqual(48)
})
