import { runInDurableObject } from 'cloudflare:test'
import { expect, test } from 'vitest'
import { authenticate } from '../src/access'
import type { Event, State } from '../../engine/src/contract'
import { Device, active, alarm, backedUp, bindings, buy, clock, damage, expected, foundation, got, outage, pair, player, repeatOff, repeatOn, research, second, staff, workUntil } from './support/world'

/** Rules that only matter in rare moments. Each test fails when its check is taken out of the server. */

const NOTHING = { params: {}, query: {}, body: undefined, key: '', bodyDigest: '' }
const recovery = async (d: Device) => got(await d.call('GET', '/v1/recovery'), 200)
const prove = (d: Device, checkpoint: unknown) => d.call('POST', '/v1/recovery/evidence', { checkpoint })
const until = (d: Device, wanted: string) => workUntil(d.profileId, () => recovery(d), s => s.status === wanted, `recovery reaching ${wanted}`, 1)
const rest = async (d: Device) => { for (let i = 0; i < 4; i++) { clock.advance(1); await alarm(d.profileId) } }
/** The newest save is damaged, and the newest backup is one position older. */
async function damaged() {
  const { phone, ipad } = await pair()
  await backedUp(phone, () => phone.play(active(10)))
  const saved = phone.head, restore = outage('ARCHIVE', 'put')
  await phone.play(buy('core', '40', 10)); await alarm(phone.profileId)
  restore(); await damage(phone.profileId)
  got(await phone.call('GET', '/v1/sync'), 409, 'recoveryHold')
  return { phone, ipad, saved }
}

// @spec MCH-TIME-010
test('time that the server clock lost is not credited, even when some of it would fit', async () => {
  const d = await Device.guest()
  await d.play(active(10))
  clock.advance(1000)
  await d.upload([active(5)])
  clock.advance(-500)
  expect(await d.upload([active(100)])).toMatchObject({ trimmedSeconds: 100, head: { state: { tick: 15 } } })
})
// @spec MCH-UP-018, MCH-UP-015
test('a confirmed purchase sent again under a new upload counts once', async () => {
  const d = await Device.guest(), tap = buy('core', '40', 10), wait = active(5)
  await d.play(tap)
  clock.advance(5)
  expect(await d.upload([tap, wait])).toMatchObject({ status: 'committed', head: { state: expected([tap, wait]) } })
})
/** Purchases that leave too little for the next research level. */
function spend(from: State): Event[] {
  const try_ = (s: State, done: Event[]): Event[] | undefined => {
    const rate = Math.min(s.cores * foundation.coreRate, s.memory * foundation.memoryRate)
    if (Number(s.cycles) + rate * 5 < Number(foundation.research.baseCost) * 2) return done
    for (const [item, base, level] of [['core', foundation.coreBase, s.cores], ['memory', foundation.memoryBase, s.memory]] as const) {
      const price = Number(base) * level * level
      if (price > Number(s.cycles)) continue
      const e = buy(item, String(price)), found = try_(expected([e], s), [...done, e])
      if (found) return found
    }
    return undefined
  }
  return try_(from, [])!
}
// @spec MCH-MERGE-002, MCH-MERGE-004
test('a level that repeated on one device is not silently lost to purchases on the other', async () => {
  const { phone, ipad } = await pair({ play: [active(1), buy('core', '40'), buy('memory', '30', 4), active(90), research('200'), repeatOn('5000')] })
  const start = ipad.head.state as State, wait = active(178), purchases = spend(expected([wait], start))
  expect(expected([active(181)], start).job).toMatchObject({ level: 2 })
  clock.advance(181)
  expect(await phone.upload([wait, ...purchases])).toMatchObject({ status: 'committed' })
  expect((await ipad.upload([active(181), repeatOff()])).status).toBe('review') // A device with nothing but time never asks (MCH-MERGE-015).
})
// @spec MCH-CONF-009, MCH-ARCH-002, MCH-ARCH-003
test('a save that claimed too much time can be restored only after that time has passed', async () => {
  const d = await Device.guest()
  await d.play(active(10))
  clock.advance(1)
  const o = await d.upload([buy('core', '40', 1), buy('core', '160', 60)]), c = await d.conflict(o.conflictId)
  await d.finish(await d.resolve(c, 'cloud')); await d.sync()
  const kept = async () => got(await d.call('GET', '/v1/archives'), 200).items[0], restore = async (id: string) => d.call('POST', `/v1/archives/${id}/restore`, { expected: d.head.position })
  expect((await kept()).branch).toMatchObject({ eligible: false, reason: 'insufficientTime' })
  got(await restore((await kept()).archiveId), 409, 'conflict')
  clock.advance(60)
  expect((await kept()).branch.eligible).toBe(true)
  await d.finish(await restore((await kept()).archiveId))
  expect((await d.sync()).head.state.cores).toBe(3)
})
// @spec OPS-DR-003, OPS-DR-005, OPS-DR-008
test('a proof older than the last known save is offered, not published', async () => {
  const { phone, saved } = await damaged()
  got(await prove(phone, saved), 202)
  expect((await until(phone, 'choice')).candidate.position).toEqual(saved.position)
  await rest(phone)
  got(await phone.call('GET', '/v1/sync'), 409, 'recoveryHold')
})
// @spec OPS-DR-004
test('play that leads somewhere other than the last known save proves nothing', async () => {
  const { phone, saved } = await damaged()
  got(await prove(phone, saved), 202)
  got(await phone.call('POST', '/v1/replays', await phone.chunk([active(7)], { base: saved.position })), 202)
  expect((await until(phone, 'choice')).candidate.position).toEqual(saved.position)
  await rest(phone)
  got(await phone.call('GET', '/v1/sync'), 409, 'recoveryHold')
})
// @spec OPS-DR-013
test('a save older than the recovered one is not offered afterwards', async () => {
  const { phone, ipad, saved } = await damaged()
  await ipad.finish(await ipad.call('POST', '/v1/recovery/restore', { candidateId: (await until(ipad, 'choice')).candidate.candidateId }))
  expect(ipad.head.position.revision).toBeLessThan(saved.position.revision)
  got(await prove(phone, ipad.head), 202)
  await rest(phone)
  expect(await recovery(phone)).toMatchObject({ status: 'published' })
})
// @spec ACC-SESS-006, ACC-SESS-007
test('a request already on its way when its sign-in closes is refused by the save itself', async () => {
  const { phone, ipad } = await pair(), onItsWay = await authenticate(bindings, ipad.session.accessToken, 'q-test')
  await phone.finish(await phone.call('POST', `/v1/sessions/${ipad.session.sessionId}/revoke`))
  expect(await player(phone.profileId).call('sync', onItsWay, NOTHING)).toMatchObject({ problem: { code: 'unauthorized' } })
})
// @spec CAT-ACT-005
test('a slow request cannot bring back an older release policy', async () => {
  const d = await Device.guest(), slow = await authenticate(bindings, d.session.accessToken, 'q-test')
  await staff.publish(second())
  await d.sync()
  await player(d.profileId).call('sync', slow, NOTHING)
  const known = await runInDurableObject(player(d.profileId), (_o, s) => JSON.parse(s.storage.sql.exec<{ value: string }>(`select value from meta where key = 'policy'`).one().value))
  expect(known.revision).toBeGreaterThan(slow.policy.revision)
  expect(known.active).toBe('foundation.2')
})
