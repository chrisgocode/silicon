import { expect, test } from 'vitest'
import { DAY, LAST, play } from './pace-big-tree-support'

const old = play({}, 'infinite.3'), moments = Array.from({ length: 12 }, (_, i) => Math.round(old.steps[LAST]! * (i + 0.5) / 12))
// @spec ECO-PACE-077
test.each(moments)('whoever moves at second %d reaches every later step no later', at => {
  const then = play({ until: 'none', days: at / DAY }, 'infinite.3').state, now = play({ state: then })
  for (const [step, t] of Object.entries(old.steps)) if (t > at) expect(now.steps[step]!, step).toBeLessThanOrEqual(t)
})
