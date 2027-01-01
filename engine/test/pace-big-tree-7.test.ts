import { expect, test } from 'vitest'
import { crowns, DAY, ended, play, spent, stars } from './pace-big-tree-support'

// Every way to a crown must be open, so this machine receives Insights until it has learned the whole tree. Then it keeps enough for one level.
const rich = structuredClone(ended('{}').state); rich.insights += 12_000
const from = stars(rich, 6, { crowns: 'none' }).state
from.insights = Math.max(spent(from) + 1000, from.paidInsights!.steps + from.paidInsights!.universes)
const next = (more: string[] | 'none') => { const g = play({ state: structuredClone(from), until: 'star.7', days: from.tick / DAY + 30, crowns: more }); return { days: (g.stars[7]! - from.tick) / DAY, crowns: g.crowns } }
const none = next('none').days
// @spec ECO-PACE-074
test.each(crowns.map(c => c.item))('a level of %s fills the next star in ten elevenths of the time', item => {
  const one = next([item])
  expect(one.crowns).toEqual([item]); expect(one.days / none).toBeLessThanOrEqual(10 / 11)
})
