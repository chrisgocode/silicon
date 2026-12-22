import { expect, test } from 'vitest'
import { Device, active, bindings } from '../support/world'

// @spec ACC-APP-004
test('outside production a first upload can reach back 30 days, whatever Apple says', async () => {
  expect(bindings.ENVIRONMENT).toBe('development')
  const d = await Device.guest()
  const o = await d.upload([active(40 * 86_400)], { startedAt: '2020-01-01T00:00:00Z', evidence: { downloaded: '', sandbox: true } })
  expect(o).toMatchObject({ status: 'committed', trimmedSeconds: 10 * 86_400, head: { state: { tick: 30 * 86_400 } } })
})
