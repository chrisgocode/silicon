import { createExecutionContext, createMessageBatch, getQueueResult, runInDurableObject } from 'cloudflare:test'
import { describe, expect, test, vi } from 'vitest'
import worker from '../src/index'
import configuration from '../wrangler.jsonc?raw'
import { removeAccount } from './support/deletion'
import { contract, operations } from './support/contract'
import { Device, active, alarm, alerts, api, audit, backedUp, backups, bindings, buy, clock, damage, eventually, event, expected, got, outage, pair, player, repairScan, repeatOff, second, staff, staffToken, stored, uid, workUntil } from './support/world'

const config = JSON.parse(configuration.replace(/^\s*\/\/.*$/gm, '')) as any
const environments: Record<string, any> = { development: config, staging: config.env?.staging, production: config.env?.production }
const correction = (d: Device, changes: object = {}) => ({ playerRef: d.profileId, badgeId: 'badge.apology', caseId: 'case-1', reason: 'Lost progress in an outage', ...changes })
const propose = async (d: Device, changes: object = {}) => got(await staff.call('POST', '/ops/v1/corrections', correction(d, changes)), 201)
const badges = async (d: Device) => got(await d.call('GET', '/v1/benefits'), 200).items.filter((g: any) => g.kind === 'badge')

/** Records queue messages while still sending them. */
function messages() {
  const sent: any[] = [], prototype = Object.getPrototypeOf(bindings.WORK), send = prototype.send, batch = prototype.sendBatch
  vi.spyOn(prototype, 'send').mockImplementation(function (this: Queue, body: unknown, o?: unknown) { sent.push(body); return send.call(this, body, o) })
  vi.spyOn(prototype, 'sendBatch').mockImplementation(function (this: Queue, all: any, o?: unknown) { const list = [...all]; sent.push(...list.map(m => m.body)); return batch.call(this, list, o) })
  return sent
}
async function deliver(bodies: unknown[], attempts = 1, queue = config.queues.consumers[0].queue) {
  const b = createMessageBatch(queue, bodies.map((body, i) => ({ id: `m${i}`, timestamp: new Date(Date.now()), attempts, body }))), context = createExecutionContext()
  // The test tool reports which messages were retried but not the delay, so the call itself is watched.
  const delays: number[] = [], prototype = Object.getPrototypeOf(b.messages[0]), retry = prototype.retry, spy = vi.spyOn(prototype, 'retry').mockImplementation(function (this: Message, o?: any) { delays.push(o?.delaySeconds); return retry.call(this, o) })
  await (worker as any).queue(b, bindings, context)
  spy.mockRestore()
  return { ...await getQueueResult(b, context), delays }
}

describe('environments', () => {
  // @spec OPS-ENV-001, OPS-ENV-002
  test('share no database, bucket, queue or operator access', () => {
    const parts = (e: any) => ({
      worker: e?.name, database: e?.d1_databases?.[0]?.database_id, bucket: e?.r2_buckets?.[0]?.bucket_name, queue: e?.queues?.producers?.[0]?.queue,
      object: e?.durable_objects?.bindings?.[0]?.name, audience: e?.vars?.ACCESS_AUDIENCE, host: e?.vars?.PLAYER_HOST, environment: e?.vars?.ENVIRONMENT
    })
    const all = Object.values(environments).map(parts)
    for (const key of ['worker', 'database', 'bucket', 'queue', 'audience', 'host', 'environment'] as const) {
      expect(all.map(p => p[key]).every(Boolean), `${key} is set everywhere`).toBe(true)
      expect(new Set(all.map(p => p[key])).size, `${key} differs everywhere`).toBe(3)
    }
    for (const name of ['development', 'staging']) expect(JSON.stringify({ ...environments[name], env: undefined })).not.toMatch(/silicon-production/)
    expect(configuration).not.toMatch(/SIGNING_KEYS|ENCRYPTION_KEY|CLIENT_SECRET/)
  })
  // @spec OPS-ENV-005, OPS-STAFF-012
  test('no route can set a balance or level', async () => {
    const d = await Device.guest(), fields = /^(cycles|operations|cores|memory|level|researchLevel|balance)$/
    const allowed = new Set(['Checkpoint', 'Catalog']) // Signed evidence and published rules.
    const visit = (name: string, seen = new Set<string>()): string[] => {
      if (allowed.has(name) || seen.has(name)) return []
      seen.add(name)
      const s = contract.components.schemas[name], keys = Object.keys(s.properties ?? {}).filter(k => fields.test(k))
      return [...keys, ...[...JSON.stringify(s).matchAll(/schemas\/(\w+)/g)].flatMap(m => visit(m[1]!, seen))]
    }
    for (const o of operations.filter(x => x.body)) expect(visit(o.body!), o.id).toEqual([])
    got(await staff.call('POST', '/ops/v1/corrections', undefined, { raw: JSON.stringify({ ...correction(d), cycles: '1000' }) }), 400, 'badInput')
    expect((await d.sync()).head.state.cycles).toBe('100')
  })
})

describe('reliable delivery', () => {
  // @spec OPS-DEL-001, OPS-DEL-009
  test('a purchase is confirmed during a queue outage and its backup follows later', async () => {
    const d = await Device.guest(), restore = outage('WORK', 'send', 'sendBatch')
    await d.play(buy('core', '40', 5))
    await alarm(d.profileId)
    expect(await backups()).toEqual([])
    restore()
    await runInDurableObject(player(d.profileId), (_o, s) => s.storage.deleteAlarm()) // Even if the wake-up was lost.
    await workUntil(undefined, backups, all => all.length > 0, 'the backup after an outage')
  })
  // @spec OPS-DEL-002
  test('a deletion accepted during a queue outage still finishes', async () => {
    const d = await Device.guest(), restore = outage('WORK', 'send', 'sendBatch')
    const r = await removeAccount(d)
    restore()
    await r.finish()
  })
  // Pins: a committed upload has one result, however often it is repeated (machine, replay protocol).
  // @spec OPS-DEL-003, OPS-DEL-004
  test('repeated and out-of-order deliveries leave the newest result once', async () => {
    const d = await Device.guest(), sent = messages()
    await backedUp(d, () => d.play(active(5)))
    await backedUp(d, () => d.play(active(5)))
    expect(sent.length).toBeGreaterThan(0)
    const rows = async () => (await bindings.DB.prepare('select * from recovery where player = ?').bind(d.profileId).all<any>()).results
    const before = await rows()
    await deliver([...sent].reverse())
    await deliver(sent)
    expect(await rows()).toEqual(before)
    expect(Math.max(...before.map(r => r.revision))).toBe(2)
  })
  // @spec OPS-DEL-005
  test('failed deliveries wait longer each time, never more than 15 minutes', async () => {
    const d = await Device.guest(), sent = messages()
    await backedUp(d, () => d.play(active(5)))
    outage('ARCHIVE', 'put'); outage('DB', 'batch', 'prepare')
    const delays: number[] = []
    for (const attempts of [1, 4, 9]) {
      const seen = new Set<number>()
      for (let i = 0; i < 8; i++) { const r = await deliver(sent.slice(0, 1), attempts); expect(r.retryMessages).toHaveLength(1); seen.add(r.delays[0]!) }
      expect(seen.size, 'the delay is random').toBeGreaterThan(1)
      expect(Math.max(...seen)).toBeLessThanOrEqual(900)
      delays.push(Math.max(...seen))
    }
    expect(delays[1]).toBeGreaterThan(delays[0]!)
    expect(delays[2]).toBeGreaterThan(delays[1]!)
  })
  // @spec OPS-DEL-006, OPS-DEL-007, OPS-DEL-011
  test('after ten failures the operator is alerted, and the same delivery is sent again a day later', async () => {
    for (const [name, e] of Object.entries(environments)) {
      const consumer = e?.queues?.consumers?.find((c: any) => c.dead_letter_queue)
      expect(consumer, `${name} has a dead-letter queue`).toMatchObject({ max_retries: 10, dead_letter_queue: expect.stringMatching(/\S/) })
      expect(e.queues.consumers.map((c: any) => c.queue)).toContain(consumer.dead_letter_queue)
    }
    const d = await Device.guest(), sent = messages(), seen = alerts()
    await backedUp(d, () => d.play(active(5)))
    const lost = sent[0], dead = config.queues.consumers.find((c: any) => c.dead_letter_queue).dead_letter_queue
    await deliver([lost], 1, dead)
    expect(seen.map(a => a.alert)).toContain('deadLetter')
    sent.length = 0
    clock.advance(86_400 - 60); await repairScan()
    expect(sent.map(m => m.id)).not.toContain(lost.id)
    clock.advance(120); await repairScan()
    expect(sent.map(m => m.id)).toContain(lost.id)
  })
  // @spec OPS-DEL-008, OPS-DEL-010
  test('a player object wakes for pending work and sleeps otherwise', async () => {
    const d = await Device.guest(), uploadId = uid('upload'), due = () => runInDurableObject(player(d.profileId), (_o, s) => s.storage.getAlarm())
    await backedUp(d, () => d.play(active(5)))
    await eventually(async () => { if ((await due()) !== null) await alarm(d.profileId); return due() }, x => x === null, 'the object going to sleep')
    clock.advance(86_400)
    got(await d.call('GET', '/v1/sync'), 200)
    expect(await due()).toBeNull()
    got(await d.send(Array.from({ length: 128 }, () => repeatOff(1)), { uploadId, final: false }), 202)
    got(await d.send(Array.from({ length: 128 }, () => repeatOff(1)), { uploadId, chunkIndex: 1, sequence: d.next + 128 }), 202)
    expect(await due()).not.toBeNull()
  })
  // @spec OPS-MON-002
  test('work that waits over five minutes raises an alert', async () => {
    const d = await Device.guest(), seen = alerts()
    outage('WORK', 'send', 'sendBatch')
    await d.play(active(5))
    clock.advance(240); await repairScan()
    expect(seen.map(a => a.alert)).not.toContain('workOverdue')
    clock.advance(120); await repairScan()
    expect(seen.map(a => a.alert)).toContain('workOverdue')
  })
})

describe('backups and storage', () => {
  // @spec OPS-BAK-001, OPS-BAK-003
  test('each save is copied, encrypted, within 15 minutes', async () => {
    const d = await Device.guest(), from = Date.now()
    await backedUp(d, () => d.play(buy('core', '40', 5)))
    expect(Date.now() - from).toBeLessThan(15 * 60_000)
    for (const o of await backups()) {
      const text = await (await bindings.ARCHIVE.get(o.key))!.text()
      for (const plain of ['"cycles"', '"cores"', d.profileId]) { expect(text).not.toContain(plain); expect(o.key).not.toContain(d.profileId) }
    }
  })
  // @spec OPS-BAK-002, OPS-BAK-006
  test('old history leaves the object only after its copy is proven, and stays explainable', async () => {
    const d = await Device.guest(), first = buy('core', '40', 5)
    await d.play(first)
    for (let i = 0; i < 9; i++) await d.play(...Array.from({ length: 128 }, () => repeatOff(1)))
    const damaged = vi.spyOn(Object.getPrototypeOf(bindings.ARCHIVE), 'get').mockResolvedValue(null as never)
    clock.advance(86_400)
    for (let i = 0; i < 5; i++) { await alarm(d.profileId); await repairScan() }
    d.session = got(await d.call('POST', '/v1/sessions/refresh', { refreshToken: d.session.refreshToken }), 200)
    expect(got(await d.call('GET', `/v1/decisions/${first.eventId}`), 200)).toMatchObject({ status: 'accepted', price: '40' })
    damaged.mockRestore()
    clock.advance(86_400)
    for (let i = 0; i < 5; i++) { await alarm(d.profileId); await repairScan() }
    d.session = got(await d.call('POST', '/v1/sessions/refresh', { refreshToken: d.session.refreshToken }), 200)
    const events = await runInDurableObject(player(d.profileId), (_o, s) => [...s.storage.sql.exec<{ n: number }>('select count(*) as n from event')][0]!.n)
    expect(events).toBeLessThan(1153)
    expect(got(await d.call('GET', `/v1/decisions/${first.eventId}`), 200)).toMatchObject({ status: 'accepted', price: '40' })
  })
  // @spec OPS-BAK-004, OPS-BAK-005
  test('a filling object warns at 70% and defers new uploads at 90%', async () => {
    const d = await Device.guest(), seen = alerts()
    await d.play(active(5))
    const size = await runInDurableObject(player(d.profileId), (_o, s) => vi.spyOn(Object.getPrototypeOf(s.storage.sql), 'databaseSize', 'get')), limit = Number(bindings.PLAYER_STORAGE_BYTES)
    size.mockReturnValue(limit * 0.69); await d.play(active(5))
    expect(seen.map(a => a.alert)).not.toContain('playerStorage')
    size.mockReturnValue(limit * 0.71); await d.play(active(5)); await alarm(d.profileId)
    expect(seen.map(a => a.alert)).toContain('playerStorage')
    size.mockReturnValue(limit * 0.9)
    clock.advance(5)
    const r = await d.send([active(5)])
    got(r, 503, 'unavailable')
    expect(Number(r.headers.get('Retry-After'))).toBeGreaterThan(0)
    expect((await d.sync()).head.state.tick).toBe(15)
  })
})

describe('staff actions', () => {
  // @spec OPS-STAFF-001
  test.each([
    ['no sign-in', undefined], ['another audience', { aud: ['other'] }], ['an expired sign-in', { exp: 1 }],
    ['no second factor', { custom: { roles: ['support'], amr: ['pwd'] } }], ['the wrong role', { custom: { roles: ['release'], amr: ['mfa'] } }]
  ])('%s is refused', async (_name, claims) => {
    const d = await Device.guest(), r = claims ? await staff.call('POST', '/ops/v1/corrections', correction(d), { claims }) : await api('POST', '/ops/v1/corrections', { body: correction(d) })
    expect([401, 403]).toContain(r.status)
    got(await staff.call('POST', '/ops/v1/corrections', correction(d)), 201)
  })
  // Pins: staff and player identities never cross (access, HTTP contract).
  // @spec OPS-STAFF-001
  test('a forged sign-in or a player token is refused', async () => {
    const d = await Device.guest()
    got(await api('POST', '/ops/v1/corrections', { body: correction(d), headers: { 'Cf-Access-Jwt-Assertion': await staffToken({}, 'stranger') } }), 401, 'unauthorized')
    got(await api('POST', '/ops/v1/corrections', { body: correction(d), token: d.session.accessToken }), 401, 'unauthorized')
  })
  // @spec OPS-STAFF-002, OPS-STAFF-003
  test('a proposal changes nothing until the same operator confirms it', async () => {
    const d = await Device.guest(), p = await propose(d)
    expect(p).toMatchObject({ targetId: expect.any(String), approvalsRequired: 1, digest: expect.stringMatching(/^[0-9a-f]{64}$/), expiresAt: clock.iso(86_400), status: 'pending' })
    expect(await badges(d)).toEqual([])
    expect(got(await staff.call('GET', `/ops/v1/proposals/${p.proposalId}`), 200)).toEqual(p)
    expect((await staff.confirm(p)).status).toBeLessThan(300)
    await workUntil(d.profileId, () => badges(d), b => b.length === 1, 'the badge arriving')
  })
  // @spec OPS-STAFF-004, OPS-STAFF-013
  test('confirming twice, or proposing the same case twice, grants one badge', async () => {
    const d = await Device.guest(), p = await propose(d)
    await Promise.all([staff.confirm(p), staff.confirm(p)])
    const again = await staff.call('POST', '/ops/v1/corrections', correction(d))
    if (again.status === 201) await staff.confirm(again.body)
    await workUntil(d.profileId, () => badges(d), b => b.length > 0, 'the badge arriving')
    for (let i = 0; i < 3; i++) { await alarm(d.profileId); await repairScan() }
    expect(await badges(d)).toMatchObject([{ itemId: 'badge.apology', status: 'active' }])
  })
  // @spec OPS-STAFF-005
  test.each([['a wrong digest', { digest: '0'.repeat(64) }, 409], ['a wrong target', { confirmTargetId: 'someone-else' }, 409]])('%s applies nothing', async (_name, changes, code) => {
    const d = await Device.guest(), p = await propose(d)
    got(await staff.confirm(p, changes), code)
    await repairScan()
    expect(await badges(d)).toEqual([])
    expect((await staff.confirm(p)).status).toBeLessThan(300)
  })
  // @spec OPS-STAFF-005
  test('a missing reason applies nothing', async () => {
    const d = await Device.guest(), p = await propose(d)
    got(await staff.call('POST', `/ops/v1/proposals/${p.proposalId}/decision`, undefined, { raw: JSON.stringify({ digest: p.digest, confirmTargetId: p.targetId, decision: 'approve' }) }), 400, 'badInput')
    expect(got(await staff.call('GET', `/ops/v1/proposals/${p.proposalId}`), 200).status).toBe('pending')
  })
  // Pins: activation names the policy revision it was made against (content, catalog lifecycle).
  // @spec OPS-STAFF-006
  test('a proposal is refused if its target moved', async () => {
    await staff.stage(second()); await staff.stage(second({ catalogId: 'foundation.3' }))
    const a = got(await staff.call('POST', '/ops/v1/policies', await staff.policy('activate', 'foundation.2')), 201), b = got(await staff.call('POST', '/ops/v1/policies', await staff.policy('activate', 'foundation.3')), 201)
    expect((await staff.confirm(a)).status).toBeLessThan(300)
    got(await staff.confirm(b), 409)
    expect(got(await api('GET', '/v1/bootstrap?build=1'), 200).active.catalogId).toBe('foundation.2')
  })
  // @spec OPS-STAFF-007
  test('a proposal lasts 24 hours', async () => {
    const d = await Device.guest(), p = await propose(d), q = await propose(d, { caseId: 'case-2' })
    clock.advance(86_399)
    expect((await staff.confirm(q)).status).toBeLessThan(300)
    clock.advance(1)
    got(await staff.confirm(p), 410, 'expired')
    expect(got(await staff.call('GET', `/ops/v1/proposals/${p.proposalId}`), 200).status).toBe('expired')
  })
  // @spec OPS-STAFF-009
  test('successes and failures are both recorded', async () => {
    const d = await Device.guest(), p = await propose(d)
    await staff.confirm(p, { digest: '0'.repeat(64) })
    const ok = await staff.confirm(p), rows = (await audit()).filter(r => JSON.stringify(r).includes(p.proposalId) || r.subjectRef === d.profileId)
    expect(rows.length).toBeGreaterThanOrEqual(2)
    const last = rows.at(-1)!
    expect(last).toMatchObject({ operator: 'operator-1', reason: 'Approved in a test' })
    expect(Object.keys(last)).toEqual(expect.arrayContaining(['operator', 'role', 'subjectRef', 'reason', 'requestId', 'before', 'after', 'at', 'result']))
    expect(rows.map(r => r.requestId)).toContain(ok.headers.get('X-Request-Id'))
    expect(new Set(rows.map(r => r.result)).size).toBeGreaterThan(1)
  })
  // @spec OPS-STAFF-010
  test('changing the number of approvals is recorded', async () => {
    await propose(await Device.guest())
    bindings.APPROVALS_REQUIRED = '2'
    const p = await propose(await Device.guest(), { caseId: 'case-9' })
    expect(p.approvalsRequired).toBe(2)
    const change = (await audit()).find(r => JSON.stringify(r).includes('approvalsRequired'))
    expect(change).toMatchObject({ before: '1', after: '2' })
  })
  // @spec OPS-STAFF-011
  test('an investigation shows no credentials, Apple data or history', async () => {
    const subject = uid('apple'), d = await Device.guest({ name: 'Private name' }), tap = buy('core', '40', 5)
    await d.play(tap); await d.link(subject)
    const r = await staff.call('POST', '/ops/v1/investigations', { caseId: 'case-3', reason: 'Player asked for help', playerRef: d.profileId })
    expect(got(r, 200)).toMatchObject({ position: { generation: 1, revision: 1 }, catalog: { catalogId: 'foundation.1' }, auditRef: expect.any(String) })
    for (const value of [subject, 'Private name', tap.eventId, d.session.accessToken, d.session.refreshToken, '@privaterelay']) expect(r.text).not.toContain(value)
  })
  // @spec OPS-STAFF-014
  test('an operator gets 30 changes a minute', async () => {
    const d = await Device.guest()
    for (let i = 0; i < 30; i++) await propose(d, { caseId: `case-${i}` })
    const r = await staff.call('POST', '/ops/v1/corrections', correction(d, { caseId: 'case-31' }))
    got(r, 429, 'throttled')
    clock.advance(61)
    await propose(d, { caseId: 'case-32' })
  })
})

describe('privacy', () => {
  // @spec OPS-PRIV-001
  test('logs contain no tokens, history, Apple data or request bodies', async () => {
    const lines: string[] = []
    for (const level of ['log', 'info', 'warn', 'error', 'debug'] as const) vi.spyOn(console, level).mockImplementation((...a) => { lines.push(a.map(x => typeof x === 'string' ? x : JSON.stringify(x)).join(' ')) })
    const subject = uid('apple'), d = await Device.guest({ name: 'Private name' }), tap = buy('core', '40', 5)
    await d.play(tap); await d.link(subject)
    got(await d.send([buy('memory', '1')]), 422, 'illegalAction')
    got(await api('GET', '/v1/sync', { token: 'not-a-real-token-but-secret-anyway' }), 401)
    const all = lines.join('\n')
    expect(all, 'requests are logged at all').toMatch(/requestId/)
    for (const value of [d.session.accessToken, d.session.refreshToken, subject, 'Private name', tap.eventId, '"quotedCost"', 'not-a-real-token-but-secret-anyway']) expect(all).not.toContain(value)
  })
  // @spec OPS-PRIV-002
  test('staff audit records are kept for a year', async () => {
    const d = await Device.guest(), p = await propose(d)
    await staff.confirm(p)
    const count = async () => (await audit()).length, before = await count()
    expect(before).toBeGreaterThan(0)
    clock.advance(364 * 86_400); await repairScan()
    expect(await count()).toBe(before)
    clock.advance(2 * 86_400); await repairScan()
    expect(await count()).toBe(0)
  })
  // @spec OPS-PRIV-003, ACC-DEL-009
  test('deletion erases live data within 30 days and backups within 35', async () => {
    const d = await Device.guest({ name: 'Zebra device' })
    await backedUp(d, () => d.play(active(5)))
    const r = await removeAccount(d)
    await r.finish()
    expect(Date.now()).toBeLessThan(Date.parse(r.acceptedAt) + 30 * 86_400_000)
    expect(await stored(d.profileId)).not.toContain('Zebra device')
    clock.set(new Date(Date.parse(r.acceptedAt) + 35 * 86_400_000).toISOString())
    for (let i = 0; i < 3; i++) await repairScan()
    expect(await backups()).toEqual([])
  })
  // @spec OPS-PRIV-004
  test('the signing key is never stored with players or their backups', async () => {
    const d = await Device.guest(), key = JSON.parse(bindings.SIGNING_KEYS).keys.k1
    await backedUp(d, () => d.play(active(5)))
    expect(await stored(d.profileId)).not.toContain(key)
    for (const o of await backups()) expect(await (await bindings.ARCHIVE.get(o.key))!.text()).not.toContain(key)
    expect(d.head.proof).not.toContain(key)
  })
  // @spec OPS-PRIV-006, ACC-DEL-011
  test('a late delivery or a restored backup cannot bring back a deleted player', async () => {
    const d = await Device.guest(), sent = messages()
    await backedUp(d, () => d.play(active(5)))
    const r = await removeAccount(d)
    await r.finish()
    const before = await stored(d.profileId)
    await deliver(sent)
    await damage(d.profileId)
    for (let i = 0; i < 3; i++) await repairScan()
    expect(before).not.toContain(d.head.position.checkpointId)
    expect(await stored(d.profileId)).not.toContain(d.head.position.checkpointId)
    got(await d.call('GET', '/v1/sync'), 401)
  })
})

// @spec OPS-DEL-003
test('two devices and a retry storm still charge once', async () => {
  const { phone, ipad } = await pair(), tap = event(5, { kind: 'buy', item: 'core', quotedCost: '40' })
  clock.advance(5)
  const chunk = await phone.chunk([tap])
  await Promise.all(Array.from({ length: 5 }, () => phone.call('POST', '/v1/replays', chunk).then(r => phone.settle(r))))
  await ipad.sync()
  expect(ipad.head.state).toEqual(expected([active(10), tap]))
})
