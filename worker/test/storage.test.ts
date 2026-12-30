import { runInDurableObject } from 'cloudflare:test'
import { afterEach, expect, test } from 'vitest'
import { Core, SCHEMA } from '../src/core'
import { Device, active, alarm, api, buy, clock, expected, got, overclock, player, secret, uid, type Session } from './support/world'

const { all, run } = Core.prototype
afterEach(() => { Object.assign(Core.prototype, { all, run }) })

// Cloudflare bills every written row, and each index counts as another one.
// @spec OPS-PERF-004
test('a purchase sent alone writes few rows', async () => {
  const d = await Device.guest(), rounds = 20
  await d.play(active(100_000))
  await alarm(d.profileId)
  let rows = 0
  Core.prototype.all = function (query: string, ...v: any[]) { const c = this.sql.exec(query, ...v), found = c.toArray(); rows += c.rowsWritten; return found as any }
  Core.prototype.run = function (query: string, ...v: any[]) { const c = this.sql.exec(query, ...v); c.toArray(); rows += c.rowsWritten }
  await runInDurableObject(player(d.profileId), async (_o, state) => { const set = state.storage.setAlarm.bind(state.storage); (state.storage as any).setAlarm = (t: any) => { rows++; return set(t) } })
  const due = () => runInDurableObject(player(d.profileId), async (_o, state) => { const t = await state.storage.getAlarm(); return t !== null && t <= Date.now() })
  for (let i = 0; i < rounds; i++) { await d.play(active(30)); while (await due()) await alarm(d.profileId) }
  expect(rows / rounds).toBeGreaterThan(10)
  expect(rows / rounds).toBeLessThanOrEqual(27)
})

// Player objects made before the cheaper layout keep their tables.
// @spec OPS-ENV-006
test('a player with the earlier table layout plays on as before', async () => {
  const session = got(await api<Session>('POST', '/v1/guests', { ip: uid('ip'), body: { deviceName: 'Test iPhone', registrationSecret: secret(), catalogId: 'foundation.1' } }), 201)
  const layout = () => runInDurableObject(player(session.profileId), async (_o, state) => state.storage.sql.exec(`select count(*) as n from sqlite_master where sql like '%without rowid%'`).one().n)
  await runInDurableObject(player(session.profileId), async (_o, state) => { state.storage.sql.exec(SCHEMA.replaceAll(', without rowid', '')) })
  const d = new Device(session), history = [active(10), buy('core', '40'), buy('memory', '30'), overclock()]
  await d.sync(); await d.play(...history); await alarm(d.profileId)
  expect(await d.play(active(3600))).toMatchObject({ state: expected([...history, active(3600)]) })
  expect((await d.sync()).head.position.revision).toBe(2)
  expect(await layout()).toBe(0)
  await Device.guest().then(async n => expect(await runInDurableObject(player(n.profileId), async (_o, state) => state.storage.sql.exec(`select count(*) as n from sqlite_master where sql like '%without rowid%'`).one().n)).toBeGreaterThan(10))
})

// Player objects made before rule 5 have no place for decisions that were left out.
// @spec OPS-ENV-003, OPS-ENV-006
test('a player from before rule 5 plays on, and its receipts still answer', async () => {
  const d = await Device.guest(), first = [active(10), buy('core', '40')]
  await d.play(...first)
  await runInDurableObject(player(d.profileId), async (_o, state) => { state.storage.sql.exec('drop table leftOut') })
  const later = [active(5), buy('memory', '30')]
  await d.play(...later)
  for (const e of [...first, ...later]) expect(got(await d.call('GET', `/v1/decisions/${e.eventId}`), 200)).toMatchObject({ status: 'accepted' })
})
