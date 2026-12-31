import { expect, test } from 'vitest'
import { play } from './pace-infinite-support'
import { unlike } from './pace-pictures-support'

// @spec CLI-PIC-075
test('every picture of the Infinite era starts almost empty and ends almost full', () => {
  expect(unlike(o => play(o, 'infinite.3'), 'interstellarNetwork', 'digitalSingularity')).toEqual({ stages: 6, wrong: [] })
}, 600_000)
