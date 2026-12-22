import { describe, expect, test } from 'vitest'
import { Device, active, api, away, bindings, buy, canonical, clock, eventually, event, expected, foundation, got, outage, pair, repeatOff, repeatOn, research, second, staff, uid } from './support/world'

const bootstrap = async () => got(await api('GET', '/v1/bootstrap?build=1'), 200)
const reject = async (path: string, body: unknown, code: number) => { const r = await staff.call('POST', path, body); if (r.status === 201) { const c = await staff.confirm(r.body); expect(c.status).toBe(code) } else expect(r.status).toBe(code) }
async function moved(d: Device, catalogId = 'foundation.2') {
  const digest = await staff.digest(got(await api('GET', `/v1/catalogs/${catalogId}`), 200))
  return d.call('POST', '/v1/migrations', { expected: d.head.position, target: { catalogId, digest } })
}
async function migrate(d: Device) {
  const r = await moved(d)
  if (r.status === 202) await d.finish(r); else got(r, 200)
  return (await d.sync()).head
}

// Pins: the app waits this long before it sends a decision (client, lifecycle).
// @spec CAT-DIST-008
test('bootstrap states how long the app collects decisions', async () => {
  expect((await bootstrap()).syncSeconds).toBe(30)
  const before = bindings.SYNC_SECONDS
  bindings.SYNC_SECONDS = '5'
  try { expect((await bootstrap()).syncSeconds).toBe(5) } finally { bindings.SYNC_SECONDS = before }
})

describe('publishing rules', () => {
  // @spec CAT-PUB-001, CAT-PUB-002, CAT-DIST-003
  test('a stored catalog never changes and stays available', async () => {
    const before = await api('GET', '/v1/catalogs/foundation.1')
    got(before, 200)
    await staff.publish(second())
    const altered = { ...foundation, coreBase: '1' }
    await reject('/ops/v1/catalogs', { catalog: altered, digest: await staff.digest(altered), reason: 'Trying to change it' }, 409)
    expect((await api('GET', '/v1/catalogs/foundation.1')).text).toBe(before.text)
    expect((await bootstrap()).active.catalogId).toBe('foundation.2')
  })
  // @spec CAT-PUB-003
  test('a wrong digest is refused', async () => {
    await reject('/ops/v1/catalogs', { catalog: second(), digest: '0'.repeat(64), reason: 'Wrong digest here' }, 422)
    got(await api('GET', '/v1/catalogs/foundation.2'), 404)
  })
  // @spec CAT-PUB-004
  test.each([
    ['repeated IDs', { milestones: [foundation.milestones[0], foundation.milestones[0]] }],
    ['unordered thresholds', { milestones: [...foundation.milestones].reverse() }],
    ['a cooldown shorter than its boost', { boost: { ...foundation.boost, cooldown: 9 } }]
  ])('%s are refused', async (_name, changes) => {
    const catalog = second(changes)
    await reject('/ops/v1/catalogs', { catalog, digest: await staff.digest(catalog), reason: 'An invalid catalog' }, 422)
    got(await api('GET', '/v1/catalogs/foundation.2'), 404)
  })
  // @spec CAT-PUB-004
  test('zero durations and unknown effects are refused', async () => {
    for (const changes of [{ boost: { ...foundation.boost, duration: 0 } }, { freeCycles: 1 }]) got(await staff.call('POST', '/ops/v1/catalogs', undefined, { raw: JSON.stringify({ catalog: second(changes), digest: '0'.repeat(64), reason: 'An invalid catalog' }) }), 400, 'badInput')
  })
  // @spec CAT-PUB-005
  test('rules without a tested way to move existing saves cannot go live', async () => {
    await staff.stage(second({ stateVersion: 2 }))
    await reject('/ops/v1/policies', await staff.policy('activate', 'foundation.2'), 409)
    expect((await bootstrap()).active.catalogId).toBe('foundation.1')
  })
  // @spec CAT-PUB-006
  test.each([{ minimumBuild: 99 }, { ruleVersion: 99 }])('rules that no released app or engine supports cannot go live: %o', async changes => {
    await staff.stage(second(changes))
    await reject('/ops/v1/policies', await staff.policy('activate', 'foundation.2'), 409)
    expect((await bootstrap()).active.catalogId).toBe('foundation.1')
  })
  // @spec CAT-PUB-007
  test('a known ID cannot be given to something else', async () => {
    const catalog = second({ research: { ...foundation.research, feature: 'memory' } })
    await reject('/ops/v1/catalogs', { catalog, digest: await staff.digest(catalog), reason: 'Reusing an ID' }, 422)
  })
})

describe('making rules active', () => {
  // @spec CAT-ACT-001
  test('the active catalog and revision change together', async () => {
    const before = await bootstrap()
    await staff.stage(second())
    const proposal = got(await staff.call('POST', '/ops/v1/policies', await staff.policy('activate', 'foundation.2')), 201), seen: any[] = []
    const change = staff.confirm(proposal)
    for (let i = 0; i < 10; i++) seen.push(await bootstrap())
    await change
    seen.push(await bootstrap())
    for (const b of seen) expect(b.policyRevision > before.policyRevision).toBe(b.active.catalogId === 'foundation.2')
    expect(seen.at(-1).active.catalogId).toBe('foundation.2')
  })
  // Pins: a proposal is void once its target moved (operations, staff controls and recovery).
  // @spec CAT-ACT-002
  test('a proposal made against an old revision is refused', async () => {
    const old = (await bootstrap()).policyRevision
    await staff.publish(second())
    await staff.stage(second({ catalogId: 'foundation.3' }))
    await reject('/ops/v1/policies', await staff.policy('activate', 'foundation.3', old), 409)
    expect((await bootstrap()).active.catalogId).toBe('foundation.2')
  })
  // @spec CAT-ACT-003, MCH-RUN-002
  test('replaced rules still confirm the history made with them', async () => {
    const d = await Device.guest()
    await d.play(active(5))
    await staff.publish(second())
    expect((await d.play(buy('core', '40', 5))).catalog.catalogId).toBe('foundation.1')
  })
  // @spec CAT-ACT-004, CAT-MIG-012
  test('a rollback changes new games only', async () => {
    const d = await Device.guest(), stay = await Device.guest()
    await d.play(active(5)); await stay.play(active(5))
    await staff.publish(second())
    const head = await migrate(d), revision = (await bootstrap()).policyRevision
    await staff.apply('/ops/v1/policies', await staff.policy('rollback', 'foundation.1'))
    const after = await bootstrap()
    expect(after.active.catalogId).toBe('foundation.1')
    expect(after.policyRevision).toBeGreaterThan(revision)
    expect(after.migratesFrom).not.toContain('foundation.2')
    expect((await d.sync()).head).toEqual(head)
    got(await moved(d, 'foundation.1'), 409, 'unsupportedVersion')
    expect((await stay.play(active(5))).catalog.catalogId).toBe('foundation.1')
  })
  // @spec CAT-ACT-005, CAT-ACT-008, CAT-MIG-009
  test('uploads on disabled rules are held, then confirmed when the rules return', async () => {
    const d = await Device.guest()
    const before = await d.play(active(5))
    await staff.publish(second())
    await staff.apply('/ops/v1/policies', await staff.policy('disable', 'foundation.1'))
    clock.advance(10)
    const r = await d.settle(await d.send([buy('core', '40', 10)]))
    expect(r).toMatchObject({ status: 'held', retryReason: 'catalogDisabled' })
    expect((await d.sync()).head.position).toEqual(before.position)
    await staff.apply('/ops/v1/policies', await staff.policy('reenable', 'foundation.1'))
    await eventually(async () => { const { alarm, repairScan } = await import('./support/world'); await repairScan(); await alarm(d.profileId); return got(await d.call('GET', `/v1/replays/${r.uploadId}`), 200) }, x => x.status === 'committed', 'the held upload being confirmed')
  })
  // @spec CAT-ACT-007
  test('disabling is pending until accepted work has settled', async () => {
    const d = await Device.guest(), uploadId = uid('upload'), taps = Array.from({ length: 256 }, () => repeatOff(1))
    await staff.publish(second())
    clock.advance(256)
    got(await d.send(taps.slice(0, 128), { uploadId, final: false, startedAt: clock.iso(-256) }), 202)
    got(await d.send(taps.slice(128), { uploadId, chunkIndex: 1, sequence: 129, first: false }), 202)
    const p = got(await staff.call('POST', '/ops/v1/policies', await staff.policy('disable', 'foundation.1')), 201), work = got(await staff.confirm(p), 202)
    expect(work.status).toMatch(/queued|running/)
    await d.settle({ status: 202, body: { uploadId, status: 'replaying' } } as any)
    const { repairScan } = await import('./support/world')
    await eventually(async () => { await repairScan(); return got(await staff.call('GET', `/ops/v1/jobs/${work.jobId}`), 200) }, j => j.status === 'succeeded', 'the disable finishing')
  })
  // @spec CAT-ACT-009
  test('the active catalog cannot simply be turned off', async () => {
    await reject('/ops/v1/policies', await staff.policy('disable', 'foundation.1'), 409)
    expect((await bootstrap()).active.catalogId).toBe('foundation.1')
  })
})

describe('serving rules', () => {
  // @spec CAT-DIST-001
  test('bootstrap describes the current release', async () => {
    expect(await bootstrap()).toEqual({ serverTime: clock.iso(), active: { catalogId: 'foundation.1', digest: await staff.digest(foundation) }, migratesFrom: [], minimumBuild: 1, policyRevision: expect.any(Number), ranked: false, commerce: false, syncSeconds: 30 })
    await staff.publish(second())
    expect((await bootstrap()).migratesFrom).toEqual(['foundation.1'])
  })
  // @spec CAT-DIST-002
  test('bootstrap says it is unavailable rather than guessing', async () => {
    await bootstrap()
    const restore = outage('DB', 'prepare', 'batch', 'withSession')
    const r = await api('GET', '/v1/bootstrap?build=1')
    restore()
    got(r, 503, 'unavailable')
    expect(Number(r.headers.get('Retry-After'))).toBeGreaterThan(0)
  })
  // @spec CAT-DIST-004
  test('an unchanged catalog is not sent again', async () => {
    const first = await api('GET', '/v1/catalogs/foundation.1'), etag = first.headers.get('ETag')!
    got(first, 200)
    expect(etag).toMatch(/^"/)
    const again = await api('GET', '/v1/catalogs/foundation.1', { headers: { 'If-None-Match': etag } })
    expect([again.status, again.text]).toEqual([304, ''])
  })
  // @spec CAT-DIST-006
  test('an app that is too old is told which build it needs', async () => {
    const { bindings } = await import('./support/world')
    bindings.RELEASED_BUILD = '7'
    await staff.publish(second({ minimumBuild: 7 }))
    expect((await bootstrap()).minimumBuild).toBe(7)
    const d = await Device.guest()
    expect((await d.play(active(5))).catalog.catalogId).toBe('foundation.1')
  })
  // @spec CAT-DIST-007
  test('the stored foundation catalog is the one the app ships with', async () => {
    const served = await api('GET', '/v1/catalogs/foundation.1')
    expect(canonical(got(served, 200))).toBe(canonical(foundation))
    expect(await staff.digest(foundation)).toBe('a320015d830a834a40f9ebddf8a68d51c76ef76cb29a2d17c0baebc8c6a1b1d2')
  })
})

describe('moving a save to new rules', () => {
  const busy = [active(200), research('200'), repeatOn('2000'), event(150, { kind: 'overclock' }), away(5)]
  // Pins: an open absence keeps its used and allowed seconds (economy, settlement and arithmetic).
  // @spec CAT-MIG-001, CAT-MIG-004, MCH-MIG-001, MCH-POS-002
  test('keeps everything the player has and takes no time', async () => {
    const d = await Device.guest(), before = await d.play(...busy)
    expect(before.state).toMatchObject({ job: { level: 1 }, boost: { opsFactor: 3 }, away: { used: 5, allowance: 7200 }, repeatCeiling: '2000' })
    await staff.publish(second({ awaySeconds: 60, boost: { ...foundation.boost, opsFactor: 9 } }))
    clock.advance(900)
    const after = await migrate(d), { repeatCeiling: _, ...kept } = before.state
    expect(after).toMatchObject({ catalog: { catalogId: 'foundation.2' }, anchor: before.anchor, position: { generation: 1, revision: before.position.revision + 1 } })
    expect(after.state).toEqual(kept)
  })
  // @spec CAT-MIG-006
  test('keeps earned and promised research bonuses', async () => {
    const d = await Device.guest(), catalog = second({ research: { ...foundation.research, bonusBps: 100 } })
    await d.play(active(200), research('200'), active(180), research('400'))
    await staff.publish(catalog)
    await migrate(d)
    expect((await d.play(active(360))).state.researchBonusBps).toBe(1000)
    expect((await d.play(research('600'), active(540))).state.researchBonusBps).toBe(1100)
  })
  // @spec CAT-MIG-005
  test('keeps levels above a new limit and stops further purchases', async () => {
    const d = await Device.guest()
    await d.play(buy('memory', '30', 5), buy('memory', '120', 20))
    await staff.publish(second({ maxLevel: 2 }))
    expect((await migrate(d)).state.memory).toBe(3)
    clock.advance(100)
    expect(got(await d.send([buy('memory', '270', 100)]), 422, 'illegalAction').reason).toBe('maxLevel')
  })
  // @spec MCH-MIG-002, MCH-MIG-003
  test('needs the current position and the active catalog', async () => {
    const d = await Device.guest()
    await d.play(active(5))
    await staff.publish(second())
    const digest = await staff.digest(second())
    got(await d.call('POST', '/v1/migrations', { expected: { ...d.head.position, revision: 0 }, target: { catalogId: 'foundation.2', digest } }), 409, 'stalePosition')
    await staff.stage(second({ catalogId: 'foundation.3' }))
    got(await d.call('POST', '/v1/migrations', { expected: d.head.position, target: { catalogId: 'foundation.3', digest: await staff.digest(second({ catalogId: 'foundation.3' })) } }), 409)
    expect((await d.sync()).head.catalog.catalogId).toBe('foundation.1')
  })
  // Pins: history keeps the rules it was made with (content, migration and rollback).
  // @spec CAT-MIG-007, MCH-MIG-004, MCH-MERGE-005
  test('late history on the old rules is judged by the old rules, then compared', async () => {
    const { phone, ipad } = await pair()
    await staff.publish(second())
    await migrate(phone)
    clock.advance(20)
    const o = await ipad.upload([buy('core', '40', 10)])
    expect(o.status).toBe('review')
    const c = await ipad.conflict(o.conflictId)
    expect(c).toMatchObject({ reason: 'migration', proposed: { catalog: { catalogId: 'foundation.1' }, state: expected([active(10), buy('core', '40', 10)]) }, cloud: { catalog: { catalogId: 'foundation.2' } } })
  })
  // @spec CAT-MIG-003, MCH-CONF-010
  test('an open conflict does not block the move', async () => {
    const { phone, ipad } = await pair()
    clock.advance(20)
    await phone.upload([buy('core', '40', 5)])
    const o = await ipad.upload([buy('core', '40', 5)]), c = await ipad.conflict(o.conflictId)
    await staff.publish(second())
    expect((await migrate(phone)).catalog.catalogId).toBe('foundation.2')
    got(await ipad.resolve(c, 'proposed'), 409, 'staleComparison')
    expect((await ipad.conflict(o.conflictId)).cloud.catalog.catalogId).toBe('foundation.2')
  })
  // @spec CAT-MIG-008
  test('old rules still work half a year after they were replaced', async () => {
    const d = await Device.guest()
    await d.play(active(5))
    await staff.publish(second())
    await staff.apply('/ops/v1/policies', await staff.policy('retire', 'foundation.1')).catch(() => undefined) // Refused or ignored while a save still uses it.
    for (let i = 0; i < 9; i++) { clock.advance(20 * 86_400); d.session = got(await d.call('POST', '/v1/sessions/refresh', { refreshToken: d.session.refreshToken }), 200) }
    expect(await d.upload([away(180 * 86_400), buy('core', '40')])).toMatchObject({ status: 'committed', head: { catalog: { catalogId: 'foundation.1' } } })
  })
})
