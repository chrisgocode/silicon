import { expect, test } from 'vitest'
import { START, early, play, players } from './pace-big-tree-support'

// @spec ECO-PACE-078
test.each(Object.keys(players))('before Neural Network nothing changes for %s', who => {
  const old = play({ ...players[who], until: START }, 'infinite.3').steps
  expect(Object.keys(old).at(-1)).toBe(START); expect(early(who).steps).toEqual(old)
})
