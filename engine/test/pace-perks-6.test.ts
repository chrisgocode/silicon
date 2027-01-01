import { expect, test } from 'vitest'
import { DAY, ended, stars } from './pace-perks-support'

/** These two are made for what comes after the ending, so they count at the third full star. */
const late = ['perkOperations', 'perkUniverses']
// @spec ECO-PACE-084
test.each(late)('without %s the third full star comes later', without => {
  const third = (more: object) => stars(ended(JSON.stringify(more)).state, 3, more).stars[3]! / DAY
  expect(third({ without }) - third({})).toBeGreaterThan(0)
})
