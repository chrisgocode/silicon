import { expect, test } from 'vitest'
import { play } from './pace-infinite-support'
import { unlike } from './pace-pictures-support'

// @spec CLI-PIC-075
test('every picture from Computer on starts almost empty and ends almost full', () => {
  expect(unlike(o => play(o, 'tree.2'), 'computer', 'dataCenter')).toEqual({ stages: 5, wrong: [] })
  expect(unlike(o => play(o, 'infinite.3'), 'dataCenter', 'planetaryComputer')).toEqual({ stages: 11, wrong: [] })
}, 600_000)
