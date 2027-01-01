import { expect, test } from 'vitest'
import { DAY, LAST, play } from './pace-perks-support'

const old = play({}, 'tree.2'), moments = Array.from({ length: 12 }, (_, i) => Math.round(old.steps[LAST]! * (i + 0.5) / 12))
// @spec ECO-PACE-089
test.each(moments)('whoever moves at second %d reaches every later step no later', at => {
  const then = play({ until: 'none', days: at / DAY }, 'tree.2').state, now = play({ state: then })
  for (const [step, t] of Object.entries(old.steps)) if (t > at) expect(now.steps[step]!, step).toBeLessThanOrEqual(t)
})
