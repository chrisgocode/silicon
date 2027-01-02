import { expect, test } from 'vitest'
import { DAY, LAST, WEEK, play } from './pace-pass-support'

// @spec ECO-PACE-096
test('the regular player reaches the last level of each season within its first thirty full days', () => {
  const monday = 3, end = play({ monday }), { levels, seasons } = play({ monday, state: structuredClone(end.state), until: 'never', days: 90 }), begun = end.steps['computer.1']! / DAY
  const tops = [...end.levels, ...levels].filter(l => l.level === 50); expect(end.steps[LAST]).toBeDefined(); expect(tops.length).toBeGreaterThanOrEqual(2); expect(seasons.length).toBeGreaterThanOrEqual(2)
  expect(tops[0]!.item).toBe('copper'); expect(tops[0]!.at / DAY - Math.ceil(begun)).toBeLessThanOrEqual(30)
  for (const s of seasons) expect(s.level).toBe(50); for (const [i, s] of seasons.slice(0, -1).entries()) expect((tops[i + 1]!.at - s.at) / DAY).toBeLessThanOrEqual(30)
  expect(seasons[1]!.at - seasons[0]!.at).toBe(5 * WEEK)
}, 1_200_000)
