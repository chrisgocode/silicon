import { expect, test } from 'vitest'
import { behind, kinds } from './pace-fixed-support'
import { DAY, sooner } from './pace-server-support'

// @spec ECO-PACE-067
test.each(Object.entries(kinds))('with a shorter Server %s reaches no step later and Data Center at least a day earlier', (_, who) => {
  const old = sooner('infinite.2', who), now = sooner('infinite.3', who)
  expect(Object.keys(old).length).toBe(Object.keys(now).length); expect(behind(old, now)).toEqual([])
  expect((old['dataCenter.1']! - now['dataCenter.1']!) / DAY).toBeGreaterThanOrEqual(1)
})
