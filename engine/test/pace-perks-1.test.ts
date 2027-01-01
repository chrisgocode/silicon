import { expect, test } from 'vitest'
import { DAY, LAST, START, early, ended, ending, play, players } from './pace-perks-support'

// @spec ECO-PACE-082
test.each(Object.keys(players))('up to Neural Network perks change nothing for %s', who => {
  const old = play({ ...players[who], until: START }, 'tree.2').steps
  expect(Object.keys(old).at(-1)).toBe(START); expect(early(who).steps).toEqual(old)
})
// @spec ECO-PACE-083
test('the ending comes near day 20, and for nobody later than before', () => {
  expect(ending()).toBeGreaterThanOrEqual(17); expect(ending()).toBeLessThanOrEqual(23)
  for (const who of ['light', 'keen']) expect(play(players[who]).steps[LAST]!, who).toBeLessThanOrEqual(play(players[who], 'tree.2').steps[LAST]!)
})
// @spec ECO-PACE-085
test('whoever always buys perks first ends at least three days sooner than without any', () => {
  expect(ending({ perks: 'none' }) - ending({ perks: 'first' })).toBeGreaterThanOrEqual(3)
})
// @spec ECO-PACE-087
test('from day 11 on a new skill or a level of a perk is never more than a day away', () => {
  const { learned, perks, steps } = ended('{}'), end = steps[LAST]!, t = [11 * DAY, ...[...Object.values(learned), ...perks.map(p => p.at)].filter(x => x > 11 * DAY && x < end), end].sort((a, b) => a - b)
  expect(perks.length).toBeGreaterThan(30); expect(Math.max(...t.slice(1).map((x, i) => x - t[i]!)) / 3600).toBeLessThanOrEqual(24)
})
