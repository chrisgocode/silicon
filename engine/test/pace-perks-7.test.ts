import { expect, test } from 'vitest'
import { after, ended, perks } from './pace-perks-support'

const mine = perks.filter(p => !['perkOperations', 'perkUniverses'].includes(p)).filter((_, i) => i % 2 === 1), mean = (x: number[]) => x.reduce((a, b) => a + b) / x.length
// @spec ECO-PACE-084
test.each(mine)('without %s the steps come later on average', without => {
  const less = ended(JSON.stringify({ without })).steps, whole = ended('{}').steps
  expect(mean(after.map(s => less[s]! / whole[s]! - 1))).toBeGreaterThan(0)
})
