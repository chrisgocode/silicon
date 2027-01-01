import { expect, test } from 'vitest'
import { DAY, after, ended, perks, stars } from './pace-perks-support'

/** These two are made for what comes after the ending, so they count at the third full star. */
const late = ['perkOperations', 'perkUniverses'], mean = (x: number[]) => x.reduce((a, b) => a + b) / x.length
// @spec ECO-PACE-084
test.each(perks.filter(p => !late.includes(p)))('without %s the steps come later on average', without => {
  const less = ended(JSON.stringify({ without })).steps, whole = ended('{}').steps
  expect(mean(after.map(s => less[s]! / whole[s]! - 1))).toBeGreaterThan(0)
})
// @spec ECO-PACE-084
test.each(late)('without %s the third full star comes later', without => {
  const third = (more: object) => stars(ended(JSON.stringify(more)).state, 3, more).stars[3]! / DAY
  expect(third({ without }) - third({})).toBeGreaterThan(0)
})
