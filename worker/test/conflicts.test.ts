import { describe, expect, test } from 'vitest'
import { Device, active, alarm, away, buy, clock, event, eventually, expected, got, overclock, pair, repeatOn, research } from './support/world'
import type { Event } from '../../engine/src/contract'

const started = 10 // pair() plays ten seconds first
/** Both devices play from the same save. The iPad's version is the one that arrives second. */
async function diverge(phone: Event[], ipad: Event[], passed = 600, o: Parameters<typeof pair>[0] = {}) {
  const p = await pair(o)
  clock.advance(passed)
  const first = await p.phone.upload(phone)
  expect(first.status).toBe('committed')
  return { ...p, outcome: await p.ipad.upload(ipad) }
}
const sameCore = () => diverge([buy('core', '40', 5)], [buy('core', '40', 5), active(20)])

describe('combining two devices', () => {
  // @spec MCH-MERGE-001, MCH-MERGE-002, MCH-MERGE-008
  test('a phone purchase and a later iPad purchase combine without a question', async () => {
    const { outcome } = await diverge([buy('memory', '30', 60)], [event(300, { kind: 'buy', item: 'core', quotedCost: '40' }, 'away')])
    expect(outcome.status).toBe('committed')
    // The phone was active for the first 60 seconds. The iPad was away for all 300.
    expect(outcome.head.state).toEqual(expected([active(started), buy('memory', '30', 60), event(240, { kind: 'buy', item: 'core', quotedCost: '40' }, 'away')]))
  })
  // Pins: active time ends an absence and restores its allowance (economy, settlement and arithmetic).
  // @spec MCH-MERGE-008
  test('time counts as active when either device was active, so the away limit is not used up', async () => {
    const { outcome } = await diverge([active(10_000)], [event(10_000, { kind: 'buy', item: 'core', quotedCost: '40' }, 'away')], 10_000)
    expect(outcome.head.state.operations).toBe(expected([active(started + 10_000), buy('core', '40')]).operations)
  })
  // @spec MCH-TIME-011, MCH-MERGE-006
  test('overlapping time is paid once and balances are never added', async () => {
    const { outcome } = await diverge([active(500), buy('memory', '30')], [active(600)])
    expect(outcome.head.state).toMatchObject({ tick: started + 600, cycles: String(100 + 8 * (started + 600) - 30) })
    expect(outcome.head.anchor).toBe(clock.iso())
  })
  // @spec MCH-MERGE-003
  test('an unlock that merely happens earlier is not a conflict', async () => {
    const { outcome } = await diverge([buy('memory', '30', 5), buy('core', '40', 5)], [active(200)])
    expect(outcome.status).toBe('committed')
    expect(outcome.head.state.unlocks[0]).toMatchObject({ feature: 'parallelism', source: 'parallelism', tick: expected([active(started), buy('memory', '30', 5), buy('core', '40', 5), active(190)]).unlocks[0]!.tick })
  })
  // @spec MCH-MERGE-007
  test('on the same second the confirmed choice comes first', async () => {
    const { outcome } = await diverge([repeatOn('400', 5)], [repeatOn('300', 5)], 600, { play: [active(200)] })
    expect(outcome).toMatchObject({ status: 'committed', head: { state: { repeatCeiling: '300' } } })
  })
  // @spec MCH-MERGE-002, MCH-MERGE-004
  test.each([
    ['the same item, whose second price differs', [buy('core', '40', 5)], [buy('core', '40', 9)]],
    ['Overclock twice within its cooldown', [overclock(5)], [overclock(60)]],
    ['more spending than one history can afford', [buy('core', '40', 1), buy('core', '160', 1)], [buy('memory', '30', 2)]]
  ])('%s asks the player', async (_name, a, b) => {
    const { ipad, outcome, phone } = await diverge(a, b)
    expect(outcome).toMatchObject({ status: 'review' })
    const c = await ipad.conflict(outcome.conflictId)
    expect(c.reason).toBe('divergence')
    expect(c.cloud.state).toEqual(phone.head.state)
    expect(c.proposed.state).toEqual(expected([active(started), ...b]))
    expect((await phone.sync()).head.state).toEqual(phone.head.state)
  })
  // @spec MCH-MERGE-002
  test('research started on both devices asks the player', async () => {
    const { outcome } = await diverge([research('200', 5)], [research('200', 9)], 600, { play: [active(200)] })
    expect(outcome.status).toBe('review')
  })
  // @spec MCH-MERGE-005
  test('versions from different generations are never combined automatically', async () => {
    const { phone, ipad, outcome } = await sameCore()
    const old = phone.head.position
    await ipad.finish(await ipad.resolve(await ipad.conflict(outcome.conflictId), 'cloud'))
    clock.advance(60)
    await phone.sync()
    const late = await phone.upload([buy('memory', '30', 5)], { base: old })
    expect(late.status).toBe('review')
    expect((await phone.conflict(late.conflictId)).reason).toBe('generation')
  })
})

describe('the comparison', () => {
  // @spec MCH-CONF-001, MCH-CONF-002
  test('shows both versions, where they split and what can be chosen', async () => {
    const { ipad, outcome, phone } = await sameCore(), c = await ipad.conflict(outcome.conflictId)
    expect(c).toMatchObject({
      conflictId: outcome.conflictId, reason: 'divergence', rechecking: false, common: ipad.head.position, expected: phone.head.position,
      cloud: { deviceName: 'Phone', purchaseCount: 1, eligible: true }, proposed: { deviceName: 'iPad', purchaseCount: 1, eligible: true },
      claimedSeconds: 25, firstAffectedEvent: expect.any(String), lastSyncAt: expect.any(String), comparisonId: expect.any(String)
    })
    expect([...c.choices].sort()).toEqual(['cloud', 'proposed', 'recheck'])
  })
  // @spec MCH-CONF-003, MCH-POS-003, MCH-CONF-012, MCH-ARCH-001
  test('choosing a version commits exactly what was shown and archives the other', async () => {
    const { ipad, phone, outcome } = await sameCore(), c = await ipad.conflict(outcome.conflictId)
    clock.advance(500)
    expect(await ipad.finish(await ipad.resolve(c, 'proposed'))).toMatchObject({ status: 'succeeded' })
    const s = await ipad.sync()
    expect(s.head).toMatchObject({ position: { generation: 2, revision: 0 }, state: c.proposed.state, anchor: new Date(Date.parse('2037-01-01T00:00:00Z') + (started + 25) * 1000).toISOString() })
    expect(s.conflicts).toEqual([])
    const archives = got(await phone.call('GET', '/v1/archives'), 200).items
    expect(archives).toHaveLength(1)
    expect(archives[0]).toMatchObject({ branch: { deviceName: 'Phone', state: c.cloud.state }, expiresAt: clock.iso(90 * 86_400) })
  })
  // The reply to a choice can be lost, so a device may go on from the save it knew before.
  // @spec MCH-UP-015
  test('play sent from the old save continues from the version that was chosen', async () => {
    const { ipad, outcome } = await sameCore(), base = ipad.head.position, c = await ipad.conflict(outcome.conflictId)
    await ipad.finish(await ipad.resolve(c, 'proposed'))
    const next = (await ipad.sync()).head.nextSequence
    clock.advance(60)
    // The second core costs 160 only if the first one is part of this history.
    const o = await ipad.upload([buy('core', '160', 60)], { base, sequence: next })
    expect(o).toMatchObject({ status: 'committed', head: { position: { generation: 2, revision: 1 }, state: { cores: 3, tick: c.proposed.state.tick + 60 } } })
  })
  // @spec MCH-CONF-004
  test('an outdated comparison is refused even when the save has not moved', async () => {
    const { ipad, phone, outcome } = await sameCore(), c = await ipad.conflict(outcome.conflictId)
    await ipad.finish(await ipad.resolve(c, 'recheck'))
    const fresh = await eventually(() => ipad.conflict(outcome.conflictId), x => x.comparisonId !== c.comparisonId, 'the recheck finishing')
    expect(fresh.expected).toEqual(c.expected)
    got(await ipad.resolve(c, 'proposed'), 409, 'staleComparison')
    expect((await phone.sync()).head.position).toEqual(phone.head.position)
    expect(await ipad.finish(await ipad.resolve(fresh, 'proposed'))).toMatchObject({ status: 'succeeded' })
  })
  // @spec MCH-CONF-005
  test('a choice against another position is refused', async () => {
    const { ipad, phone, outcome } = await sameCore(), c = await ipad.conflict(outcome.conflictId)
    got(await ipad.resolve(c, 'proposed', { expected: c.common }), 409, 'stalePosition')
    expect((await phone.sync()).head.state.cores).toBe(2)
    expect(phone.head.position.generation).toBe(1)
  })
  // @spec MCH-CONF-006, MCH-CONF-008
  test('a choice made while a requested recheck runs still counts', async () => {
    const { ipad, outcome } = await sameCore(), c = await ipad.conflict(outcome.conflictId)
    got(await ipad.resolve(c, 'recheck'), 202)
    expect(got(await ipad.call('GET', `/v1/conflicts/${c.conflictId}`), 200)).toMatchObject({ comparisonId: c.comparisonId, rechecking: true, choices: expect.arrayContaining(['cloud', 'proposed']) })
    expect(await ipad.finish(await ipad.resolve(c, 'cloud'))).toMatchObject({ status: 'succeeded' })
    for (let i = 0; i < 4; i++) await alarm(ipad.profileId)
    expect((await ipad.sync()).conflicts).toEqual([])
    expect(ipad.head.position).toMatchObject({ generation: 2, revision: 0 })
  })
  // @spec MCH-CONF-002, MCH-CONF-007, MCH-CONF-014
  test('a recheck uses the time it started and replaces the comparison whole', async () => {
    const d = await Device.guest()
    await d.play(active(10))
    clock.advance(100)
    const o = await d.upload([active(200), buy('core', '40'), active(9000)])
    const c = await d.conflict(o.conflictId)
    expect(c.availableSeconds).toBe(100)
    clock.advance(50)
    await d.finish(await d.resolve(c, 'recheck'))
    const fresh = await eventually(() => d.conflict(o.conflictId), x => x.comparisonId !== c.comparisonId, 'the recheck finishing')
    expect(fresh).toMatchObject({ availableSeconds: 150, comparedAt: clock.iso(), rechecking: false })
  })
  // @spec MCH-CONF-009
  test('an impossible version is never offered', async () => {
    const d = await Device.guest()
    await d.play(active(10))
    clock.advance(1)
    const o = await d.upload([buy('core', '40', 1), buy('core', '160', 60)]), c = await d.conflict(o.conflictId)
    expect(c.proposed.eligible).toBe(false)
    expect(c.choices).not.toContain('proposed')
    expect(c.choices).not.toContain('bounded')
    expect(c.choices).toContain('cloud')
    got(await d.resolve(c, 'proposed'), 409)
    expect((await d.sync()).head.state.cores).toBe(1)
  })
  // @spec MCH-CONF-010, MCH-CONF-013
  test('when the cloud save moves, the old comparison is withdrawn and a new one follows', async () => {
    const { ipad, phone, outcome } = await sameCore(), c = await ipad.conflict(outcome.conflictId)
    for (let i = 0; i < 2; i++) await phone.upload([active(5)]) // Twice, so the first recheck is overtaken.
    const now = got(await ipad.call('GET', `/v1/conflicts/${c.conflictId}`), 200)
    if (now.comparisonId === c.comparisonId) expect(now).toMatchObject({ choices: [], rechecking: true })
    got(await ipad.resolve(c, 'proposed'), 409, 'staleComparison')
    const fresh = await ipad.conflict(outcome.conflictId)
    expect(fresh.expected).toEqual(phone.head.position)
    expect(await ipad.finish(await ipad.resolve(fresh, 'cloud'))).toMatchObject({ status: 'succeeded' })
  })
  // @spec MCH-CONF-011
  test('both versions are kept for as long as the player waits', async () => {
    const { ipad, subject, outcome } = await sameCore(), c = await ipad.conflict(outcome.conflictId)
    clock.advance(400 * 86_400)
    for (let i = 0; i < 3; i++) await alarm(ipad.profileId)
    const returned = await Device.signIn(subject), later = await returned.conflict(outcome.conflictId)
    expect([later.cloud.state, later.proposed.state]).toEqual([c.cloud.state, c.proposed.state])
  })
})

describe('recoverable saves', () => {
  async function archived() {
    const { ipad, phone, outcome } = await sameCore(), c = await ipad.conflict(outcome.conflictId)
    await ipad.finish(await ipad.resolve(c, 'cloud'))
    await ipad.sync()
    return { ipad, phone, c, archive: got(await ipad.call('GET', '/v1/archives'), 200).items[0] }
  }
  // @spec MCH-ARCH-002
  test('are listed with their device, summary and expiry', async () => {
    const { archive, c } = await archived()
    expect(archive).toMatchObject({ archiveId: expect.any(String), expiresAt: clock.iso(90 * 86_400), branch: { deviceName: 'iPad', eligible: true, purchaseCount: 1, state: c.proposed.state } })
  })
  // @spec MCH-ARCH-003, MCH-ARCH-004, MCH-POS-003
  test('restoring one resumes it now, pays nothing for the wait and archives the current save', async () => {
    const { ipad, archive, c } = await archived()
    clock.advance(29 * 86_400) // Inside the 30-day life of the refresh token.
    ipad.session = got(await ipad.call('POST', '/v1/sessions/refresh', { refreshToken: ipad.session.refreshToken }), 200)
    const current = (await ipad.sync()).head
    got(await ipad.call('POST', `/v1/archives/${archive.archiveId}/restore`, { expected: c.common }), 409, 'stalePosition')
    await ipad.finish(await ipad.call('POST', `/v1/archives/${archive.archiveId}/restore`, { expected: current.position }))
    const s = await ipad.sync()
    expect(s.head).toMatchObject({ state: archive.branch.state, anchor: clock.iso(), position: { generation: current.position.generation + 1, revision: 0 } })
    expect(got(await ipad.call('GET', '/v1/archives'), 200).items.map((a: any) => a.branch.state)).toContainEqual(current.state)
  })
  // @spec MCH-ARCH-005
  test('expire after 90 days', async () => {
    const { ipad, archive } = await archived()
    clock.advance(20 * 86_400)
    for (let day = 20; day < 91; day += 20) {
      ipad.session = got(await ipad.call('POST', '/v1/sessions/refresh', { refreshToken: ipad.session.refreshToken }), 200)
      clock.advance(18 * 86_400)
    }
    ipad.session = got(await ipad.call('POST', '/v1/sessions/refresh', { refreshToken: ipad.session.refreshToken }), 200)
    await ipad.sync()
    got(await ipad.call('POST', `/v1/archives/${archive.archiveId}/restore`, { expected: ipad.head.position }), 410, 'expired')
  })
  // @spec MCH-ARCH-006
  test('choosing or restoring never brings back a signed-out device', async () => {
    const { ipad, phone, archive } = await archived()
    await ipad.finish(await ipad.call('POST', `/v1/sessions/${phone.session.sessionId}/revoke`))
    const benefits = got(await ipad.call('GET', '/v1/benefits'), 200).items
    await ipad.finish(await ipad.call('POST', `/v1/archives/${archive.archiveId}/restore`, { expected: ipad.head.position }))
    got(await phone.call('GET', '/v1/sync'), 401, 'unauthorized')
    expect(got(await ipad.call('GET', '/v1/benefits'), 200).items).toEqual(benefits)
  })
})

// @spec MCH-MERGE-005
test('away time alone never creates a conflict', async () => {
  const { outcome } = await diverge([buy('core', '40', 5)], [away(300)])
  expect(outcome.status).toBe('committed')
})
