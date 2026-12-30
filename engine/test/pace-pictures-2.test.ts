import { expect, test } from 'vitest'
import { play } from './pace-expansion-support'
import { unlike } from './pace-pictures-support'

// @spec CLI-PIC-075
test('every picture of the Expansion era starts almost empty and ends almost full', () => {
  expect(unlike(play, 'planetaryComputer', 'interstellarNetwork')).toEqual({ stages: 6, wrong: [] })
}, 600_000)
