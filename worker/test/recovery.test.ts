import { describe, expect, test } from 'vitest'
import { removeAccount } from './support/deletion'
import { Device, active, alarm, alerts, audit, away, backedUp, backups, bindings, buy, clock, damage, got, outage, pair, repairScan, staff, uid, workUntil } from './support/world'

const status = async (d: Device) => got(await d.call('GET', '/v1/recovery'), 200)
const evidence = (d: Device, checkpoint = d.head) => d.call('POST', '/v1/recovery/evidence', { checkpoint })
const until = (d: Device, wanted: string) => workUntil(d.profileId, () => status(d), s => s.status === wanted, `recovery reaching ${wanted}`, 1)
const accept = (d: Device, candidateId: string) => d.call('POST', '/v1/recovery/restore', { candidateId })

/** A linked player whose newest save reached the cloud but not the backup. */
async function behind() {
  const { phone, ipad, subject } = await pair()
  await backedUp(phone, () => phone.play(active(10)))
  const saved = phone.head, restore = outage('ARCHIVE', 'put')
  const newer = await phone.play(buy('core', '40', 10))
  await alarm(phone.profileId)
  restore()
  await damage(phone.profileId)
  return { phone, ipad, subject, saved, newer }
}

describe('a damaged cloud save', () => {
  // @spec OPS-DR-001, MCH-PROOF-004
  test('stops syncing instead of starting over', async () => {
    const { phone, ipad } = await behind()
    got(await phone.call('GET', '/v1/sync'), 409, 'recoveryHold')
    got(await ipad.send([active(1)]), 409, 'recoveryHold')
    expect((await status(phone)).status).not.toBe('none')
  })
  // Pins: a signed checkpoint proves its exact position (machine, checkpoint proof).
  // @spec OPS-DR-003, OPS-DR-011, MCH-PROOF-001
  test('is restored without a question when a device proves the newest save', async () => {
    const { phone, newer } = await behind()
    got(await evidence(phone), 202)
    await until(phone, 'published')
    const s = await phone.sync()
    expect(s.head).toMatchObject({ state: newer.state, anchor: newer.anchor, position: { generation: 2, revision: 0 } })
    expect(s.recoveredFrom).toEqual(newer.position)
  })
  // @spec MCH-PROOF-006, MCH-PROOF-009
  test('accepts play made on the restored checkpoint as ordinary history', async () => {
    const { phone, newer } = await behind()
    got(await evidence(phone), 202)
    await until(phone, 'published')
    await phone.sync()
    clock.advance(3000)
    const o = await phone.upload([active(50)], { base: newer.position })
    expect(o).toMatchObject({ status: 'committed', head: { position: { generation: 2, revision: 1 }, state: { tick: newer.state.tick + 50 } } })
    expect((await phone.sync()).recoveredFrom).toEqual(newer.position)
  })
  // @spec OPS-DR-004, MCH-PROOF-005, MCH-PROOF-007
  test('recovers a confirmation whose reply never arrived', async () => {
    const { phone } = await pair()
    await backedUp(phone, () => phone.play(active(10)))
    const known = phone.head, restore = outage('ARCHIVE', 'put')
    clock.advance(10)
    const chunk = await phone.chunk([buy('core', '40', 10)])
    const lost = await phone.settle(await phone.call('POST', '/v1/replays', chunk)) // The phone never sees this.
    restore()
    await damage(phone.profileId)
    got(await phone.call('POST', '/v1/replays', chunk), 409, 'recoveryHold')
    got(await evidence(phone, known), 202)
    expect((await status(phone)).status).not.toBe('published')
    expect(got(await phone.call('POST', '/v1/replays', chunk), 202).status).toBe('held')
    await until(phone, 'published')
    expect((await phone.sync()).head.state).toEqual(lost.head.state)
    expect(got(await phone.call('GET', `/v1/replays/${chunk.uploadId}`), 200).status).toBe('committed')
  })
  // @spec OPS-DR-002, OPS-DR-005, OPS-DR-006, OPS-DR-008
  test('offers the newest backup and waits for the owner', async () => {
    const { ipad, saved } = await behind()
    const offer = await until(ipad, 'choice')
    expect(offer.candidate).toMatchObject({ position: saved.position, state: saved.state, savedAt: expect.any(String) })
    clock.advance(86_400 * 5)
    ipad.session = got(await ipad.call('POST', '/v1/sessions/refresh', { refreshToken: ipad.session.refreshToken }), 200)
    for (let i = 0; i < 3; i++) { await alarm(ipad.profileId); await repairScan() }
    got(await ipad.call('GET', '/v1/sync'), 409, 'recoveryHold')
    await ipad.finish(await accept(ipad, offer.candidate.candidateId))
    expect((await ipad.sync()).head).toMatchObject({ state: saved.state, position: { generation: 2, revision: 0 } })
  })
  // @spec OPS-DR-007
  test('refuses an offer that has been replaced', async () => {
    const { phone, ipad } = await behind()
    const old = (await until(ipad, 'choice')).candidate.candidateId
    got(await evidence(phone), 202)
    await until(phone, 'published')
    got(await accept(ipad, old), 409)
    expect((await ipad.sync()).head.state.cores).toBe(2)
  })
  // @spec OPS-DR-009
  test('cannot be requested as an undo', async () => {
    const d = await Device.guest()
    await backedUp(d, () => d.play(active(10)))
    const old = d.head
    await d.play(buy('core', '40', 5))
    await evidence(d, old)
    await alarm(d.profileId)
    const s = await status(d)
    expect(s.status).toBe('none')
    expect(s.candidate).toBeUndefined()
    got(await accept(d, uid('candidate')), 409)
    expect((await d.sync()).head.state.cores).toBe(2)
  })
  // @spec OPS-DR-013, MCH-PROOF-009
  test('offers a newer save that turns up after an older one was accepted', async () => {
    const { phone, ipad, newer, saved } = await behind()
    await ipad.finish(await accept(ipad, (await until(ipad, 'choice')).candidate.candidateId))
    expect((await ipad.sync()).recoveredFrom).toEqual(saved.position)
    got(await evidence(phone, newer), 202)
    const offer = await until(phone, 'choice')
    expect(offer.candidate).toMatchObject({ position: newer.position, state: newer.state })
    await phone.finish(await accept(phone, offer.candidate.candidateId))
    expect((await phone.sync()).head.state).toEqual(newer.state)
  })
  // @spec OPS-DR-012, MCH-PROOF-010
  test('compares history built on a save the cloud lost', async () => {
    const { phone, ipad, newer } = await behind()
    await ipad.finish(await accept(ipad, (await until(ipad, 'choice')).candidate.candidateId))
    clock.advance(20)
    const lost = await phone.settle(await phone.send([active(5)], { base: newer.position, sequence: 1 }))
    expect(['held', 'review']).toContain(lost.status)
    expect((await ipad.sync()).head.state.cores).toBe(1)
    got(await evidence(phone, newer), 202)
    const review = await workUntil(phone.profileId, async () => got(await phone.call('GET', `/v1/replays/${lost.uploadId}`), 200), r => r.status === 'review', 'a comparison for the lost save', 1)
    expect((await phone.conflict(review.conflictId)).proposed.state).toMatchObject({ cores: 2 })
  })
  // @spec MCH-PROOF-008
  test('lets a device resend an upload that was not part of the restored save', async () => {
    const { phone, ipad, saved } = await behind(), tap = active(7)
    const offer = await until(ipad, 'choice')
    clock.advance(10)
    got(await evidence(ipad, ipad.head), 202) // An older save, so it proves nothing newer.
    const chunk = await ipad.chunk([tap])
    expect(got(await ipad.call('POST', '/v1/replays', chunk), 202).status).toBe('held')
    const current = (await status(ipad)).candidate ?? offer.candidate
    await ipad.finish(await accept(ipad, current.candidateId))
    expect(got(await ipad.call('GET', `/v1/replays/${chunk.uploadId}`), 200).status).toBe('expired')
    await ipad.sync()
    expect(ipad.head.state).toEqual(saved.state)
    expect(await ipad.upload([tap])).toMatchObject({ status: 'committed' })
    expect(phone.profileId).toBe(ipad.profileId)
  })
  // @spec MCH-PROOF-002, MCH-PROOF-003
  test('rejects a checkpoint that was edited or belongs to someone else', async () => {
    const { phone, newer } = await behind(), stranger = await Device.guest()
    await stranger.play(active(5))
    const rich = { ...newer, state: { ...newer.state, cycles: '999999' } }, early = { ...newer, anchor: '2036-01-01T00:00:00.000Z' }, unsigned = { ...newer, proof: 'k1.'.padEnd(64, 'A') }
    for (const bad of [rich, early, unsigned, stranger.head]) got(await evidence(phone, bad), 422)
    expect((await status(phone)).status).not.toBe('published')
  })
  // @spec OPS-DR-014
  test('admits which purchases it can no longer explain', async () => {
    const { phone } = await pair(), tap = buy('core', '40', 10)
    await backedUp(phone, () => phone.play(active(10)))
    const restore = outage('ARCHIVE', 'put')
    await phone.play(tap)
    restore()
    await damage(phone.profileId)
    await phone.call('GET', '/v1/sync')
    got(await evidence(phone), 202)
    await until(phone, 'published')
    expect(got(await phone.call('GET', `/v1/decisions/${tap.eventId}`), 200)).toMatchObject({ status: 'unavailable' })
    expect(got(await staff.call('POST', '/ops/v1/investigations', { caseId: uid('case'), reason: 'Checking a recovery', playerRef: phone.profileId }), 200).evidence.length).toBeGreaterThan(0)
  })
  // @spec OPS-DR-015
  test('is recorded in the audit log', async () => {
    const { phone } = await behind()
    got(await evidence(phone), 202)
    await until(phone, 'published')
    const rows = (await audit()).filter(r => r.subjectRef === phone.profileId)
    expect(rows.length).toBeGreaterThan(0)
    expect(JSON.stringify(rows.at(-1))).toMatch(/proof|checkpoint/i)
  })
  // @spec OPS-DR-010
  test('does not bring back a sign-in that was closed', async () => {
    const { phone, ipad } = await pair()
    await backedUp(phone, () => phone.play(active(10)))
    await phone.finish(await phone.call('POST', `/v1/sessions/${ipad.session.sessionId}/revoke`))
    await damage(phone.profileId)
    await phone.call('GET', '/v1/sync')
    got(await evidence(phone), 202)
    await until(phone, 'published')
    got(await ipad.call('GET', '/v1/sync'), 401, 'unauthorized')
    expect(got(await phone.call('GET', '/v1/benefits'), 200).items).toEqual([])
  })
  // @spec OPS-ENV-004, OPS-MON-001
  test('never uses a backup whose contents do not match its digest', async () => {
    const { ipad } = await behind(), seen = alerts()
    for (const o of await backups()) await bindings.ARCHIVE.put(o.key, 'damaged bytes')
    await ipad.call('GET', '/v1/sync')
    for (let i = 0; i < 5; i++) { await alarm(ipad.profileId); await repairScan() }
    const s = await status(ipad)
    expect(s.status).toBe('rebuilding')
    expect(s.candidate).toBeUndefined()
    expect(seen.map(a => a.alert)).toContain('unverifiedRecovery')
  })
})

describe('a guest who comes back later', () => {
  async function returning() {
    const old = await Device.guest()
    await old.play(active(20), buy('core', '40'))
    const checkpoint = old.head, fresh = await Device.guest({ downloaded: '2037-01-01T00:00:00Z' })
    return { old, fresh, checkpoint }
  }
  const bring = (d: Device, checkpoint: unknown) => d.call('POST', '/v1/saves/import', { checkpoint })
  // @spec MCH-SEED-001, MCH-SEED-003, MCH-SEED-008
  test('continues from the signed save in a new profile', async () => {
    const { old, fresh, checkpoint } = await returning()
    const head = got(await bring(fresh, checkpoint), 200)
    expect(head).toMatchObject({ state: checkpoint.state, catalog: checkpoint.catalog, anchor: checkpoint.anchor, position: { generation: 1, revision: 1 }, nextSequence: 1 })
    expect(head.proof).not.toBe(checkpoint.proof)
    expect((await old.sync()).head.position).toEqual(checkpoint.position)
    expect(got(await fresh.call('GET', '/v1/sessions'), 200).items.map((s: any) => s.sessionId)).toEqual([fresh.session.sessionId])
  })
  // @spec MCH-SEED-007
  test('can upload later play without download evidence, within real time', async () => {
    const { fresh, checkpoint } = await returning()
    clock.advance(40 * 86_400)
    fresh.session = (await Device.guest()).session
    got(await bring(fresh, checkpoint), 200)
    await fresh.sync()
    const events = [away(40 * 86_400), buy('memory', '30')]
    expect(await fresh.upload(events, { first: false })).toMatchObject({ status: 'committed', trimmedSeconds: 0, head: { state: { tick: 20 + 40 * 86_400, memory: 2 } } })
    expect(await fresh.upload([away(500)])).toMatchObject({ trimmedSeconds: 500 })
  })
  // @spec MCH-SEED-002
  test('cannot replace progress that is already confirmed', async () => {
    const { fresh, checkpoint } = await returning()
    await fresh.play(active(5))
    got(await bring(fresh, checkpoint), 409, 'conflict')
    expect((await fresh.sync()).head.state.tick).toBe(5)
  })
  // @spec MCH-SEED-004
  test('is sent to Apple sign-in when the old profile was linked', async () => {
    const { old, fresh, checkpoint } = await returning()
    await old.link(uid('apple'))
    got(await bring(fresh, checkpoint), 409, 'accountExists')
    expect((await fresh.sync()).head.position.revision).toBe(0)
  })
  // @spec MCH-SEED-004, MCH-SEED-005
  test.each([false, true])('cannot revive a deleted profile (linked: %s)', async linked => {
    const { old, fresh, checkpoint } = await returning()
    if (linked) await old.link(uid('apple'))
    await removeAccount(old)
    got(await bring(fresh, checkpoint), 403, 'forbidden')
    expect((await fresh.sync()).head.position.revision).toBe(0)
  })
  // @spec MCH-SEED-006, MCH-PROOF-003
  test('cannot bring an edited save', async () => {
    const { fresh, checkpoint } = await returning()
    for (const bad of [{ ...checkpoint, state: { ...checkpoint.state, cores: 900 } }, { ...checkpoint, anchor: '2020-01-01T00:00:00.000Z' }, { ...checkpoint, proof: 'k9.'.padEnd(64, 'B') }]) got(await bring(fresh, bad), 422)
    expect((await fresh.sync()).head.position.revision).toBe(0)
  })
  // @spec OPS-PRIV-005, OPS-PRIV-007
  test('can use a signature made with a retired key', async () => {
    const { fresh, checkpoint } = await returning(), keys = JSON.parse(bindings.SIGNING_KEYS)
    bindings.SIGNING_KEYS = JSON.stringify({ active: 'k2', keys: { k2: 'c2Vjb25kLXRlc3Qtc2lnbmluZy1zZWVkLW5vdC1yZWFs' }, retired: { k1: keys.keys.k1 } })
    const head = got(await bring(fresh, checkpoint), 200)
    expect(head.proof.startsWith('k2.')).toBe(true)
  })
})

// @spec MCH-PROOF-001
test('a proof covers its environment, so a staging save is useless in production', async () => {
  const d = await Device.guest()
  await d.play(active(5))
  bindings.ENVIRONMENT = 'staging'
  const other = await Device.guest()
  got(await other.call('POST', '/v1/saves/import', { checkpoint: d.head }), 422)
  bindings.ENVIRONMENT = 'production'
  got(await (await Device.guest()).call('POST', '/v1/saves/import', { checkpoint: d.head }), 200)
})
