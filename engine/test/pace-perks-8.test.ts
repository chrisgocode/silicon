import { expect, test } from 'vitest'
import { DAY, LAST, play } from './pace-perks-support'

// @spec ECO-PACE-090
test('the stars from the 46th to the 60th take four to eight days each', () => {
  const ended = play({}, 'perks.2'), t = Object.values(play({ state: ended.state, until: 'star.60', days: ended.steps[LAST]! / DAY + 720 }, 'perks.2').stars), days = t.slice(1).map((x, i) => (x - t[i]!) / DAY)
  expect(days).toHaveLength(59); days.slice(44).forEach((d, i) => { expect(d, `star ${i + 46}`).toBeGreaterThanOrEqual(4); expect(d, `star ${i + 46}`).toBeLessThanOrEqual(8) })
}, 2_400_000)
